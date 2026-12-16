-- =============================================================================
-- Shareasa — Rating dua arah, Laporan pengguna, & Escrow dana pesanan
--
--  1. penilaian_transaksi : rating setelah transaksi selesai, dua arah antar pihak
--     (Donatur ↔ UMKM, UMKM ↔ Penerima, Penerima ↔ Donatur).
--  2. laporan_pengguna    : laporan (report) terhadap pihak lain dalam transaksi,
--     ditinjau Admin.
--  3. Escrow              : pembayaran donatur masuk rekening Shareasa & DITAHAN
--     sampai pesanan selesai disalurkan ke penerima; baru setelah itu bagian vendor
--     ikut pencairan harian ke dompet UMKM (syarat_cair dikunci 'selesai').
--
-- NON-DESTRUKTIF: hanya menambah tabel, kebijakan RLS & fungsi baru.
-- =============================================================================

-- ---------------------------------------------------------------- 0. Pihak dalam transaksi
-- Menemukan akun Donatur / pemilik UMKM / Penerima dari kode DON-/FID-/REQ-.
create or replace function private.pihak_transaksi(p_kode text)
returns table (
  donatur_id uuid,
  umkm_owner_id uuid,
  umkm_id uuid,
  penerima_id uuid,
  selesai boolean,
  nama_donatur text,
  nama_umkm text,
  nama_penerima text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  return query
    select
      o.donor_id,
      u.owner_id,
      o.umkm_id,
      coalesce(
        o.penerima_id,
        (select fr.penerima_id from public.food_requests fr where fr.order_id = o.id order by fr.created_at desc limit 1)
      ),
      o.status = 'disalurkan',
      coalesce(o.nama_donatur, pd.nama_lengkap),
      u.nama_umkm,
      pp.nama_lengkap
    from public.orders o
    left join public.umkm u on u.id = o.umkm_id
    left join public.profiles pd on pd.id = o.donor_id
    left join public.profiles pp on pp.id = o.penerima_id
    where o.kode = p_kode;
  if found then return; end if;

  return query
    select
      o.donor_id,
      u.owner_id,
      fr.umkm_id,
      fr.penerima_id,
      fr.status = 'diterima',
      coalesce(o.nama_donatur, pd.nama_lengkap),
      u.nama_umkm,
      coalesce(fr.nama_penerima, pp.nama_lengkap)
    from public.food_requests fr
    left join public.orders o on o.id = fr.order_id
    left join public.umkm u on u.id = fr.umkm_id
    left join public.profiles pd on pd.id = o.donor_id
    left join public.profiles pp on pp.id = fr.penerima_id
    where fr.kode = p_kode;
end;
$$;
revoke execute on function private.pihak_transaksi(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 1. Rating dua arah
create table if not exists public.penilaian_transaksi (
  id uuid primary key default gen_random_uuid(),
  kode_transaksi text not null,
  pemberi_id uuid not null references public.profiles(id) on delete cascade,
  peran_pemberi text not null check (peran_pemberi in ('donatur', 'umkm', 'penerima')),
  nama_pemberi text,
  dinilai_id uuid references public.profiles(id) on delete set null,
  peran_dinilai text not null check (peran_dinilai in ('donatur', 'umkm', 'penerima')),
  nama_dinilai text,
  umkm_id uuid references public.umkm(id) on delete set null,
  bintang integer not null check (bintang between 1 and 5),
  ulasan text not null default '' check (char_length(ulasan) <= 500),
  tag text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint penilaian_transaksi_unik unique (kode_transaksi, pemberi_id, peran_dinilai),
  constraint penilaian_bukan_diri_sendiri check (peran_pemberi <> peran_dinilai)
);
alter table public.penilaian_transaksi enable row level security;
create index if not exists penilaian_dinilai_idx on public.penilaian_transaksi(dinilai_id);
create index if not exists penilaian_pemberi_idx on public.penilaian_transaksi(pemberi_id);
create index if not exists penilaian_umkm_idx on public.penilaian_transaksi(umkm_id);

-- Dibaca oleh pemberi, yang dinilai (termasuk pemilik UMKM), dan Admin. Tulis hanya via RPC.
drop policy if exists "Rating dibaca pihak terkait" on public.penilaian_transaksi;
create policy "Rating dibaca pihak terkait" on public.penilaian_transaksi
  for select to authenticated
  using (
    pemberi_id = (select auth.uid())
    or dinilai_id = (select auth.uid())
    or public.is_umkm_owner(umkm_id)
    or private.is_admin()
  );

create or replace function public.beri_penilaian(
  p_kode text,
  p_peran_pemberi text,
  p_peran_dinilai text,
  p_bintang integer,
  p_ulasan text default '',
  p_tag text[] default '{}'
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v record;
  v_pemberi uuid;
  v_dinilai uuid;
  v_nama_pemberi text;
  v_nama_dinilai text;
  v_baru boolean;
begin
  if v_uid is null then raise exception 'Silakan masuk terlebih dahulu.'; end if;
  if p_bintang not between 1 and 5 then raise exception 'Rating harus 1–5 bintang.'; end if;
  if p_peran_pemberi not in ('donatur', 'umkm', 'penerima') or p_peran_dinilai not in ('donatur', 'umkm', 'penerima')
     or p_peran_pemberi = p_peran_dinilai then
    raise exception 'Peran penilaian tidak valid.';
  end if;

  select * into v from private.pihak_transaksi(p_kode) limit 1;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;

  v_pemberi := case p_peran_pemberi
    when 'donatur' then v.donatur_id when 'umkm' then v.umkm_owner_id else v.penerima_id end;
  if v_pemberi is distinct from v_uid then raise exception 'Anda bukan pihak dalam transaksi ini.'; end if;
  if not v.selesai then raise exception 'Rating bisa diberikan setelah transaksi selesai.'; end if;

  v_dinilai := case p_peran_dinilai
    when 'donatur' then v.donatur_id when 'umkm' then v.umkm_owner_id else v.penerima_id end;
  if v_dinilai is null and not (p_peran_dinilai = 'umkm' and v.umkm_id is not null) then
    raise exception 'Pihak yang dinilai tidak terdaftar pada transaksi ini.';
  end if;

  v_nama_pemberi := case p_peran_pemberi
    when 'donatur' then v.nama_donatur when 'umkm' then v.nama_umkm else v.nama_penerima end;
  v_nama_dinilai := case p_peran_dinilai
    when 'donatur' then v.nama_donatur when 'umkm' then v.nama_umkm else v.nama_penerima end;

  insert into public.penilaian_transaksi as p (
    kode_transaksi, pemberi_id, peran_pemberi, nama_pemberi,
    dinilai_id, peran_dinilai, nama_dinilai, umkm_id, bintang, ulasan, tag
  ) values (
    p_kode, v_uid, p_peran_pemberi, v_nama_pemberi,
    v_dinilai, p_peran_dinilai, v_nama_dinilai,
    case when p_peran_dinilai = 'umkm' then v.umkm_id end,
    p_bintang, left(coalesce(p_ulasan, ''), 500), coalesce(p_tag, '{}')
  )
  on conflict (kode_transaksi, pemberi_id, peran_dinilai) do update
    set bintang = excluded.bintang, ulasan = excluded.ulasan, tag = excluded.tag, updated_at = now()
  returning (xmax = 0) into v_baru;

  -- Rating toko = rata-rata semua rating untuk UMKM tersebut.
  if p_peran_dinilai = 'umkm' and v.umkm_id is not null then
    update public.umkm u
    set rating = coalesce((
      select round(avg(x.bintang)::numeric, 1) from public.penilaian_transaksi x
      where x.umkm_id = v.umkm_id and x.peran_dinilai = 'umkm'
    ), u.rating)
    where u.id = v.umkm_id;
  end if;

  -- Kompatibel dengan kolom rating lama di orders (Donatur → UMKM).
  if p_peran_pemberi = 'donatur' and p_peran_dinilai = 'umkm' then
    update public.orders set rating = p_bintang, ulasan = p_ulasan, updated_at = now()
    where kode = p_kode and donor_id = v_uid;
  end if;

  if v_baru then
    perform public.notify(
      v_dinilai, 'Rating',
      'Anda Mendapat Rating ' || p_bintang || '★',
      coalesce(v_nama_pemberi, 'Pengguna') || ' menilai transaksi ' || p_kode || '.',
      coalesce(v_nama_pemberi, 'Pengguna') || ' memberi Anda ' || p_bintang || ' bintang untuk transaksi ' || p_kode || '.'
        || case when coalesce(p_ulasan, '') <> '' then ' Ulasan: "' || p_ulasan || '"' else '' end,
      '/feedback'
    );
  end if;
end;
$$;
revoke execute on function public.beri_penilaian(text, text, text, integer, text, text[]) from public, anon;
grant execute on function public.beri_penilaian(text, text, text, integer, text, text[]) to authenticated;

-- ---------------------------------------------------------------- 2. Laporan pengguna
create table if not exists public.laporan_pengguna (
  id uuid primary key default gen_random_uuid(),
  kode text not null unique check (kode ~ '^LAP-[0-9]{4}-[0-9]{6}$'),
  kode_transaksi text not null,
  pelapor_id uuid not null references public.profiles(id) on delete cascade,
  peran_pelapor text not null check (peran_pelapor in ('donatur', 'umkm', 'penerima')),
  nama_pelapor text,
  terlapor_id uuid references public.profiles(id) on delete set null,
  peran_terlapor text not null check (peran_terlapor in ('donatur', 'umkm', 'penerima')),
  nama_terlapor text,
  umkm_id uuid references public.umkm(id) on delete set null,
  kategori text not null check (char_length(kategori) between 3 and 80),
  deskripsi text not null check (char_length(deskripsi) between 10 and 1000),
  status text not null default 'baru' check (status in ('baru', 'ditinjau', 'selesai', 'ditolak')),
  catatan_admin text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.laporan_pengguna enable row level security;
create index if not exists laporan_pelapor_idx on public.laporan_pengguna(pelapor_id, created_at desc);
create index if not exists laporan_status_idx on public.laporan_pengguna(status, created_at desc);

-- Pelapor melihat laporannya sendiri; Admin melihat semua. Terlapor TIDAK bisa melihat
-- siapa yang melaporkannya. Tulis hanya via RPC.
drop policy if exists "Laporan dibaca pelapor & admin" on public.laporan_pengguna;
create policy "Laporan dibaca pelapor & admin" on public.laporan_pengguna
  for select to authenticated
  using (pelapor_id = (select auth.uid()) or private.is_admin());

create or replace function public.kirim_laporan(
  p_kode text,
  p_kode_transaksi text,
  p_peran_pelapor text,
  p_peran_terlapor text,
  p_kategori text,
  p_deskripsi text
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v record;
  v_pelapor uuid;
  v_terlapor uuid;
  v_nama_pelapor text;
  v_nama_terlapor text;
begin
  if v_uid is null then raise exception 'Silakan masuk terlebih dahulu.'; end if;
  if p_peran_pelapor not in ('donatur', 'umkm', 'penerima') or p_peran_terlapor not in ('donatur', 'umkm', 'penerima')
     or p_peran_pelapor = p_peran_terlapor then
    raise exception 'Peran laporan tidak valid.';
  end if;
  if char_length(coalesce(trim(p_deskripsi), '')) < 10 then
    raise exception 'Jelaskan masalah minimal 10 karakter.';
  end if;

  select * into v from private.pihak_transaksi(p_kode_transaksi) limit 1;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;

  v_pelapor := case p_peran_pelapor
    when 'donatur' then v.donatur_id when 'umkm' then v.umkm_owner_id else v.penerima_id end;
  if v_pelapor is distinct from v_uid then raise exception 'Anda bukan pihak dalam transaksi ini.'; end if;

  v_terlapor := case p_peran_terlapor
    when 'donatur' then v.donatur_id when 'umkm' then v.umkm_owner_id else v.penerima_id end;
  if v_terlapor is null and not (p_peran_terlapor = 'umkm' and v.umkm_id is not null) then
    raise exception 'Pihak yang dilaporkan tidak terdaftar pada transaksi ini.';
  end if;

  if exists (
    select 1 from public.laporan_pengguna l
    where l.kode_transaksi = p_kode_transaksi and l.pelapor_id = v_uid
      and l.peran_terlapor = p_peran_terlapor and l.status in ('baru', 'ditinjau')
  ) then
    raise exception 'Laporan Anda untuk pihak ini masih diproses Admin.';
  end if;

  v_nama_pelapor := case p_peran_pelapor
    when 'donatur' then v.nama_donatur when 'umkm' then v.nama_umkm else v.nama_penerima end;
  v_nama_terlapor := case p_peran_terlapor
    when 'donatur' then v.nama_donatur when 'umkm' then v.nama_umkm else v.nama_penerima end;

  insert into public.laporan_pengguna (
    kode, kode_transaksi, pelapor_id, peran_pelapor, nama_pelapor,
    terlapor_id, peran_terlapor, nama_terlapor, umkm_id, kategori, deskripsi
  ) values (
    p_kode, p_kode_transaksi, v_uid, p_peran_pelapor, v_nama_pelapor,
    v_terlapor, p_peran_terlapor, v_nama_terlapor,
    case when p_peran_terlapor = 'umkm' then v.umkm_id end,
    trim(p_kategori), trim(p_deskripsi)
  );

  perform public.notify(
    v_uid, 'Laporan', 'Laporan Terkirim',
    'Laporan ' || p_kode || ' terhadap ' || coalesce(v_nama_terlapor, 'pengguna') || ' menunggu tinjauan Admin.',
    'Laporan ' || p_kode || ' (' || p_kategori || ') pada transaksi ' || p_kode_transaksi
      || ' sudah diterima dan akan ditinjau Admin Shareasa. Identitas Anda tidak ditampilkan kepada pihak yang dilaporkan.',
    '/feedback'
  );
  perform public.notify(
    a.id, 'Laporan', 'Laporan Pengguna Baru',
    coalesce(v_nama_pelapor, 'Pengguna') || ' melaporkan ' || coalesce(v_nama_terlapor, 'pengguna') || ': ' || p_kategori,
    coalesce(v_nama_pelapor, 'Pengguna') || ' melaporkan ' || coalesce(v_nama_terlapor, 'pengguna')
      || ' pada transaksi ' || p_kode_transaksi || '. Kategori: ' || p_kategori || '. ' || p_deskripsi,
    '/admin/reports'
  )
  from public.profiles a
  where a.role = 'admin';
end;
$$;
revoke execute on function public.kirim_laporan(text, text, text, text, text, text) from public, anon;
grant execute on function public.kirim_laporan(text, text, text, text, text, text) to authenticated;

create or replace function public.admin_tindak_laporan(p_kode text, p_status text, p_catatan text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_lap public.laporan_pengguna;
  v_label text;
begin
  if not private.is_admin() then raise exception 'Hanya Admin yang dapat menindak laporan.'; end if;
  if p_status not in ('baru', 'ditinjau', 'selesai', 'ditolak') then raise exception 'Status laporan tidak valid.'; end if;

  update public.laporan_pengguna
  set status = p_status, catatan_admin = nullif(trim(coalesce(p_catatan, '')), ''), updated_at = now()
  where kode = p_kode
  returning * into v_lap;
  if not found then raise exception 'Laporan tidak ditemukan.'; end if;

  v_label := case p_status
    when 'ditinjau' then 'Sedang Ditinjau' when 'selesai' then 'Selesai Ditindak'
    when 'ditolak' then 'Tidak Terbukti' else 'Laporan Baru' end;
  perform public.notify(
    v_lap.pelapor_id, 'Laporan',
    'Laporan ' || v_lap.kode || ': ' || v_label,
    'Laporan Anda terhadap ' || coalesce(v_lap.nama_terlapor, 'pengguna') || ' ' || lower(v_label) || '.',
    'Status laporan ' || v_lap.kode || ' kini "' || v_label || '".'
      || case when v_lap.catatan_admin is not null then ' Catatan Admin: ' || v_lap.catatan_admin else '' end,
    '/feedback'
  );
end;
$$;
revoke execute on function public.admin_tindak_laporan(text, text, text) from public, anon;
grant execute on function public.admin_tindak_laporan(text, text, text) to authenticated;

-- ---------------------------------------------------------------- 3. Escrow: dana ditahan sampai selesai
-- Uang donatur masuk rekening Shareasa. Bagian vendor HANYA ikut pencairan setelah
-- pesanan berstatus 'disalurkan' (sampai ke penerima, dengan foto bukti). Admin tidak
-- bisa lagi mengubahnya menjadi "cukup Lunas".
do $$
begin
  if to_regclass('public.pengaturan_pencairan') is not null then
    update public.pengaturan_pencairan set syarat_cair = 'selesai' where syarat_cair is distinct from 'selesai';
    alter table public.pengaturan_pencairan drop constraint if exists pengaturan_pencairan_escrow_selesai;
    alter table public.pengaturan_pencairan
      add constraint pengaturan_pencairan_escrow_selesai check (syarat_cair = 'selesai');
  end if;
end;
$$;
