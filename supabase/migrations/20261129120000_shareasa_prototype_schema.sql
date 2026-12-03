-- =============================================================================
-- Shareasa — skema untuk implementasi prototipe (Fase 8)
--
-- Sifat migrasi: ADITIF. Tidak ada tabel/kolom/baris yang dihapus.
--  * Memperluas tabel lama: profiles, umkm, products, orders (= donasi & fidyah)
--  * Tabel baru: food_requests, notifications, chat_messages
--  * RPC aman (SECURITY DEFINER + validasi) untuk operasi lintas pengguna
--  * Trigger notifikasi otomatis
--  * Bucket Storage: product-images, proof-photos, avatars
--  * Perbaikan peringatan keamanan advisor (handle_new_user)
--
-- Aturan bisnis yang BELUM dikonfirmasi (lihat README → Keputusan Bisnis):
--  * tarif fidyah 45.000 / 60.000 / 75.000 per hari & konversi 1 porsi = Rp20.000
--  * poin donatur = 10 per porsi
--  * pembayaran: status_bayar = 'simulasi' sampai payment gateway tersedia
-- =============================================================================

-- ---------------------------------------------------------------- profiles
alter table public.profiles
  add column if not exists email text,
  add column if not exists kota text,
  add column if not exists alamat text,
  add column if not exists bio text,
  add column if not exists poin integer not null default 0,
  add column if not exists jumlah_keluarga integer not null default 1,
  add column if not exists terverifikasi boolean not null default false,
  add column if not exists avatar_url text,
  add column if not exists updated_at timestamptz not null default now();

alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check check (role in ('donatur', 'umkm', 'penerima'));

-- Peran dari metadata pendaftaran (dibatasi ke 3 nilai yang sah).
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(new.raw_user_meta_data->>'role', 'donatur');
begin
  if v_role not in ('donatur', 'umkm', 'penerima') then
    v_role := 'donatur';
  end if;
  insert into public.profiles (id, nama_lengkap, no_hp, role, email)
  values (
    new.id,
    new.raw_user_meta_data->>'nama_lengkap',
    new.raw_user_meta_data->>'no_hp',
    v_role,
    new.email
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

-- Advisor: fungsi trigger tidak boleh dipanggil lewat API.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- Pengguna tidak boleh menaikkan poin / status verifikasi sendiri.
create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- Hanya update langsung dari aplikasi (peran `authenticated`) yang dibatasi;
  -- RPC SECURITY DEFINER (mis. penambahan poin donasi) berjalan sebagai pemilik fungsi.
  if current_user = 'authenticated' then
    new.poin := old.poin;
    new.terverifikasi := old.terverifikasi;
    new.role := old.role;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists protect_profile_fields on public.profiles;
create trigger protect_profile_fields
  before update on public.profiles
  for each row execute function public.protect_profile_fields();

-- ---------------------------------------------------------------- umkm
alter table public.umkm
  add column if not exists owner_id uuid references public.profiles(id) on delete set null,
  add column if not exists pemilik text,
  add column if not exists area text,
  add column if not exists jam_buka text,
  add column if not exists halal boolean not null default false,
  add column if not exists terverifikasi boolean not null default false,
  add column if not exists rating numeric(2, 1) not null default 0,
  add column if not exists total_tersalurkan integer not null default 0,
  add column if not exists lat double precision,
  add column if not exists lng double precision,
  add column if not exists foto_url text;

create unique index if not exists umkm_owner_id_key on public.umkm(owner_id) where owner_id is not null;

drop policy if exists "UMKM owner can insert own store" on public.umkm;
create policy "UMKM owner can insert own store" on public.umkm
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'umkm')
  );

drop policy if exists "UMKM owner can update own store" on public.umkm;
create policy "UMKM owner can update own store" on public.umkm
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- ---------------------------------------------------------------- products
alter table public.products
  add column if not exists kategori text not null default 'Nasi Box',
  add column if not exists label_diet text not null default 'Halal',
  add column if not exists stok integer not null default 0,
  add column if not exists kuota_harian integer not null default 0,
  add column if not exists porsi_didanai integer not null default 0,
  add column if not exists target_porsi integer not null default 0,
  add column if not exists tersedia boolean not null default true,
  add column if not exists waktu_masak text,
  add column if not exists batas_layak text,
  add column if not exists jam_ambil text,
  add column if not exists updated_at timestamptz not null default now();

