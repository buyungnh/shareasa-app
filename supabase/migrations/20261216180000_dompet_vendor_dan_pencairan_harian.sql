-- Dompet vendor UMKM & pencairan dana harian (default 23:59 WIB).
--
-- Alur: donatur bayar QRIS -> uang masuk rekening Admin (Shareasa). Setiap hari pada
-- jam cair, bagian vendor dari pesanan yang memenuhi syarat dipindahkan ke saldo dompet
-- vendor (satu batch per vendor). Admin lalu mentransfer manual ke rekening vendor dan
-- menandai batch "sudah_transfer".
--
-- Aturan bagi hasil (bisa diubah Admin lewat admin_atur_pencairan):
--   nilai makanan   = total_harga - ongkir - biaya_layanan + diskon
--   komisi Shareasa = komisi_persen (fidyah: komisi_fidyah_persen) x nilai makanan
--   bagian vendor   = nilai makanan - komisi + ongkir (bila kurir "Diantar Vendor")
--   bagian Shareasa = total_harga - bagian vendor
--                     (= komisi + biaya layanan + ongkir GoSend - diskon voucher)
-- Syarat cair default: status_bayar = 'lunas' DAN status = 'disalurkan'.
--
-- NON-DESTRUKTIF: hanya menambah tabel, kolom (if not exists) & fungsi baru.

