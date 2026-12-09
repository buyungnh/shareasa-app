-- =============================================================================
-- Shareasa — Perbaikan RLS vouchers, Password Cost Admin, Bucket & Alur
-- Bukti Pembayaran (Unggah Bukti -> Konfirmasi / Tolak di Panel Admin)
-- =============================================================================

-- ---------------------------------------------------------------- 1. Fix RLS vouchers untuk anon (hindari 401 saat belum login)
drop policy if exists "Public reads active vouchers" on public.vouchers;
drop policy if exists "Anon reads active vouchers" on public.vouchers;
create policy "Anon reads active vouchers" on public.vouchers
  for select to anon using (aktif = true);

drop policy if exists "Authenticated reads vouchers" on public.vouchers;
create policy "Authenticated reads vouchers" on public.vouchers
  for select to authenticated using (aktif = true or (select private.is_admin()));

-- ---------------------------------------------------------------- 2. Pastikan bcrypt cost=10 untuk akun admin@shareasa.id
update auth.users
set
  encrypted_password = extensions.crypt('AdminShareasa#2026', extensions.gen_salt('bf', 10)),
  email_confirmed_at = coalesce(email_confirmed_at, now()),
  raw_app_meta_data = '{"provider":"email","providers":["email"],"role":"admin"}'::jsonb,
  updated_at = now()
where email = 'admin@shareasa.id';

-- ---------------------------------------------------------------- 3. Kolom bukti pembayaran & konfirmasi pada orders
alter table public.orders
  add column if not exists bukti_bayar_url text,
  add column if not exists catatan_bayar text,
  add column if not exists waktu_unggah_bayar timestamptz,
  add column if not exists dikonfirmasi_oleh uuid references public.profiles(id) on delete set null,
  add column if not exists waktu_konfirmasi_bayar timestamptz,
  add column if not exists alasan_tolak_bayar text;

alter table public.orders drop constraint if exists orders_status_bayar_check;
alter table public.orders add constraint orders_status_bayar_check
  check (status_bayar in ('simulasi', 'menunggu', 'menunggu_konfirmasi', 'lunas', 'gagal', 'tidak_perlu'));

create index if not exists orders_status_bayar_idx on public.orders(status_bayar, created_at desc);

-- ---------------------------------------------------------------- 4. Bucket Storage payment-proofs
insert into storage.buckets (id, name, public)
values ('payment-proofs', 'payment-proofs', true)
on conflict (id) do nothing;

drop policy if exists "Shareasa users upload payment proofs" on storage.objects;
create policy "Shareasa users upload payment proofs" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'payment-proofs'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Shareasa users view payment proofs" on storage.objects;
create policy "Shareasa users view payment proofs" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-proofs'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (select private.is_admin())
    )
  );

