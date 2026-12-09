-- =============================================================================
-- Shareasa — Kelengkapan Fitur E-Commerce (13 Komponen + 8 Fitur Unik)
-- & Panel Admin Terpisah (RLS Ketat, Analitik, Voucher, Retur, Ulasan, Komunitas)
-- =============================================================================

-- ---------------------------------------------------------------- 1. Private schema & Admin helper
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select auth.uid()) is not null
    and (
      exists (
        select 1 from public.profiles p
        where p.id = (select auth.uid()) and p.role = 'admin'
      )
      or coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'admin', false)
    );
$$;

revoke execute on function private.is_admin() from public, anon;
grant execute on function private.is_admin() to authenticated;

-- ---------------------------------------------------------------- 2. Perluas peran & proteksi profiles
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check check (role in ('donatur', 'umkm', 'penerima', 'admin'));

-- Pendaftaran mandiri tetap dibatasi ke 3 peran publik (tidak pernah bisa menjadi admin).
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
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user = 'authenticated' and not private.is_admin() then
    new.poin := old.poin;
    new.terverifikasi := old.terverifikasi;
    new.role := old.role;
  end if;
  new.updated_at := now();
  return new;
end;
$$;
revoke execute on function public.protect_profile_fields() from public, anon;

-- Kebijakan RLS Admin pada tabel lama
drop policy if exists "Admin reads all profiles" on public.profiles;
create policy "Admin reads all profiles" on public.profiles
  for select to authenticated using ((select private.is_admin()));

drop policy if exists "Admin updates all profiles" on public.profiles;
create policy "Admin updates all profiles" on public.profiles
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

drop policy if exists "Admin manages umkm" on public.umkm;
create policy "Admin manages umkm" on public.umkm
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

drop policy if exists "Admin manages products" on public.products;
create policy "Admin manages products" on public.products
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

drop policy if exists "Admin reads all orders" on public.orders;
create policy "Admin reads all orders" on public.orders
  for select to authenticated using ((select private.is_admin()));

drop policy if exists "Admin updates all orders" on public.orders;
create policy "Admin updates all orders" on public.orders
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

drop policy if exists "Admin reads all requests" on public.food_requests;
create policy "Admin reads all requests" on public.food_requests
  for select to authenticated using ((select private.is_admin()));

drop policy if exists "Admin updates all requests" on public.food_requests;
create policy "Admin updates all requests" on public.food_requests
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

drop policy if exists "Admin reads all notifications" on public.notifications;
create policy "Admin reads all notifications" on public.notifications
  for select to authenticated using ((select private.is_admin()));

drop policy if exists "Admin inserts notifications" on public.notifications;
create policy "Admin inserts notifications" on public.notifications
  for insert to authenticated with check ((select private.is_admin()));

-- Agar penghapusan produk oleh admin tidak gagal jika pernah dipakai di orders
alter table public.orders drop constraint if exists orders_product_id_fkey;
alter table public.orders
  add constraint orders_product_id_fkey
  foreign key (product_id) references public.products(id) on delete set null;

-- ---------------------------------------------------------------- 3. Perluasan kolom products & orders
alter table public.products
  add column if not exists galeri_url jsonb not null default '[]'::jsonb,
  add column if not exists video_url text,
  add column if not exists spesifikasi jsonb not null default '{}'::jsonb;

alter table public.orders
  add column if not exists kurir text not null default 'Relawan Shareasa',
  add column if not exists ongkir numeric not null default 0,
  add column if not exists nomor_resi text,
  add column if not exists kode_voucher text,
  add column if not exists diskon numeric not null default 0,
  add column if not exists mata_uang text not null default 'IDR',
  add column if not exists gateway_ref text;

-- ---------------------------------------------------------------- 4. Tabel baru E-Commerce

-- 4a. vouchers
create table if not exists public.vouchers (
  id uuid primary key default gen_random_uuid(),
  kode text not null unique,
  judul text not null,
  deskripsi text not null default '',
  tipe_diskon text not null check (tipe_diskon in ('percent', 'fixed', 'free_shipping')),
  nilai numeric not null check (nilai >= 0),
  maks_diskon numeric not null default 0,
  min_belanja numeric not null default 0,
  kuota integer not null default 100,
  terpakai integer not null default 0,
  aktif boolean not null default true,
  berlaku_hingga timestamptz,
  created_at timestamptz not null default now()
);
alter table public.vouchers enable row level security;
grant select on public.vouchers to anon, authenticated;
grant insert, update, delete on public.vouchers to authenticated;