-- ---------------------------------------------------------------- 1. Pengaturan (satu baris)
create table if not exists public.pengaturan_pencairan (
  id integer primary key default 1 check (id = 1),
  komisi_persen numeric not null default 10 check (komisi_persen between 0 and 100),
  komisi_fidyah_persen numeric not null default 10 check (komisi_fidyah_persen between 0 and 100),
  jam_cair text not null default '23:59' check (jam_cair ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  syarat_cair text not null default 'selesai' check (syarat_cair in ('selesai', 'lunas')),
  minimum_cair numeric not null default 0 check (minimum_cair >= 0),
  ongkir_gosend_ke_vendor boolean not null default false,
  ongkir_vendor_ke_vendor boolean not null default true,
  aktif boolean not null default true,
  updated_at timestamptz not null default now()
);
insert into public.pengaturan_pencairan (id) values (1) on conflict (id) do nothing;

-- ---------------------------------------------------------------- 2. Dompet & rekening vendor
create table if not exists public.dompet_umkm (
  umkm_id uuid primary key references public.umkm(id) on delete cascade,
  nama_bank text not null default '',
  nomor_rekening text not null default '',
  atas_nama text not null default '',
  saldo numeric not null default 0,
  total_ditransfer numeric not null default 0,
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- 3. Batch pencairan harian
create table if not exists public.pencairan_batch (
  id text primary key,
  umkm_id uuid not null references public.umkm(id) on delete cascade,
  tanggal date not null,
  jumlah numeric not null check (jumlah >= 0),
  kode_pesanan text[] not null default '{}',
  total_komisi numeric not null default 0,
  total_platform numeric not null default 0,
  status text not null default 'perlu_transfer' check (status in ('perlu_transfer', 'sudah_transfer')),
  ditransfer_at timestamptz,
  ditransfer_oleh uuid references public.profiles(id) on delete set null,
  catatan text,
  created_at timestamptz not null default now()
);
create index if not exists pencairan_batch_umkm_idx on public.pencairan_batch(umkm_id, created_at desc);

alter table public.orders add column if not exists pencairan_id text references public.pencairan_batch(id) on delete set null;
alter table public.orders add column if not exists dicairkan_at timestamptz;
alter table public.orders add column if not exists bagian_vendor numeric;
alter table public.orders add column if not exists bagian_platform numeric;
create index if not exists orders_belum_cair_idx on public.orders(umkm_id) where pencairan_id is null;

-- ---------------------------------------------------------------- 4. RLS (tulis hanya lewat RPC)
alter table public.pengaturan_pencairan enable row level security;
alter table public.dompet_umkm enable row level security;
alter table public.pencairan_batch enable row level security;

drop policy if exists "Semua pengguna membaca pengaturan pencairan" on public.pengaturan_pencairan;
create policy "Semua pengguna membaca pengaturan pencairan" on public.pengaturan_pencairan
  for select to authenticated using (true);

drop policy if exists "Pemilik toko & admin membaca dompet" on public.dompet_umkm;
create policy "Pemilik toko & admin membaca dompet" on public.dompet_umkm
  for select to authenticated using (public.is_umkm_owner(umkm_id) or (select private.is_admin()));

drop policy if exists "Pemilik toko & admin membaca pencairan" on public.pencairan_batch;
create policy "Pemilik toko & admin membaca pencairan" on public.pencairan_batch
  for select to authenticated using (public.is_umkm_owner(umkm_id) or (select private.is_admin()));

-- ---------------------------------------------------------------- 5. Hitung bagi hasil satu pesanan
create or replace function private.bagi_hasil(o public.orders, s public.pengaturan_pencairan)
returns table (vendor numeric, komisi numeric, platform numeric)
language sql
stable
set search_path = ''
as $$
  with v as (
    select
      greatest(coalesce(o.ongkir, 0), 0) as ongkir,
      greatest(coalesce(o.biaya_layanan, 0), 0) as layanan,
      greatest(coalesce(o.diskon, 0), 0) as diskon,
      coalesce(o.total_harga, 0) as total,
      case when o.jenis = 'fidyah' then s.komisi_fidyah_persen else s.komisi_persen end as pct,
      coalesce(o.kurir, '') ilike '%vendor%' as antar_vendor
  ), m as (
    select v.*, greatest(v.total - v.ongkir - v.layanan + v.diskon, 0) as makanan from v
  ), k as (
    select m.*,
      least(round(m.makanan * m.pct / 100), m.makanan) as komisi,
      case
        when m.antar_vendor then case when s.ongkir_vendor_ke_vendor then m.ongkir else 0 end
        else case when s.ongkir_gosend_ke_vendor then m.ongkir else 0 end
      end as ongkir_vendor
    from m
  )
  select
    k.makanan - k.komisi + k.ongkir_vendor,
    k.komisi,
    k.total - (k.makanan - k.komisi + k.ongkir_vendor)
  from k;
$$;

-- ---------------------------------------------------------------- 6. Jalankan pencairan harian
create or replace function public.jalankan_pencairan_harian()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.pengaturan_pencairan;
  v_tanggal date := (now() at time zone 'Asia/Jakarta')::date;
  v_umkm record;
  v_jumlah numeric;
  v_komisi numeric;
  v_platform numeric;
  v_kodes text[];
  v_ids uuid[];
  v_id text;
  v_owner uuid;
  v_batches integer := 0;
begin
  -- Dipanggil pg_cron (tanpa auth.uid) atau oleh Admin dari aplikasi.
  if auth.uid() is not null and not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;
  -- Cegah dua pencairan berjalan bersamaan (cron + tombol Admin).
  perform pg_advisory_xact_lock(hashtext('shareasa_pencairan_harian'));

  select * into v_s from public.pengaturan_pencairan where id = 1;
  if not found then
    insert into public.pengaturan_pencairan (id) values (1) returning * into v_s;
  end if;

  for v_umkm in
    select distinct o.umkm_id
    from public.orders o
    where o.umkm_id is not null
      and o.pencairan_id is null
      and o.status_bayar = 'lunas'
      and o.status <> 'dibatalkan'
      and (v_s.syarat_cair = 'lunas' or o.status = 'disalurkan')
  loop
    select coalesce(sum(b.vendor), 0), coalesce(sum(b.komisi), 0), coalesce(sum(b.platform), 0),
           array_agg(o.kode order by o.created_at), array_agg(o.id order by o.created_at)
      into v_jumlah, v_komisi, v_platform, v_kodes, v_ids
      from public.orders o
      cross join lateral private.bagi_hasil(o, v_s) b
      where o.umkm_id = v_umkm.umkm_id
        and o.pencairan_id is null
        and o.status_bayar = 'lunas'
        and o.status <> 'dibatalkan'
        and (v_s.syarat_cair = 'lunas' or o.status = 'disalurkan');

    -- Di bawah minimum: dibawa ke pencairan berikutnya.
    continue when v_jumlah <= 0 or v_jumlah < v_s.minimum_cair;

    v_id := 'PAY-' || to_char(v_tanggal, 'YYYYMMDD') || '-'
      || upper(substr(md5(v_umkm.umkm_id::text || clock_timestamp()::text), 1, 6));

    insert into public.pencairan_batch (id, umkm_id, tanggal, jumlah, kode_pesanan, total_komisi, total_platform)
    values (v_id, v_umkm.umkm_id, v_tanggal, v_jumlah, v_kodes, v_komisi, v_platform);

    update public.orders o
      set pencairan_id = v_id,
          dicairkan_at = now(),
          bagian_vendor = x.vendor,
          bagian_platform = x.platform
      from (
        select o2.id, b.vendor, b.platform
        from public.orders o2
        cross join lateral private.bagi_hasil(o2, v_s) b
        where o2.id = any (v_ids)
      ) x
      where o.id = x.id;

    insert into public.dompet_umkm (umkm_id, saldo, updated_at)
    values (v_umkm.umkm_id, v_jumlah, now())
    on conflict (umkm_id) do update
      set saldo = public.dompet_umkm.saldo + excluded.saldo, updated_at = now();

    select owner_id into v_owner from public.umkm where id = v_umkm.umkm_id;
    if v_owner is not null then
      perform public.notify(v_owner, 'Pembayaran',
        'Dana Cair ke Dompet: Rp ' || to_char(v_jumlah, 'FM999G999G999G990'),
        coalesce(array_length(v_kodes, 1), 0) || ' pesanan dicairkan pukul ' || v_s.jam_cair || ' WIB.',
        'Bagian Anda dari ' || coalesce(array_length(v_kodes, 1), 0) || ' pesanan (' || v_id
          || ') sudah masuk dompet. Admin Shareasa akan mentransfer ke rekening Anda.',
        '/umkm/wallet');
    end if;
    v_batches := v_batches + 1;
  end loop;

  return v_batches;
end;
$$;
revoke execute on function public.jalankan_pencairan_harian() from public, anon;
grant execute on function public.jalankan_pencairan_harian() to authenticated;

-- ---------------------------------------------------------------- 7. Admin tandai sudah ditransfer
create or replace function public.admin_tandai_pencairan_ditransfer(p_batch text, p_catatan text default null)
returns public.pencairan_batch
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_b public.pencairan_batch;
  v_owner uuid;
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;

  select * into v_b from public.pencairan_batch where id = p_batch for update;
  if not found then raise exception 'Pencairan tidak ditemukan.'; end if;
  if v_b.status = 'sudah_transfer' then return v_b; end if;

  update public.pencairan_batch
    set status = 'sudah_transfer',
        ditransfer_at = now(),
        ditransfer_oleh = auth.uid(),
        catatan = nullif(trim(coalesce(p_catatan, '')), '')
    where id = p_batch
    returning * into v_b;

  update public.dompet_umkm
    set saldo = greatest(saldo - v_b.jumlah, 0),
        total_ditransfer = total_ditransfer + v_b.jumlah,
        updated_at = now()
    where umkm_id = v_b.umkm_id;

  select owner_id into v_owner from public.umkm where id = v_b.umkm_id;
  if v_owner is not null then
    perform public.notify(v_owner, 'Pembayaran',
      'Dana Ditransfer: Rp ' || to_char(v_b.jumlah, 'FM999G999G999G990'),
      'Pencairan ' || v_b.id || ' sudah ditransfer ke rekening Anda.',
      'Admin Shareasa telah mentransfer pencairan ' || v_b.id || '.'
        || coalesce(' Catatan: ' || v_b.catatan, ''),
      '/umkm/wallet');
  end if;
  return v_b;
end;
$$;
revoke execute on function public.admin_tandai_pencairan_ditransfer(text, text) from public, anon;
grant execute on function public.admin_tandai_pencairan_ditransfer(text, text) to authenticated;

-- ---------------------------------------------------------------- 8. Admin ubah pengaturan (+ jadwal cron)
create or replace function public.admin_atur_pencairan(
  p_komisi_persen numeric,
  p_komisi_fidyah_persen numeric,
  p_jam_cair text,
  p_syarat_cair text,
  p_minimum_cair numeric,
  p_ongkir_gosend_ke_vendor boolean,
  p_ongkir_vendor_ke_vendor boolean,
  p_aktif boolean
) returns public.pengaturan_pencairan
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.pengaturan_pencairan;
  v_jam integer;
  v_menit integer;
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;

  insert into public.pengaturan_pencairan (id) values (1) on conflict (id) do nothing;
  update public.pengaturan_pencairan
    set komisi_persen = p_komisi_persen,
        komisi_fidyah_persen = p_komisi_fidyah_persen,
        jam_cair = p_jam_cair,
        syarat_cair = p_syarat_cair,
        minimum_cair = greatest(coalesce(p_minimum_cair, 0), 0),
        ongkir_gosend_ke_vendor = p_ongkir_gosend_ke_vendor,
        ongkir_vendor_ke_vendor = p_ongkir_vendor_ke_vendor,
        aktif = p_aktif,
        updated_at = now()
    where id = 1
    returning * into v_s;

  -- Jadwalkan ulang pg_cron (jam WIB -> UTC). Abaikan bila pg_cron tidak tersedia.
  begin
    v_jam := split_part(v_s.jam_cair, ':', 1)::integer;
    v_menit := split_part(v_s.jam_cair, ':', 2)::integer;
    if exists (select 1 from cron.job where jobname = 'shareasa-pencairan-harian') then
      perform cron.unschedule('shareasa-pencairan-harian');
    end if;
    if v_s.aktif then
      perform cron.schedule(
        'shareasa-pencairan-harian',
        v_menit || ' ' || ((v_jam - 7 + 24) % 24) || ' * * *',
        'select public.jalankan_pencairan_harian()'
      );
    end if;
  exception when others then
    raise notice 'Jadwal pg_cron tidak diperbarui: %', sqlerrm;
  end;

  return v_s;
end;
$$;
revoke execute on function public.admin_atur_pencairan(numeric, numeric, text, text, numeric, boolean, boolean, boolean) from public, anon;
grant execute on function public.admin_atur_pencairan(numeric, numeric, text, text, numeric, boolean, boolean, boolean) to authenticated;

-- ---------------------------------------------------------------- 9. Vendor isi rekening tujuan
create or replace function public.umkm_atur_rekening(
  p_umkm uuid,
  p_bank text,
  p_nomor text,
  p_atas_nama text
) returns public.dompet_umkm
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_w public.dompet_umkm;
begin
  if not (public.is_umkm_owner(p_umkm) or private.is_admin()) then
    raise exception 'Akses ditolak: hanya pemilik toko yang dapat mengubah rekening.';
  end if;
  insert into public.dompet_umkm (umkm_id, nama_bank, nomor_rekening, atas_nama, updated_at)
  values (p_umkm, trim(coalesce(p_bank, '')), trim(coalesce(p_nomor, '')), trim(coalesce(p_atas_nama, '')), now())
  on conflict (umkm_id) do update
    set nama_bank = excluded.nama_bank,
        nomor_rekening = excluded.nomor_rekening,
        atas_nama = excluded.atas_nama,
        updated_at = now()
  returning * into v_w;
  return v_w;
end;
$$;
revoke execute on function public.umkm_atur_rekening(uuid, text, text, text) from public, anon;
grant execute on function public.umkm_atur_rekening(uuid, text, text, text) to authenticated;

-- ---------------------------------------------------------------- 10. Jadwal otomatis 23:59 WIB (16:59 UTC)
do $$
begin
  create extension if not exists pg_cron with schema pg_catalog;
exception when others then
  raise notice 'pg_cron tidak dapat diaktifkan: %', sqlerrm;
end $$;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    if exists (select 1 from cron.job where jobname = 'shareasa-pencairan-harian') then
      perform cron.unschedule('shareasa-pencairan-harian');
    end if;
    perform cron.schedule('shareasa-pencairan-harian', '59 16 * * *', 'select public.jalankan_pencairan_harian()');
  end if;
exception when others then
  raise notice 'Jadwal pencairan tidak dibuat: %', sqlerrm;
end $$;

notify pgrst, 'reload schema';