drop policy if exists "Shareasa users update payment proofs" on storage.objects;
create policy "Shareasa users update payment proofs" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'payment-proofs'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Shareasa users delete payment proofs" on storage.objects;
create policy "Shareasa users delete payment proofs" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'payment-proofs'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- ---------------------------------------------------------------- 5. RPC Donasi v2 & Fidyah v2 dengan bukti pembayaran
drop function if exists public.create_food_donation_v2(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text);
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
  p_gateway_ref text default null,
  p_bukti_bayar_url text default null,
  p_catatan_bayar text default null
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
  v_has_proof boolean := nullif(trim(coalesce(p_bukti_bayar_url, '')), '') is not null;
  v_admin record;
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
  v_status_bayar := case
    when v_has_proof then 'menunggu_konfirmasi'
    when upper(p_metode) like '%COD%' then 'menunggu'
    else 'simulasi'
  end;
  v_ref := coalesce(nullif(trim(p_gateway_ref), ''), 'SBX-' || upper(substr(md5(p_kode || clock_timestamp()::text), 1, 8)));

  insert into public.orders (
    kode, donor_id, product_id, umkm_id, jenis, mode, nama_makanan, nama_donatur,
    jumlah, harga_satuan, total_harga, metode_bayar, status_bayar, status, jadwal, catatan,
    alamat_penerima, kurir, ongkir, nomor_resi, kode_voucher, diskon, mata_uang, gateway_ref,
    bukti_bayar_url, catatan_bayar, waktu_unggah_bayar,
    lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_prod.id, v_umkm.id, 'makanan', 'sponsor_umkm', v_prod.nama_produk, v_nama,
    p_porsi, v_prod.harga, v_total, p_metode, v_status_bayar, 'pending', p_jadwal, p_catatan,
    p_alamat_penerima, v_kurir, v_ongkir, v_resi, nullif(trim(p_kode_voucher), ''), v_diskon,
    coalesce(nullif(trim(p_mata_uang), ''), 'IDR'), v_ref,
    nullif(trim(p_bukti_bayar_url), ''), nullif(trim(p_catatan_bayar), ''),
    case when v_has_proof then now() else null end,
    v_umkm.nama_umkm || ' (Menunggu Konfirmasi)', 'Estimasi 40 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Donasi Diterima',
        'desc', case when v_has_proof
          then 'Bukti pembayaran ' || p_metode || ' diunggah · Menunggu konfirmasi Admin'
          else 'Pembayaran ' || p_metode || ' (' || v_ref || ') · Resi ' || v_resi
        end,
        'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', true),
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
    jsonb_build_object('kurir', v_kurir, 'metode', p_metode, 'porsi', p_porsi, 'has_proof', v_has_proof));

  perform public.notify(v_uid, 'Donasi', 'Donasi Berhasil Dibuat!',
    p_porsi || ' porsi ' || v_prod.nama_produk || ' (' || v_kurir || ' · Resi ' || v_resi || ').',
    case when v_has_proof
      then 'Donasi ' || v_order.kode || ' & bukti pembayaran telah dikirim ke Panel Admin untuk verifikasi.'
      else 'Donasi ' || v_order.kode || ' tercatat dengan resi ' || v_resi || ' dan diteruskan ke mitra UMKM.'
    end,
    '/donor/donation/' || v_order.kode || '/status');

  perform public.notify(v_umkm.owner_id, 'Distribusi', 'Sponsor Donasi ' || p_porsi || ' Porsi Diterima',
    'Donatur ' || coalesce(v_nama, '-') || ' mensponsori ' || p_porsi || ' porsi ' || v_prod.nama_produk || '.',
    'Pesanan donasi ' || v_order.kode || ' (Kurir: ' || v_kurir || ', Resi: ' || v_resi || ') tercatat.',
    '/umkm/distributions/' || v_order.kode || '/status');

  if v_has_proof then
    for v_admin in select id from public.profiles where role = 'admin' loop
      perform public.notify(v_admin.id, 'Pembayaran', 'Bukti Pembayaran Baru (' || v_order.kode || ')',
        coalesce(v_nama, 'Donatur') || ' mengunggah bukti bayar ' || p_metode || '.',
        'Mohon verifikasi bukti pembayaran transaksi ' || v_order.kode || ' di Panel Admin.',
        '/admin/orders');
    end loop;
  end if;

  return v_order;
end;
$$;
revoke execute on function public.create_food_donation_v2(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text) from public, anon;
grant execute on function public.create_food_donation_v2(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text) to authenticated;