alter table public.products drop constraint if exists products_stok_check;
alter table public.products add constraint products_stok_check check (stok >= 0);
alter table public.products drop constraint if exists products_harga_check;
alter table public.products add constraint products_harga_check check (harga >= 0);

create index if not exists products_umkm_id_idx on public.products(umkm_id);

create or replace function public.is_umkm_owner(p_umkm_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.umkm u where u.id = p_umkm_id and u.owner_id = auth.uid());
$$;
revoke execute on function public.is_umkm_owner(uuid) from public, anon;

drop policy if exists "UMKM owner can insert products" on public.products;
create policy "UMKM owner can insert products" on public.products
  for insert to authenticated with check (public.is_umkm_owner(umkm_id));

drop policy if exists "UMKM owner can update products" on public.products;
create policy "UMKM owner can update products" on public.products
  for update to authenticated
  using (public.is_umkm_owner(umkm_id)) with check (public.is_umkm_owner(umkm_id));

drop policy if exists "UMKM owner can delete products" on public.products;
create policy "UMKM owner can delete products" on public.products
  for delete to authenticated using (public.is_umkm_owner(umkm_id));

-- ---------------------------------------------------------------- orders (donasi & fidyah)
alter table public.orders
  add column if not exists kode text,
  add column if not exists umkm_id uuid references public.umkm(id) on delete set null,
  add column if not exists jenis text not null default 'makanan',
  add column if not exists mode text not null default 'sponsor_umkm',
  add column if not exists nama_makanan text,
  add column if not exists nama_donatur text,
  add column if not exists harga_satuan numeric not null default 0,
  add column if not exists fidyah_hari integer,
  add column if not exists fidyah_orang integer,
  add column if not exists tarif_per_hari numeric,
  add column if not exists niat text,
  add column if not exists metode_bayar text,
  add column if not exists status_bayar text not null default 'simulasi',
  add column if not exists jadwal text,
  add column if not exists diet_kustom text,
  add column if not exists waktu_masak_kustom text,
  add column if not exists batas_layak_kustom text,
  add column if not exists linimasa jsonb not null default '[]'::jsonb,
  add column if not exists progres_lokasi integer not null default 0,
  add column if not exists lokasi_terkini text,
  add column if not exists eta text,
  add column if not exists diterima_oleh text,
  add column if not exists lokasi_serah text,
  add column if not exists catatan_serah text,
  add column if not exists kode_verifikasi text,
  add column if not exists waktu_serah timestamptz,
  add column if not exists rating integer,
  add column if not exists ulasan text,
  add column if not exists updated_at timestamptz not null default now();

alter table public.orders drop constraint if exists orders_status_check;
alter table public.orders add constraint orders_status_check
  check (status in ('pending', 'dibayar', 'diterima', 'diproses', 'siap', 'disalurkan', 'dibatalkan'));
alter table public.orders drop constraint if exists orders_jenis_check;
alter table public.orders add constraint orders_jenis_check check (jenis in ('makanan', 'fidyah'));
alter table public.orders drop constraint if exists orders_mode_check;
alter table public.orders add constraint orders_mode_check check (mode in ('sponsor_umkm', 'donasi_langsung'));
alter table public.orders drop constraint if exists orders_status_bayar_check;
alter table public.orders add constraint orders_status_bayar_check
  check (status_bayar in ('simulasi', 'menunggu', 'lunas', 'gagal', 'tidak_perlu'));
alter table public.orders drop constraint if exists orders_rating_check;
alter table public.orders add constraint orders_rating_check check (rating is null or rating between 1 and 5);

create unique index if not exists orders_kode_key on public.orders(kode) where kode is not null;
create index if not exists orders_donor_id_idx on public.orders(donor_id);
create index if not exists orders_umkm_id_idx on public.orders(umkm_id);

drop policy if exists "Donor can read own orders" on public.orders;
create policy "Donor can read own orders" on public.orders
  for select to authenticated using (donor_id = (select auth.uid()));

drop policy if exists "UMKM can read assigned orders" on public.orders;
create policy "UMKM can read assigned orders" on public.orders
  for select to authenticated using (public.is_umkm_owner(umkm_id));
-- INSERT/UPDATE hanya lewat RPC di bawah (tidak ada policy tulis langsung).