drop policy if exists "Public reads active vouchers" on public.vouchers;
create policy "Public reads active vouchers" on public.vouchers
  for select to anon, authenticated
  using (aktif = true or (select private.is_admin()));

drop policy if exists "Admin manages vouchers" on public.vouchers;
create policy "Admin manages vouchers" on public.vouchers
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- 4b. wishlists
create table if not exists public.wishlists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (user_id, product_id)
);
alter table public.wishlists enable row level security;
create index if not exists wishlists_user_idx on public.wishlists(user_id, created_at desc);
create index if not exists wishlists_product_idx on public.wishlists(product_id);
grant select, insert, delete on public.wishlists to authenticated;

drop policy if exists "User reads own wishlist" on public.wishlists;
create policy "User reads own wishlist" on public.wishlists
  for select to authenticated
  using ((select auth.uid()) = user_id or (select private.is_admin()));

drop policy if exists "User inserts own wishlist" on public.wishlists;
create policy "User inserts own wishlist" on public.wishlists
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "User deletes own wishlist" on public.wishlists;
create policy "User deletes own wishlist" on public.wishlists
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 4c. product_reviews
create table if not exists public.product_reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  umkm_id uuid not null references public.umkm(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  nama_pengulas text not null,
  rating integer not null check (rating between 1 and 5),
  komentar text not null default '',
  foto_url text,
  terverifikasi boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.product_reviews enable row level security;
create index if not exists product_reviews_product_idx on public.product_reviews(product_id, created_at desc);
create index if not exists product_reviews_umkm_idx on public.product_reviews(umkm_id, created_at desc);
create index if not exists product_reviews_user_idx on public.product_reviews(user_id);
grant select on public.product_reviews to anon, authenticated;
grant insert, delete on public.product_reviews to authenticated;

drop policy if exists "Public reads reviews" on public.product_reviews;
create policy "Public reads reviews" on public.product_reviews
  for select to anon, authenticated using (true);

drop policy if exists "User inserts own review" on public.product_reviews;
create policy "User inserts own review" on public.product_reviews
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Owner or admin deletes review" on public.product_reviews;
create policy "Owner or admin deletes review" on public.product_reviews
  for delete to authenticated
  using ((select auth.uid()) = user_id or (select private.is_admin()));

-- 4d. return_requests
create table if not exists public.return_requests (
  id uuid primary key default gen_random_uuid(),
  kode text not null unique,
  order_id uuid references public.orders(id) on delete set null,
  order_kode text not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  nama_pemohon text not null,
  alasan text not null,
  detail text not null default '',
  solusi_diminta text not null default 'Penggantian Paket'
    check (solusi_diminta in ('Penggantian Paket', 'Pengembalian Dana', 'Kredit Donasi')),
  foto_bukti_url text,
  status text not null default 'diajukan'
    check (status in ('diajukan', 'diproses', 'disetujui', 'ditolak', 'selesai')),
  catatan_admin text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.return_requests enable row level security;
create index if not exists return_requests_user_idx on public.return_requests(user_id, created_at desc);
create index if not exists return_requests_status_idx on public.return_requests(status, created_at desc);
create index if not exists return_requests_order_idx on public.return_requests(order_id);
grant select, insert, update, delete on public.return_requests to authenticated;

drop policy if exists "User or admin reads return requests" on public.return_requests;
create policy "User or admin reads return requests" on public.return_requests
  for select to authenticated
  using ((select auth.uid()) = user_id or (select private.is_admin()));

drop policy if exists "User inserts return request" on public.return_requests;
create policy "User inserts return request" on public.return_requests
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Admin updates return request" on public.return_requests;
create policy "Admin updates return request" on public.return_requests
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

drop policy if exists "Admin deletes return request" on public.return_requests;
create policy "Admin deletes return request" on public.return_requests
  for delete to authenticated
  using ((select private.is_admin()));

-- 4e. community_posts (Social Technology / UGC)
create table if not exists public.community_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  nama_penulis text not null,
  peran_penulis text not null default 'donatur',
  judul text not null,
  isi text not null,
  tag text not null default 'Cerita Berbagi',
  foto_url text,
  likes_count integer not null default 0,
  created_at timestamptz not null default now()
);
alter table public.community_posts enable row level security;
create index if not exists community_posts_created_idx on public.community_posts(created_at desc);
create index if not exists community_posts_user_idx on public.community_posts(user_id);
grant select on public.community_posts to anon, authenticated;
grant insert, update, delete on public.community_posts to authenticated;

drop policy if exists "Public reads community posts" on public.community_posts;
create policy "Public reads community posts" on public.community_posts
  for select to anon, authenticated using (true);

drop policy if exists "User inserts own community post" on public.community_posts;
create policy "User inserts own community post" on public.community_posts
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Owner or admin updates community post" on public.community_posts;
create policy "Owner or admin updates community post" on public.community_posts
  for update to authenticated
  using ((select auth.uid()) = user_id or (select private.is_admin()))
  with check ((select auth.uid()) = user_id or (select private.is_admin()));

drop policy if exists "Owner or admin deletes community post" on public.community_posts;
create policy "Owner or admin deletes community post" on public.community_posts
  for delete to authenticated
  using ((select auth.uid()) = user_id or (select private.is_admin()));

-- 4f. analytics_events (Traffic, Conversion, AOV)
create table if not exists public.analytics_events (
  id uuid primary key default gen_random_uuid(),
  event_type text not null check (event_type in (
    'page_view', 'product_view', 'add_to_cart', 'checkout_start', 'order_completed', 'search', 'share'
  )),
  user_id uuid references public.profiles(id) on delete set null,
  session_id text not null default '',
  page_path text not null default '',
  product_id uuid references public.products(id) on delete set null,
  order_value numeric not null default 0,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.analytics_events enable row level security;
create index if not exists analytics_events_type_idx on public.analytics_events(event_type, created_at desc);
create index if not exists analytics_events_created_idx on public.analytics_events(created_at desc);
create index if not exists analytics_events_user_idx on public.analytics_events(user_id);
create index if not exists analytics_events_product_idx on public.analytics_events(product_id);
grant insert on public.analytics_events to anon, authenticated;
grant select on public.analytics_events to authenticated;

drop policy if exists "Anyone logs analytics events" on public.analytics_events;
create policy "Anyone logs analytics events" on public.analytics_events
  for insert to anon, authenticated
  with check (user_id is null or user_id = (select auth.uid()));

drop policy if exists "Admin reads analytics events" on public.analytics_events;
create policy "Admin reads analytics events" on public.analytics_events
  for select to authenticated
  using ((select private.is_admin()));

-- ---------------------------------------------------------------- 5. RPCs Baru
create or replace function public.create_food_donation_v2(
  p_kode text,
  p_product_id uuid,
  p_porsi integer,
  p_jadwal text,
  p_metode text,
  p_catatan text default null,
  p_alamat_penerima text default null,
  p_kurir text default 'Relawan Shareasa',
  p_ongkir numeric default 0,
  p_kode_voucher text default null,
  p_diskon numeric default 0,
  p_mata_uang text default 'IDR',
  p_gateway_ref text default null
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
  v_subtotal numeric;
  v_ongkir numeric := greatest(0, coalesce(p_ongkir, 0));
  v_diskon numeric := greatest(0, coalesce(p_diskon, 0));
  v_total numeric;
  v_kurir text := coalesce(nullif(trim(p_kurir), ''), 'Relawan Shareasa');
  v_resi text;
  v_status_bayar text;
  v_ref text;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if p_kode !~ '^DON-[0-9]{4}-[0-9A-Z]{3,8}$' then raise exception 'Kode donasi tidak valid.'; end if;
  if p_porsi < 1 or p_porsi > 100 then raise exception 'Porsi harus 1–100.'; end if;

  select * into v_prod from public.products where id = p_product_id and tersedia for update;
  if not found then raise exception 'Paket makanan tidak tersedia.'; end if;
  select * into v_umkm from public.umkm where id = v_prod.umkm_id;
  select nama_lengkap into v_nama from public.profiles where id = v_uid;

  if p_kode_voucher is not null and trim(p_kode_voucher) <> '' then
    update public.vouchers
      set terpakai = terpakai + 1
      where upper(kode) = upper(trim(p_kode_voucher))
        and aktif = true
        and (kuota <= 0 or terpakai < kuota);
  end if;

  v_subtotal := v_prod.harga * p_porsi;
  v_total := greatest(0, v_subtotal - v_diskon + v_ongkir);
  v_resi := 'SHR-' || upper(coalesce(nullif(left(regexp_replace(v_kurir, '[^A-Za-z]', '', 'g'), 3), ''), 'RLW'))
    || '-' || to_char(now(), 'YYMMDD')
    || '-' || upper(substr(md5(p_kode || clock_timestamp()::text), 1, 5));
  v_status_bayar := case when upper(p_metode) like '%COD%' then 'menunggu' else 'simulasi' end;
  v_ref := coalesce(nullif(trim(p_gateway_ref), ''), 'SBX-' || upper(substr(md5(p_kode || clock_timestamp()::text), 1, 8)));

  insert into public.orders (
    kode, donor_id, product_id, umkm_id, jenis, mode, nama_makanan, nama_donatur,
    jumlah, harga_satuan, total_harga, metode_bayar, status_bayar, status, jadwal, catatan,
    alamat_penerima, kurir, ongkir, nomor_resi, kode_voucher, diskon, mata_uang, gateway_ref,
    lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_prod.id, v_umkm.id, 'makanan', 'sponsor_umkm', v_prod.nama_produk, v_nama,
    p_porsi, v_prod.harga, v_total, p_metode, v_status_bayar, 'pending', p_jadwal, p_catatan,
    p_alamat_penerima, v_kurir, v_ongkir, v_resi, nullif(trim(p_kode_voucher), ''), v_diskon,
    coalesce(nullif(trim(p_mata_uang), ''), 'IDR'), v_ref,
    v_umkm.nama_umkm || ' (Menunggu Konfirmasi)', 'Estimasi 40 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Donasi Diterima',
        'desc', 'Pembayaran ' || p_metode || ' (' || v_ref || ') · Resi ' || v_resi, 'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', true),
      jsonb_build_object('key', 'accepted', 'label', 'Dikonfirmasi UMKM', 'desc', 'Menunggu konfirmasi mitra', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'preparing', 'label', 'Sedang Disiapkan', 'desc', p_porsi || ' porsi dimasak & dikemas', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'ready', 'label', 'Siap Disalurkan (' || v_kurir || ')', 'desc', 'Resi ' || v_resi, 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'completed', 'label', 'Selesai Diterima', 'desc', 'Seluruh porsi tersalurkan', 'time', '-', 'done', false, 'current', false)
    )
  ) returning * into v_order;

  update public.products
    set porsi_didanai = porsi_didanai + p_porsi, stok = stok + p_porsi, updated_at = now()
    where id = v_prod.id;
  update public.profiles set poin = poin + p_porsi * 10 where id = v_uid;

  insert into public.analytics_events (event_type, user_id, session_id, page_path, product_id, order_value, metadata)
  values ('order_completed', v_uid, 'app', '/donor/donate/confirm', v_prod.id, v_total,
    jsonb_build_object('kurir', v_kurir, 'metode', p_metode, 'porsi', p_porsi));

  perform public.notify(v_uid, 'Donasi', 'Donasi Berhasil Dibuat!',
    p_porsi || ' porsi ' || v_prod.nama_produk || ' (' || v_kurir || ' · Resi ' || v_resi || ').',
    'Donasi ' || v_order.kode || ' tercatat dengan resi ' || v_resi || ' dan diteruskan ke mitra UMKM.',
    '/donor/donation/' || v_order.kode || '/track');
  perform public.notify(v_umkm.owner_id, 'Distribusi', 'Sponsor Donasi ' || p_porsi || ' Porsi Diterima',
    'Donatur ' || coalesce(v_nama, '-') || ' mensponsori ' || p_porsi || ' porsi ' || v_prod.nama_produk || '.',
    'Pesanan donasi ' || v_order.kode || ' (Kurir: ' || v_kurir || ', Resi: ' || v_resi || ') tercatat.',
    '/umkm/distributions/' || v_order.kode || '/status');
  return v_order;
end;
$$;
revoke execute on function public.create_food_donation_v2(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text) from public, anon;
grant execute on function public.create_food_donation_v2(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text) to authenticated;

create or replace function public.admin_update_order_logistics(
  p_order uuid,
  p_status text,
  p_kurir text default null,
  p_nomor_resi text default null
) returns public.orders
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
  v_kurir text;
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;
  select * into v_order from public.orders where id = p_order for update;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;
  if p_status not in ('pending', 'dibayar', 'diterima', 'diproses', 'siap', 'disalurkan', 'dibatalkan') then
    raise exception 'Status tidak valid.';
  end if;

  v_key := case p_status
    when 'pending' then 'pending'
    when 'dibayar' then 'accepted'
    when 'diterima' then 'accepted'
    when 'diproses' then 'preparing'
    when 'siap' then 'ready'
    when 'disalurkan' then 'completed'
    else null end;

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

  v_step := case p_status when 'pending' then 0 when 'dibayar' then 1 when 'diterima' then 1 when 'diproses' then 2
    when 'siap' then 3 when 'disalurkan' then 4 else v_order.progres_lokasi end;
  v_kurir := coalesce(nullif(trim(p_kurir), ''), v_order.kurir, 'Relawan Shareasa');
  v_loc := case p_status
    when 'pending' then 'Menunggu Konfirmasi'
    when 'dibayar' then 'Pembayaran Terverifikasi'
    when 'diterima' then 'Sedang Dikemas'
    when 'diproses' then 'Dalam Perjalanan (' || v_kurir || ')'
    when 'siap' then 'Siap Diserahkan (' || v_kurir || ')'
    when 'disalurkan' then 'Tiba di Titik Penyaluran Penerima Manfaat'
    when 'dibatalkan' then 'Dibatalkan oleh Admin'
    else v_order.lokasi_terkini end;
  v_eta := case p_status when 'disalurkan' then 'Sudah Tersalurkan' when 'siap' then 'Estimasi 5 menit'
    when 'diproses' then 'Estimasi 15 menit' when 'diterima' then 'Estimasi 30 menit' when 'dibatalkan' then 'Dibatalkan'
    else v_order.eta end;

  update public.orders
    set status = p_status,
        kurir = v_kurir,
        nomor_resi = coalesce(nullif(trim(p_nomor_resi), ''), v_order.nomor_resi),
        linimasa = v_steps,
        progres_lokasi = v_step,
        lokasi_terkini = v_loc,
        eta = v_eta,
        updated_at = now()
    where id = p_order
    returning * into v_order;

  perform public.notify(
    v_order.donor_id,
    case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
    'Update Logistik dari Admin',
    v_order.nama_makanan || ': ' || v_loc || coalesce(' · Resi ' || v_order.nomor_resi, ''),
    'Admin memperbarui status transaksi ' || v_order.kode || ' menjadi ' || p_status || '.',
    '/donor/donation/' || v_order.kode || '/track'
  );
  return v_order;
end;
$$;
revoke execute on function public.admin_update_order_logistics(uuid, text, text, text) from public, anon;
grant execute on function public.admin_update_order_logistics(uuid, text, text, text) to authenticated;

create or replace function public.get_admin_dashboard_summary()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_traffic integer;
  v_sessions integer;
  v_product_views integer;
  v_add_to_cart integer;
  v_checkout_starts integer;
  v_completed_events integer;
  v_orders_count integer;
  v_gmv numeric;
  v_portions integer;
  v_aov numeric;
  v_conversion numeric;
  v_users integer;
  v_umkm integer;
  v_products integer;
  v_low_stock integer;
  v_pending_returns integer;
  v_by_status jsonb;
  v_by_payment jsonb;
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;

  select count(*) filter (where event_type = 'page_view'),
         count(distinct nullif(session_id, '')),
         count(*) filter (where event_type = 'product_view'),
         count(*) filter (where event_type = 'add_to_cart'),
         count(*) filter (where event_type = 'checkout_start'),
         count(*) filter (where event_type = 'order_completed')
    into v_traffic, v_sessions, v_product_views, v_add_to_cart, v_checkout_starts, v_completed_events
    from public.analytics_events;

  select count(*) filter (where status <> 'dibatalkan'),
         coalesce(sum(total_harga) filter (where status <> 'dibatalkan'), 0),
         coalesce(sum(jumlah) filter (where status <> 'dibatalkan'), 0)
    into v_orders_count, v_gmv, v_portions
    from public.orders;

  v_aov := case when v_orders_count > 0 then round(v_gmv / v_orders_count, 0) else 0 end;
  v_conversion := case
    when v_traffic > 0 then round((greatest(v_orders_count, v_completed_events)::numeric / v_traffic::numeric) * 100, 2)
    else 0 end;

  select count(*) into v_users from public.profiles;
  select count(*) into v_umkm from public.umkm;
  select count(*), count(*) filter (where stok <= 5) into v_products, v_low_stock from public.products;
  select count(*) into v_pending_returns from public.return_requests where status in ('diajukan', 'diproses');

  select coalesce(jsonb_object_agg(status, cnt), '{}'::jsonb) into v_by_status
    from (select status, count(*) as cnt from public.orders group by status) s;
  select coalesce(jsonb_object_agg(metode, cnt), '{}'::jsonb) into v_by_payment
    from (select coalesce(metode_bayar, 'Lainnya') as metode, count(*) as cnt from public.orders group by 1) p;

  return jsonb_build_object(
    'traffic_views', v_traffic,
    'unique_sessions', greatest(v_sessions, 1),
    'product_views', v_product_views,
    'add_to_cart', v_add_to_cart,
    'checkout_starts', v_checkout_starts,
    'completed_orders', v_orders_count,
    'conversion_rate', v_conversion,
    'aov', v_aov,
    'total_gmv', v_gmv,
    'total_portions', v_portions,
    'total_users', v_users,
    'total_umkm', v_umkm,
    'total_products', v_products,
    'low_stock_products', v_low_stock,
    'pending_returns', v_pending_returns,
    'orders_by_status', v_by_status,
    'orders_by_payment', v_by_payment
  );
end;
$$;
revoke execute on function public.get_admin_dashboard_summary() from public, anon;
grant execute on function public.get_admin_dashboard_summary() to authenticated;

create or replace function public.like_community_post(p_post_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_likes integer;
begin
  if auth.uid() is null then raise exception 'Harus login.'; end if;
  update public.community_posts
    set likes_count = likes_count + 1
    where id = p_post_id
    returning likes_count into v_likes;
  return coalesce(v_likes, 0);
end;
$$;
revoke execute on function public.like_community_post(uuid) from public, anon;
grant execute on function public.like_community_post(uuid) to authenticated;

-- ---------------------------------------------------------------- 6. Seed Data Awal (Idempoten)

-- 6a. Voucher aktif
insert into public.vouchers (kode, judul, deskripsi, tipe_diskon, nilai, maks_diskon, min_belanja, kuota, aktif)
values
  ('BERBAGI10', 'Diskon Berbagi 10%', 'Potongan 10% hingga Rp25.000 untuk donasi makanan min. Rp30.000.', 'percent', 10, 25000, 30000, 500, true),
  ('SHAREASA5K', 'Potongan Langsung Rp5.000', 'Hemat Rp5.000 untuk semua paket sponsor UMKM min. Rp20.000.', 'fixed', 5000, 5000, 20000, 300, true),
  ('JUMATBERKAH', 'Promo Jumat Berkah 15%', 'Diskon 15% maks. Rp35.000 khusus penyaluran berkah min. Rp50.000.', 'percent', 15, 35000, 50000, 200, true),
  ('ONGKIRGRATIS', 'Gratis Ongkir Kurir', 'Subsidi ongkir hingga Rp15.000 untuk kurir JNE, J&T, SiCepat, atau GoSend.', 'free_shipping', 15000, 15000, 0, 1000, true)
on conflict (kode) do nothing;

-- 6b. Lengkapi video & spesifikasi pada produk yang sudah ada (jika masih kosong)
update public.products
set
  video_url = coalesce(video_url, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
  spesifikasi = case
    when spesifikasi = '{}'::jsonb then jsonb_build_object(
      'Berat Bersih', '± 420 gram / porsi',
      'Estimasi Kalori', '520 kkal',
      'Kemasan', 'Food-grade ramah lingkungan',
      'Sertifikasi', 'Halal & Higienis Dapur UMKM'
    )
    else spesifikasi
  end
where video_url is null or spesifikasi = '{}'::jsonb;

-- 6c. Isi nomor resi untuk orders yang belum punya resi
update public.orders
set
  kurir = coalesce(nullif(kurir, ''), 'Relawan Shareasa'),
  nomor_resi = coalesce(nomor_resi, 'SHR-RLW-' || upper(substr(md5(id::text), 1, 8))),
  gateway_ref = coalesce(gateway_ref, 'SBX-' || upper(substr(md5(id::text), 1, 6)))
where nomor_resi is null;

-- 6d. Baseline analitik agar Admin Analytics langsung menampilkan data realistis
insert into public.analytics_events (event_type, session_id, page_path, order_value, created_at)
select v.event_type, 'seed-' || g.n, v.page_path, v.order_value, now() - ((g.n % 7) || ' days')::interval
from (
  values
    ('page_view', '/donor/home', 0, 120),
    ('product_view', '/donor/food/sample', 0, 68),
    ('add_to_cart', '/donor/cart', 0, 29),
    ('checkout_start', '/donor/donate/summary', 0, 16),
    ('order_completed', '/donor/donate/confirm', 95000, 9),
    ('search', '/donor/discover', 0, 34),
    ('share', '/donor/food/sample', 0, 14)
) as v(event_type, page_path, order_value, cnt)
cross join lateral generate_series(1, v.cnt) as g(n)
where not exists (select 1 from public.analytics_events limit 1);

-- 6e. Sampel ulasan & postingan komunitas jika tabel masih kosong
do $$
declare
  v_prof uuid;
  v_prod uuid;
  v_umkm uuid;
begin
  select id into v_prof from public.profiles order by created_at asc limit 1;
  select id, umkm_id into v_prod, v_umkm from public.products order by created_at asc limit 1;

  if v_prof is not null and v_prod is not null and not exists (select 1 from public.product_reviews limit 1) then
    insert into public.product_reviews (product_id, umkm_id, user_id, nama_pengulas, rating, komentar, terverifikasi)
    values
      (v_prod, v_umkm, v_prof, 'Nadia Kusuma', 5, 'Porsinya besar, hangat, dan pengemasan sangat rapi. Penyaluran ke posko cepat sekali!', true),
      (v_prod, v_umkm, v_prof, 'Achlano Affan', 5, 'Alhamdulillah amanah. Bukti serah terima lengkap dan UMKM sangat responsif di chat.', true);
  end if;

  if v_prof is not null and not exists (select 1 from public.community_posts limit 1) then
    insert into public.community_posts (user_id, nama_penulis, peran_penulis, judul, isi, tag, likes_count)
    values
      (v_prof, 'Nadia Kusuma', 'donatur', 'Berbagi 20 Porsi Jumat Berkah di Rungkut',
       'Minggu ini kami patungan bersama teman kantor untuk mensponsori 20 porsi makan siang dari UMKM lokal. Semua tersalurkan tepat waktu dengan foto bukti lengkap!',
       'Jumat Berkah', 24),
      (v_prof, 'Warung Nasi Ibu Sari', 'umkm', 'Terima Kasih Para Donatur Surabaya',
       'Hari ini dapur kami kembali menyalurkan 35 porsi makanan hangat kepada pekerja harian dan warga sekitar. Semoga menjadi berkah untuk kita semua.',
       'Cerita UMKM', 18),
      (v_prof, 'Hendra Wijaya', 'penerima', 'Sangat Terbantu di Akhir Bulan',
       'Proses pengajuan lewat Shareasa sangat mudah dan ramah. Kode ambil langsung diverifikasi di warung tanpa ribet.',
       'Apresiasi', 31);
  end if;
end $$;