drop function if exists public.create_fidyah_v2(text, uuid, integer, integer, integer, text, text, text, text);
create or replace function public.create_fidyah_v2(
  p_kode text,
  p_umkm_id uuid,
  p_hari integer,
  p_orang integer,
  p_tarif integer,
  p_nama text,
  p_hp text,
  p_niat text,
  p_metode text,
  p_bukti_bayar_url text default null,
  p_catatan_bayar text default null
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
  v_has_proof boolean := nullif(trim(coalesce(p_bukti_bayar_url, '')), '') is not null;
  v_status_bayar text := case when v_has_proof then 'menunggu_konfirmasi' else 'simulasi' end;
  v_admin record;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if p_kode !~ '^FID-[0-9]{4}-[0-9A-Z]{3,8}$' then raise exception 'Kode fidyah tidak valid.'; end if;
  if p_hari not between 1 and 365 then raise exception 'Jumlah hari 1–365.'; end if;
  if p_orang not between 1 and 20 then raise exception 'Jumlah orang 1–20.'; end if;
  if p_tarif not in (45000, 60000, 75000) then raise exception 'Tarif fidyah tidak dikenal.'; end if;
  if char_length(coalesce(p_niat, '')) < 10 then raise exception 'Niat minimal 10 karakter.'; end if;

  select * into v_umkm from public.umkm where id = p_umkm_id;
  if not found then raise exception 'Mitra UMKM tidak ditemukan.'; end if;

  v_total := p_hari * p_orang * p_tarif;
  v_porsi := greatest(1, round(v_total / 20000.0));

  insert into public.orders (
    kode, donor_id, umkm_id, jenis, mode, nama_makanan, nama_donatur, jumlah, total_harga,
    fidyah_hari, fidyah_orang, tarif_per_hari, niat, metode_bayar, status_bayar, status, jadwal, catatan,
    bukti_bayar_url, catatan_bayar, waktu_unggah_bayar,
    progres_lokasi, lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_umkm.id, 'fidyah', 'sponsor_umkm', 'Penyaluran Fidyah (' || p_hari || ' Hari)', p_nama, v_porsi,
    v_total, p_hari, p_orang, p_tarif, p_niat, p_metode, v_status_bayar, 'diterima', 'Penyaluran dalam 24 jam',
    'Konversi Fidyah ±' || v_porsi || ' porsi makanan bergizi.',
    nullif(trim(p_bukti_bayar_url), ''), nullif(trim(p_catatan_bayar), ''),
    case when v_has_proof then now() else null end,
    1, v_umkm.nama_umkm || ' (Dialokasikan ke Dapur)', 'Estimasi 35 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Pembayaran Fidyah Diterima',
        'desc', case when v_has_proof
          then p_metode || ' · Bukti pembayaran menunggu konfirmasi Admin'
          else p_metode || ' (simulasi) tercatat'
        end,
        'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', false),
      jsonb_build_object('key', 'accepted', 'label', 'Dialokasikan ke Mitra UMKM', 'desc', v_umkm.nama_umkm || ' menerima amanah penyaluran', 'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', true),
      jsonb_build_object('key', 'preparing', 'label', 'Paket Makanan Disiapkan', 'desc', v_porsi || ' porsi dimasak segar', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'completed', 'label', 'Fidyah Tersalurkan', 'desc', 'Diserahkan kepada penerima manfaat', 'time', '-', 'done', false, 'current', false)
    )
  ) returning * into v_order;

  perform public.notify(v_umkm.owner_id, 'Fidyah', 'Amanah Fidyah Baru',
    'Fidyah ' || p_hari || ' hari (±' || v_porsi || ' porsi) dialokasikan ke toko Anda.',
    'Transaksi ' || v_order.kode || ' perlu disiapkan dan disalurkan.',
    '/umkm/distributions/' || v_order.kode || '/status');

  if v_has_proof then
    for v_admin in select id from public.profiles where role = 'admin' loop
      perform public.notify(v_admin.id, 'Pembayaran', 'Bukti Fidyah Baru (' || v_order.kode || ')',
        coalesce(p_nama, 'Donatur') || ' mengunggah bukti bayar Fidyah ' || p_metode || '.',
        'Mohon verifikasi bukti pembayaran Fidyah ' || v_order.kode || ' di Panel Admin.',
        '/admin/orders');
    end loop;
  end if;

  return v_order;
end;
$$;
revoke execute on function public.create_fidyah_v2(text, uuid, integer, integer, integer, text, text, text, text, text, text) from public, anon;
grant execute on function public.create_fidyah_v2(text, uuid, integer, integer, integer, text, text, text, text, text, text) to authenticated;