-- ---------------------------------------------------------------- food_requests
create table if not exists public.food_requests (
  id uuid primary key default gen_random_uuid(),
  kode text not null unique,
  penerima_id uuid not null references public.profiles(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  umkm_id uuid references public.umkm(id) on delete set null,
  nama_makanan text not null,
  nama_penerima text,
  hp_penerima text,
  porsi integer not null check (porsi between 1 and 3),
  slot_ambil text not null,
  kode_ambil text not null,
  status text not null default 'diajukan'
    check (status in ('diajukan', 'disetujui', 'siap', 'diterima', 'ditolak')),
  catatan text,
  alasan_tolak text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.food_requests enable row level security;
create index if not exists food_requests_penerima_idx on public.food_requests(penerima_id);
create index if not exists food_requests_umkm_idx on public.food_requests(umkm_id);

drop policy if exists "Beneficiary reads own requests" on public.food_requests;
create policy "Beneficiary reads own requests" on public.food_requests
  for select to authenticated using (penerima_id = (select auth.uid()));
drop policy if exists "UMKM reads incoming requests" on public.food_requests;
create policy "UMKM reads incoming requests" on public.food_requests
  for select to authenticated using (public.is_umkm_owner(umkm_id));

-- ---------------------------------------------------------------- notifications
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  kategori text not null,
  judul text not null,
  ringkasan text not null,
  isi text not null,
  rute_tujuan text,
  dibaca boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.notifications enable row level security;
create index if not exists notifications_user_idx on public.notifications(user_id, created_at desc);

drop policy if exists "User reads own notifications" on public.notifications;
create policy "User reads own notifications" on public.notifications
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "User marks own notifications" on public.notifications;
create policy "User marks own notifications" on public.notifications
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create or replace function public.notify(
  p_user uuid, p_kategori text, p_judul text, p_ringkasan text, p_isi text, p_rute text
) returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.notifications (user_id, kategori, judul, ringkasan, isi, rute_tujuan)
  select p_user, p_kategori, p_judul, p_ringkasan, p_isi, p_rute
  where p_user is not null;
$$;
revoke execute on function public.notify(uuid, text, text, text, text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- chat_messages
create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  pengirim_id uuid not null references public.profiles(id) on delete cascade,
  peran_pengirim text not null check (peran_pengirim in ('donatur', 'umkm')),
  isi text not null check (char_length(isi) between 1 and 1000),
  dibaca boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.chat_messages enable row level security;
create index if not exists chat_messages_order_idx on public.chat_messages(order_id, created_at);

create or replace function public.can_access_order(p_order uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.orders o
    where o.id = p_order
      and (o.donor_id = auth.uid() or public.is_umkm_owner(o.umkm_id))
  );
$$;
revoke execute on function public.can_access_order(uuid) from public, anon;

drop policy if exists "Participants read chat" on public.chat_messages;
create policy "Participants read chat" on public.chat_messages
  for select to authenticated using (public.can_access_order(order_id));
drop policy if exists "Participants send chat" on public.chat_messages;
create policy "Participants send chat" on public.chat_messages
  for insert to authenticated
  with check (pengirim_id = (select auth.uid()) and public.can_access_order(order_id));
drop policy if exists "Participants mark chat read" on public.chat_messages;
create policy "Participants mark chat read" on public.chat_messages
  for update to authenticated
  using (public.can_access_order(order_id)) with check (public.can_access_order(order_id));

-- ---------------------------------------------------------------- RPC: donasi makanan
create or replace function public.create_food_donation(
  p_kode text,
  p_product_id uuid,
  p_porsi integer,
  p_jadwal text,
  p_metode text,
  p_catatan text default null
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_prod public.products;
  v_umkm public.umkm;
  v_order public.orders;
  v_nama text;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if p_kode !~ '^DON-[0-9]{4}-[0-9A-Z]{3,8}$' then raise exception 'Kode donasi tidak valid.'; end if;
  if p_porsi < 1 or p_porsi > 100 then raise exception 'Porsi harus 1–100.'; end if;

  select * into v_prod from public.products where id = p_product_id and tersedia for update;
  if not found then raise exception 'Paket makanan tidak tersedia.'; end if;
  select * into v_umkm from public.umkm where id = v_prod.umkm_id;
  select nama_lengkap into v_nama from public.profiles where id = v_uid;

  insert into public.orders (
    kode, donor_id, product_id, umkm_id, jenis, mode, nama_makanan, nama_donatur,
    jumlah, harga_satuan, total_harga, metode_bayar, status_bayar, status, jadwal, catatan,
    lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_prod.id, v_umkm.id, 'makanan', 'sponsor_umkm', v_prod.nama_produk, v_nama,
    p_porsi, v_prod.harga, v_prod.harga * p_porsi, p_metode, 'simulasi', 'pending', p_jadwal, p_catatan,
    v_umkm.nama_umkm || ' (Menunggu Konfirmasi)', 'Estimasi 40 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Donasi Diterima',
        'desc', 'Pembayaran ' || p_metode || ' (simulasi) tercatat', 'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', true),
      jsonb_build_object('key', 'accepted', 'label', 'Dikonfirmasi UMKM', 'desc', 'Menunggu konfirmasi mitra', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'preparing', 'label', 'Sedang Disiapkan', 'desc', p_porsi || ' porsi dimasak & dikemas', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'ready', 'label', 'Siap Disalurkan', 'desc', 'Tersedia untuk penerima manfaat', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'completed', 'label', 'Selesai Diterima', 'desc', 'Seluruh porsi tersalurkan', 'time', '-', 'done', false, 'current', false)
    )
  ) returning * into v_order;

  update public.products
    set porsi_didanai = porsi_didanai + p_porsi, stok = stok + p_porsi, updated_at = now()
    where id = v_prod.id;
  -- Aturan prototipe (belum dikonfirmasi): 10 poin per porsi.
  update public.profiles set poin = poin + p_porsi * 10 where id = v_uid;

  perform public.notify(v_uid, 'Donasi', 'Donasi Berhasil Dibuat!',
    p_porsi || ' porsi ' || v_prod.nama_produk || ' telah diteruskan ke ' || v_umkm.nama_umkm || '.',
    'Donasi ' || v_order.kode || ' tercatat (pembayaran simulasi) dan diteruskan ke mitra UMKM.',
    '/donor/donation/' || v_order.kode || '/track');
  perform public.notify(v_umkm.owner_id, 'Distribusi', 'Sponsor Donasi ' || p_porsi || ' Porsi Diterima',
    'Donatur ' || coalesce(v_nama, '-') || ' mensponsori ' || p_porsi || ' porsi ' || v_prod.nama_produk || '.',
    'Pesanan donasi ' || v_order.kode || ' tercatat. Perbarui status setelah pengemasan selesai.',
    '/umkm/distributions/' || v_order.kode || '/status');
  return v_order;
end;
$$;
revoke execute on function public.create_food_donation(text, uuid, integer, text, text, text) from public, anon;
grant execute on function public.create_food_donation(text, uuid, integer, text, text, text) to authenticated;

-- ---------------------------------------------------------------- RPC: fidyah
create or replace function public.create_fidyah(
  p_kode text,
  p_umkm_id uuid,
  p_hari integer,
  p_orang integer,
  p_tarif integer,
  p_nama text,
  p_hp text,
  p_niat text,
  p_metode text
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_umkm public.umkm;
  v_total numeric;
  v_porsi integer;
  v_order public.orders;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if p_kode !~ '^FID-[0-9]{4}-[0-9A-Z]{3,8}$' then raise exception 'Kode fidyah tidak valid.'; end if;
  if p_hari not between 1 and 365 then raise exception 'Jumlah hari 1–365.'; end if;
  if p_orang not between 1 and 20 then raise exception 'Jumlah orang 1–20.'; end if;
  -- Tarif mengikuti prototipe; WAJIB dikonfirmasi tim sebelum produksi.
  if p_tarif not in (45000, 60000, 75000) then raise exception 'Tarif fidyah tidak dikenal.'; end if;
  if char_length(coalesce(p_niat, '')) < 10 then raise exception 'Niat minimal 10 karakter.'; end if;

  select * into v_umkm from public.umkm where id = p_umkm_id;
  if not found then raise exception 'Mitra UMKM tidak ditemukan.'; end if;

  v_total := p_hari * p_orang * p_tarif;
  v_porsi := greatest(1, round(v_total / 20000.0));

  insert into public.orders (
    kode, donor_id, umkm_id, jenis, mode, nama_makanan, nama_donatur, jumlah, total_harga,
    fidyah_hari, fidyah_orang, tarif_per_hari, niat, metode_bayar, status_bayar, status, jadwal, catatan,
    progres_lokasi, lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_umkm.id, 'fidyah', 'sponsor_umkm', 'Penyaluran Fidyah (' || p_hari || ' Hari)', p_nama, v_porsi,
    v_total, p_hari, p_orang, p_tarif, p_niat, p_metode, 'simulasi', 'diterima', 'Penyaluran dalam 24 jam',
    'Konversi Fidyah ±' || v_porsi || ' porsi makanan bergizi.',
    1, v_umkm.nama_umkm || ' (Dialokasikan ke Dapur)', 'Estimasi 35 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Pembayaran Fidyah Diterima', 'desc', p_metode || ' (simulasi) tercatat', 'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', false),
      jsonb_build_object('key', 'accepted', 'label', 'Dialokasikan ke Mitra UMKM', 'desc', v_umkm.nama_umkm || ' menerima amanah penyaluran', 'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', true),
      jsonb_build_object('key', 'preparing', 'label', 'Paket Makanan Disiapkan', 'desc', v_porsi || ' porsi dimasak segar', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'completed', 'label', 'Fidyah Tersalurkan', 'desc', 'Diserahkan kepada penerima manfaat', 'time', '-', 'done', false, 'current', false)
    )
  ) returning * into v_order;

  perform public.notify(v_umkm.owner_id, 'Fidyah', 'Amanah Fidyah Baru',
    'Fidyah ' || p_hari || ' hari (±' || v_porsi || ' porsi) dialokasikan ke toko Anda.',
    'Transaksi ' || v_order.kode || ' perlu disiapkan dan disalurkan.',
    '/umkm/distributions/' || v_order.kode || '/status');
  return v_order;
end;
$$;
revoke execute on function public.create_fidyah(text, uuid, integer, integer, integer, text, text, text, text) from public, anon;
grant execute on function public.create_fidyah(text, uuid, integer, integer, integer, text, text, text, text) to authenticated;

-- ---------------------------------------------------------------- RPC: status distribusi (UMKM)
create or replace function public.update_order_status(p_order uuid, p_status text)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
  v_key text;
  v_idx integer;
  v_steps jsonb;
  v_step integer;
  v_loc text;
  v_eta text;
begin
  select * into v_order from public.orders where id = p_order for update;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;
  if not public.is_umkm_owner(v_order.umkm_id) then raise exception 'Bukan UMKM penyalur transaksi ini.'; end if;
  if p_status not in ('pending', 'diterima', 'diproses', 'siap', 'disalurkan', 'dibatalkan') then
    raise exception 'Status tidak dikenal.';
  end if;

  v_key := case p_status when 'pending' then 'pending' when 'diterima' then 'accepted'
    when 'diproses' then 'preparing' when 'siap' then 'ready' when 'disalurkan' then 'completed' else null end;
  select (ord - 1)::integer into v_idx
    from jsonb_array_elements(v_order.linimasa) with ordinality as t(step, ord)
    where step->>'key' = v_key;

  if v_idx is not null then
    select jsonb_agg(
      step || jsonb_build_object(
        'done', (ord - 1) <= v_idx,
        'current', (ord - 1) = v_idx and p_status <> 'disalurkan',
        'time', case when (ord - 1) = v_idx then to_char(now(), 'HH24:MI') else step->>'time' end
      ) order by ord)
    into v_steps
    from jsonb_array_elements(v_order.linimasa) with ordinality as t(step, ord);
  else
    v_steps := v_order.linimasa;
  end if;

  v_step := case p_status when 'pending' then 0 when 'diterima' then 1 when 'diproses' then 2
    when 'siap' then 3 when 'disalurkan' then 4 else v_order.progres_lokasi end;
  v_loc := case p_status
    when 'pending' then 'Menunggu Konfirmasi' when 'diterima' then 'Sedang Dikemas'
    when 'diproses' then 'Relawan Menuju Posko' when 'siap' then '400 m dari Titik Salur'
    when 'disalurkan' then 'Tiba di Titik Penyaluran Penerima Manfaat' else v_order.lokasi_terkini end;
  v_eta := case p_status when 'disalurkan' then 'Sudah Tersalurkan' when 'siap' then 'Estimasi 5 menit'
    when 'diproses' then 'Estimasi 15 menit' when 'diterima' then 'Estimasi 30 menit' else v_order.eta end;

  update public.orders set status = p_status, linimasa = v_steps, progres_lokasi = v_step,
    lokasi_terkini = v_loc, eta = v_eta, updated_at = now()
  where id = p_order returning * into v_order;

  perform public.notify(v_order.donor_id, case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
    'Status Penyaluran Diperbarui',
    v_order.nama_makanan || ': ' || v_loc || '.',
    'Transaksi ' || v_order.kode || ' kini berstatus ' || p_status || '.',
    '/donor/donation/' || v_order.kode || '/track');
  return v_order;
end;
$$;
revoke execute on function public.update_order_status(uuid, text) from public, anon;

create or replace function public.complete_order_with_proof(
  p_order uuid, p_foto_url text, p_diterima_oleh text, p_lokasi text, p_catatan text
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
begin
  perform public.update_order_status(p_order, 'disalurkan');
  update public.orders set
    bukti_penyaluran_url = p_foto_url,
    diterima_oleh = p_diterima_oleh,
    lokasi_serah = p_lokasi,
    catatan_serah = p_catatan,
    kode_verifikasi = 'VER-' || right(kode, 3),
    waktu_serah = now(),
    lokasi_terkini = 'Tiba di ' || p_lokasi
  where id = p_order returning * into v_order;

  update public.umkm set total_tersalurkan = total_tersalurkan + v_order.jumlah where id = v_order.umkm_id;

  perform public.notify(v_order.donor_id, case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
    'Bukti Penyerahan Donasi Diunggah!',
    'Bukti selesai untuk ' || v_order.kode || ' telah diunggah.',
    v_order.jumlah || ' porsi ' || v_order.nama_makanan || ' telah diterima oleh ' || p_diterima_oleh || ' di ' || p_lokasi || '.',
    '/donor/donation/' || v_order.kode || '/proof');
  return v_order;
end;
$$;
revoke execute on function public.complete_order_with_proof(uuid, text, text, text, text) from public, anon;

create or replace function public.rate_order(p_order uuid, p_rating integer, p_ulasan text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_rating not between 1 and 5 then raise exception 'Rating 1–5.'; end if;
  update public.orders set rating = p_rating, ulasan = p_ulasan, updated_at = now()
  where id = p_order and donor_id = auth.uid() and status = 'disalurkan';
  if not found then raise exception 'Transaksi belum selesai atau bukan milik Anda.'; end if;
end;
$$;
revoke execute on function public.rate_order(uuid, integer, text) from public, anon;

-- ---------------------------------------------------------------- RPC: permintaan makanan (anti-oversell)
create or replace function public.request_food_portions(
  p_kode text, p_kode_ambil text, p_product_id uuid, p_porsi integer, p_slot text, p_catatan text default null
) returns public.food_requests
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_prof public.profiles;
  v_prod public.products;
  v_req public.food_requests;
begin
  select * into v_prof from public.profiles where id = v_uid;
  if v_prof.role is distinct from 'penerima' then raise exception 'Hanya penerima manfaat yang dapat meminta makanan.'; end if;
  if p_kode !~ '^REQ-[0-9]{4}-[0-9A-Z]{3,8}$' then raise exception 'Kode permintaan tidak valid.'; end if;
  if p_kode_ambil !~ '^SHR-[0-9]{4}$' then raise exception 'Kode pengambilan tidak valid.'; end if;
  if p_porsi not between 1 and 3 then raise exception 'Maksimal 3 porsi per permintaan.'; end if;

  select * into v_prod from public.products where id = p_product_id for update;
  if not found or not v_prod.tersedia then raise exception 'Makanan tidak tersedia.'; end if;
  if v_prod.stok < p_porsi then raise exception 'Stok tidak mencukupi.'; end if;

  update public.products set stok = stok - p_porsi, updated_at = now() where id = v_prod.id;

  insert into public.food_requests (
    kode, penerima_id, product_id, umkm_id, nama_makanan, nama_penerima, hp_penerima,
    porsi, slot_ambil, kode_ambil, catatan
  ) values (
    p_kode,
    v_uid, v_prod.id, v_prod.umkm_id, v_prod.nama_produk, v_prof.nama_lengkap, v_prof.no_hp,
    p_porsi, p_slot, p_kode_ambil, p_catatan
  ) returning * into v_req;

  perform public.notify(
    (select owner_id from public.umkm where id = v_prod.umkm_id), 'Permintaan',
    'Permintaan Makanan Baru Masuk',
    coalesce(v_prof.nama_lengkap, 'Penerima') || ' mengajukan ' || p_porsi || ' porsi ' || v_prod.nama_produk || '.',
    'Permintaan ' || v_req.kode || ' untuk slot ' || p_slot || '.',
    '/umkm/requests/' || v_req.kode);
  return v_req;
end;
$$;
revoke execute on function public.request_food_portions(text, text, uuid, integer, text, text) from public, anon;
grant execute on function public.request_food_portions(text, text, uuid, integer, text, text) to authenticated;

create or replace function public.update_request_status(p_request uuid, p_status text, p_alasan text default null)
returns public.food_requests
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req public.food_requests;
  v_is_umkm boolean;
begin
  select * into v_req from public.food_requests where id = p_request for update;
  if not found then raise exception 'Permintaan tidak ditemukan.'; end if;
  v_is_umkm := public.is_umkm_owner(v_req.umkm_id);

  if p_status = 'diterima' then
    if v_req.penerima_id <> auth.uid() and not v_is_umkm then raise exception 'Tidak diizinkan.'; end if;
  elsif p_status in ('disetujui', 'siap', 'ditolak') then
    if not v_is_umkm then raise exception 'Hanya UMKM tujuan yang dapat mengubah status.'; end if;
  else
    raise exception 'Status tidak dikenal.';
  end if;
  if v_req.status in ('diterima', 'ditolak') then raise exception 'Permintaan sudah selesai.'; end if;

  update public.food_requests
    set status = p_status, alasan_tolak = coalesce(p_alasan, alasan_tolak), updated_at = now()
    where id = p_request returning * into v_req;

  if p_status = 'ditolak' then
    update public.products set stok = stok + v_req.porsi where id = v_req.product_id;
  end if;

  perform public.notify(v_req.penerima_id, 'Pengambilan',
    case p_status when 'disetujui' then 'Permintaan Makanan Disetujui!'
      when 'siap' then 'Makanan Siap Diambil!' when 'ditolak' then 'Permintaan Makanan Ditolak'
      else 'Penerimaan Tercatat' end,
    v_req.nama_makanan || ' (' || v_req.porsi || ' porsi).',
    case p_status when 'siap' then 'Tunjukkan kode ' || v_req.kode_ambil || ' kepada kasir UMKM.'
      when 'ditolak' then 'Alasan: ' || coalesce(p_alasan, '-')
      else 'Status permintaan ' || v_req.kode || ': ' || p_status || '.' end,
    case p_status when 'siap' then '/beneficiary/request/' || v_req.kode || '/pickup'
      else '/beneficiary/request/' || v_req.kode || '/status' end);
  return v_req;
end;
$$;
revoke execute on function public.update_request_status(uuid, text, text) from public, anon;

-- ---------------------------------------------------------------- Storage
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true),
       ('proof-photos', 'proof-photos', true),
       ('avatars', 'avatars', true)
on conflict (id) do nothing;

-- File disimpan di folder `<auth.uid()>/...`; hanya pemilik folder yang boleh menulis.
drop policy if exists "Shareasa users upload own files" on storage.objects;
create policy "Shareasa users upload own files" on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('product-images', 'proof-photos', 'avatars')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists "Shareasa users update own files" on storage.objects;
create policy "Shareasa users update own files" on storage.objects
  for update to authenticated
  using (
    bucket_id in ('product-images', 'proof-photos', 'avatars')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists "Shareasa users delete own files" on storage.objects;
create policy "Shareasa users delete own files" on storage.objects
  for delete to authenticated
  using (
    bucket_id in ('product-images', 'proof-photos', 'avatars')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- ---------------------------------------------------------------- Realtime
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin alter publication supabase_realtime add table public.chat_messages; exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.food_requests; exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.notifications; exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.orders; exception when duplicate_object then null; end;
  end if;
end $$;

-- ---------------------------------------------------------------- Hak eksekusi RPC untuk pengguna login
grant execute on function public.is_umkm_owner(uuid) to authenticated;
grant execute on function public.can_access_order(uuid) to authenticated;
grant execute on function public.update_order_status(uuid, text) to authenticated;
grant execute on function public.complete_order_with_proof(uuid, text, text, text, text) to authenticated;
grant execute on function public.rate_order(uuid, integer, text) to authenticated;
grant execute on function public.update_request_status(uuid, text, text) to authenticated;