-- Donatur mengirim / mengirim ulang bukti pembayaran untuk pesanan yang sudah dibuat
create or replace function public.submit_payment_proof(
  p_order uuid,
  p_bukti_bayar_url text,
  p_catatan_bayar text default null
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_admin record;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if nullif(trim(coalesce(p_bukti_bayar_url, '')), '') is null then
    raise exception 'Foto bukti pembayaran wajib diisi.';
  end if;

  select * into v_order from public.orders where id = p_order and donor_id = v_uid for update;
  if not found then raise exception 'Transaksi tidak ditemukan atau bukan milik Anda.'; end if;

  update public.orders
    set bukti_bayar_url = trim(p_bukti_bayar_url),
        catatan_bayar = coalesce(nullif(trim(p_catatan_bayar), ''), catatan_bayar),
        waktu_unggah_bayar = now(),
        status_bayar = 'menunggu_konfirmasi',
        alasan_tolak_bayar = null,
        updated_at = now()
    where id = p_order
    returning * into v_order;

  for v_admin in select id from public.profiles where role = 'admin' loop
    perform public.notify(v_admin.id, 'Pembayaran', 'Bukti Pembayaran Dikirim (' || v_order.kode || ')',
      coalesce(v_order.nama_donatur, 'Donatur') || ' mengirim bukti pembayaran ' || coalesce(v_order.metode_bayar, ''),
      'Mohon konfirmasi pembayaran untuk transaksi ' || v_order.kode || ' di Panel Admin.',
      '/admin/orders');
  end loop;

  return v_order;
end;
$$;
revoke execute on function public.submit_payment_proof(uuid, text, text) from public, anon;
grant execute on function public.submit_payment_proof(uuid, text, text) to authenticated;

-- Admin mengonfirmasi atau menolak bukti pembayaran
create or replace function public.admin_confirm_payment(
  p_order uuid,
  p_approved boolean,
  p_alasan text default null
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
  v_umkm_owner uuid;
  v_new_status text;
  v_steps jsonb;
  v_reason text;
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;

  select * into v_order from public.orders where id = p_order for update;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;

  if p_approved then
    v_new_status := case when v_order.status = 'pending' then 'diterima' else v_order.status end;
    select jsonb_agg(
      case
        when step->>'key' = 'pending' then step || jsonb_build_object('done', true, 'current', false)
        when step->>'key' = 'accepted' then step || jsonb_build_object('done', true, 'current', v_new_status = 'diterima', 'time', to_char(now(), 'HH24:MI'), 'desc', 'Pembayaran diverifikasi Admin & diteruskan ke UMKM')
        else step
      end
      order by ord
    ) into v_steps
    from jsonb_array_elements(v_order.linimasa) with ordinality as t(step, ord);

    update public.orders
      set status_bayar = 'lunas',
          status = v_new_status,
          dikonfirmasi_oleh = auth.uid(),
          waktu_konfirmasi_bayar = now(),
          alasan_tolak_bayar = null,
          linimasa = coalesce(v_steps, v_order.linimasa),
          progres_lokasi = case when v_order.progres_lokasi < 1 then 1 else v_order.progres_lokasi end,
          updated_at = now()
      where id = p_order
      returning * into v_order;

    perform public.notify(
      v_order.donor_id,
      case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
      'Pembayaran Dikonfirmasi Admin!',
      'Bukti pembayaran ' || v_order.kode || ' telah diverifikasi (Lunas).',
      'Alhamdulillah, pembayaran untuk ' || v_order.nama_makanan || ' telah dikonfirmasi Admin dan diteruskan ke mitra UMKM.',
      '/donor/donation/' || v_order.kode || '/status'
    );

    select owner_id into v_umkm_owner from public.umkm where id = v_order.umkm_id;
    perform public.notify(
      v_umkm_owner,
      'Distribusi',
      'Pembayaran Donasi Terverifikasi (' || v_order.kode || ')',
      v_order.nama_makanan || ' (' || v_order.jumlah || ' porsi) siap diproses.',
      'Admin telah mengonfirmasi pembayaran transaksi ' || v_order.kode || '. Silakan lanjutkan penyiapan paket.',
      '/umkm/distributions/' || v_order.kode || '/status'
    );
  else
    v_reason := coalesce(nullif(trim(p_alasan), ''), 'Bukti pembayaran tidak valid atau buram. Silakan unggah ulang.');
    update public.orders
      set status_bayar = 'gagal',
          dikonfirmasi_oleh = auth.uid(),
          waktu_konfirmasi_bayar = now(),
          alasan_tolak_bayar = v_reason,
          updated_at = now()
      where id = p_order
      returning * into v_order;

    perform public.notify(
      v_order.donor_id,
      'Pembayaran',
      'Bukti Pembayaran Perlu Diperbaiki (' || v_order.kode || ')',
      v_reason,
      'Admin menolak bukti pembayaran transaksi ' || v_order.kode || '. Alasan: ' || v_reason || '. Silakan unggah ulang bukti pembayaran.',
      '/donor/donation/' || v_order.kode || '/status'
    );
  end if;

  return v_order;
end;
$$;
revoke execute on function public.admin_confirm_payment(uuid, boolean, text) from public, anon;
grant execute on function public.admin_confirm_payment(uuid, boolean, text) to authenticated;

-- Perbarui summary dashboard admin agar menyertakan pending_payments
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
  v_pending_payments integer;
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
         coalesce(sum(jumlah) filter (where status <> 'dibatalkan'), 0),
         count(*) filter (where status_bayar = 'menunggu_konfirmasi')
    into v_orders_count, v_gmv, v_portions, v_pending_payments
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
    'pending_payments', v_pending_payments,
    'orders_by_status', v_by_status,
    'orders_by_payment', v_by_payment
  );
end;
$$;
revoke execute on function public.get_admin_dashboard_summary() from public, anon;
grant execute on function public.get_admin_dashboard_summary() to authenticated;
