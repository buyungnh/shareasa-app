-- Dual Independent Payment ACC (Admin & UMKM tanpa saling menunggu),
-- Auto-Credit Saldo Dompet UMKM saat Lunas, Pencairan Dana di Akun UMKM,
-- dan Dasbor Analitik UMKM + Pembersihan baris UMKM duplikat milik Admin.

-- ---------------------------------------------------------------- 1. Bersihkan duplikat toko milik akun Admin
delete from public.umkm u
where u.owner_id in (select id from public.profiles where role = 'admin')
  and not exists (select 1 from public.products p where p.umkm_id = u.id)
  and not exists (select 1 from public.orders o where o.umkm_id = u.id);

-- ---------------------------------------------------------------- 2. Kolom Dual ACC & auto-credit dompet pada orders
alter table public.orders
  add column if not exists acc_admin text not null default 'menunggu',
  add column if not exists acc_admin_at timestamptz,
  add column if not exists acc_admin_oleh uuid references public.profiles(id) on delete set null,
  add column if not exists alasan_tolak_admin text,
  add column if not exists acc_umkm text not null default 'menunggu',
  add column if not exists acc_umkm_at timestamptz,
  add column if not exists acc_umkm_oleh uuid references public.profiles(id) on delete set null,
  add column if not exists alasan_tolak_umkm text,
  add column if not exists masuk_saldo_at timestamptz;

alter table public.orders drop constraint if exists orders_acc_admin_check;
alter table public.orders add constraint orders_acc_admin_check
  check (acc_admin in ('menunggu', 'disetujui', 'ditolak'));

alter table public.orders drop constraint if exists orders_acc_umkm_check;
alter table public.orders add constraint orders_acc_umkm_check
  check (acc_umkm in ('menunggu', 'disetujui', 'ditolak'));

-- Backfill pesanan lama agar konsisten dengan status_bayar yang sudah ada.
update public.orders
set
  acc_admin = case
    when status_bayar = 'lunas' then 'disetujui'
    when status_bayar = 'gagal' then 'ditolak'
    else acc_admin
  end,
  acc_admin_at = case
    when status_bayar in ('lunas', 'gagal') then coalesce(acc_admin_at, waktu_konfirmasi_bayar, updated_at)
    else acc_admin_at
  end,
  alasan_tolak_admin = case
    when status_bayar = 'gagal' then coalesce(alasan_tolak_admin, alasan_tolak_bayar)
    else alasan_tolak_admin
  end,
  acc_umkm = case
    when status_bayar = 'lunas' then 'disetujui'
    else acc_umkm
  end,
  acc_umkm_at = case
    when status_bayar = 'lunas' then coalesce(acc_umkm_at, waktu_konfirmasi_bayar, updated_at)
    else acc_umkm_at
  end
where status_bayar in ('lunas', 'gagal');

create index if not exists orders_umkm_acc_idx
  on public.orders(umkm_id, acc_umkm)
  where status_bayar = 'menunggu_konfirmasi';

-- ---------------------------------------------------------------- 3. Snapshot rekening tujuan pada pencairan_batch
alter table public.pencairan_batch
  add column if not exists nama_bank text not null default '',
  add column if not exists nomor_rekening text not null default '',
  add column if not exists atas_nama text not null default '';

-- ---------------------------------------------------------------- 4. Kebijakan Storage payment-proofs untuk UMKM pemilik pesanan
drop policy if exists "Shareasa users view payment proofs" on storage.objects;
create policy "Shareasa users view payment proofs" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-proofs'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (select private.is_admin())
      or exists (
        select 1
        from public.orders o
        join public.umkm u on u.id = o.umkm_id
        where u.owner_id = (select auth.uid())
          and o.donor_id::text = (storage.foldername(name))[1]
      )
    )
  );

-- ---------------------------------------------------------------- 5. Helper idempoten kredit saldo dompet UMKM
create or replace function private.kredit_dompet_order(p_order_id uuid)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
  v_s public.pengaturan_pencairan;
  v_vendor numeric := 0;
  v_platform numeric := 0;
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found then return 0; end if;
  if v_order.umkm_id is null
     or v_order.status_bayar <> 'lunas'
     or v_order.status = 'dibatalkan'
     or v_order.masuk_saldo_at is not null
     or v_order.pencairan_id is not null then
    return 0;
  end if;

  select * into v_s from public.pengaturan_pencairan where id = 1;
  if not found then
    insert into public.pengaturan_pencairan (id) values (1) returning * into v_s;
  end if;

  select b.vendor, b.platform
    into v_vendor, v_platform
    from private.bagi_hasil(v_order, v_s) b;

  v_vendor := greatest(coalesce(v_vendor, 0), 0);
  v_platform := coalesce(v_platform, 0);

  update public.orders
    set masuk_saldo_at = now(),
        bagian_vendor = v_vendor,
        bagian_platform = v_platform
    where id = p_order_id;

  if v_vendor > 0 then
    insert into public.dompet_umkm (umkm_id, saldo, updated_at)
    values (v_order.umkm_id, v_vendor, now())
    on conflict (umkm_id) do update
      set saldo = public.dompet_umkm.saldo + excluded.saldo,
          updated_at = now();
  end if;

  return v_vendor;
end;
$$;

-- Backfill pesanan yang sudah Lunas dan belum dicairkan ke saldo dompet UMKM.
do $$
declare
  r record;
begin
  for r in
    select id
    from public.orders
    where status_bayar = 'lunas'
      and status <> 'dibatalkan'
      and umkm_id is not null
      and masuk_saldo_at is null
      and pencairan_id is null
  loop
    perform private.kredit_dompet_order(r.id);
  end loop;
end $$;

-- ---------------------------------------------------------------- 6. Update RPC buat donasi, fidyah & kirim bukti bayar
create or replace function public.create_food_donation_v4(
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
  p_catatan_bayar text default null,
  p_biaya_layanan numeric default 0,
  p_jarak_km numeric default null,
  p_pajak_resto numeric default 0,
  p_pajak_ppn numeric default 0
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
  v_layanan numeric := greatest(0, coalesce(p_biaya_layanan, 0));
  v_set public.pengaturan_pencairan;
  v_pajak_resto numeric := 0;
  v_pajak_ppn numeric := 0;
  v_jarak numeric := case when p_jarak_km is null then null else greatest(0, p_jarak_km) end;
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
  select * into v_set from public.pengaturan_pencairan where id = 1;
  if found then
    v_pajak_resto := round(v_subtotal * coalesce(v_set.pajak_resto_persen, 0) / 100);
    v_pajak_ppn := round(v_layanan * coalesce(v_set.ppn_admin_persen, 0) / 100);
  end if;
  if abs(v_pajak_resto - coalesce(p_pajak_resto, 0)) > 1 or abs(v_pajak_ppn - coalesce(p_pajak_ppn, 0)) > 1 then
    raise exception 'Tarif pajak baru saja berubah. Muat ulang halaman lalu checkout kembali.';
  end if;
  v_total := greatest(0, v_subtotal + v_pajak_resto - v_diskon + v_ongkir + v_layanan + v_pajak_ppn);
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
    bukti_bayar_url, catatan_bayar, waktu_unggah_bayar, biaya_layanan, jarak_km, pajak_resto, pajak_ppn,
    acc_admin, acc_umkm,
    lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_prod.id, v_umkm.id, 'makanan', 'sponsor_umkm', v_prod.nama_produk, v_nama,
    p_porsi, v_prod.harga, v_total, p_metode, v_status_bayar, 'pending', p_jadwal, p_catatan,
    p_alamat_penerima, v_kurir, v_ongkir, v_resi, nullif(trim(p_kode_voucher), ''), v_diskon,
    coalesce(nullif(trim(p_mata_uang), ''), 'IDR'), v_ref,
    nullif(trim(p_bukti_bayar_url), ''), nullif(trim(p_catatan_bayar), ''),
    case when v_has_proof then now() else null end, v_layanan, v_jarak, v_pajak_resto, v_pajak_ppn,
    'menunggu', 'menunggu',
    v_umkm.nama_umkm || ' (Menunggu Konfirmasi)', 'Estimasi 40 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Donasi Diterima',
        'desc', case when v_has_proof
          then 'Bukti pembayaran ' || p_metode || ' diunggah · Menunggu konfirmasi Admin & UMKM'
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
      then 'Donasi ' || v_order.kode || ' & bukti pembayaran telah dikirim untuk diverifikasi Admin & Pemilik UMKM.'
      else 'Donasi ' || v_order.kode || ' tercatat dengan resi ' || v_resi || ' dan diteruskan ke mitra UMKM.'
    end,
    '/donor/donation/' || v_order.kode || '/status');

  perform public.notify(v_umkm.owner_id,
    case when v_has_proof then 'Pembayaran' else 'Distribusi' end,
    case when v_has_proof
      then 'Pesanan & Bukti Bayar Masuk (' || v_order.kode || ')'
      else 'Sponsor Donasi ' || p_porsi || ' Porsi Diterima'
    end,
    'Donatur ' || coalesce(v_nama, '-') || ' mensponsori ' || p_porsi || ' porsi ' || v_prod.nama_produk || '.',
    case when v_has_proof
      then 'Bukti pembayaran ' || v_order.kode || ' sudah diunggah. Anda dapat langsung ACC pembayaran tanpa menunggu Admin.'
      else 'Pesanan donasi ' || v_order.kode || ' (Kurir: ' || v_kurir || ', Resi: ' || v_resi || ') tercatat.'
    end,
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
revoke execute on function public.create_food_donation_v4(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text, numeric, numeric, numeric, numeric) from public, anon;
grant execute on function public.create_food_donation_v4(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text, numeric, numeric, numeric, numeric) to authenticated;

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
    acc_admin, acc_umkm,
    progres_lokasi, lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_umkm.id, 'fidyah', 'sponsor_umkm', 'Penyaluran Fidyah (' || p_hari || ' Hari)', p_nama, v_porsi,
    v_total, p_hari, p_orang, p_tarif, p_niat, p_metode, v_status_bayar, 'diterima', 'Penyaluran dalam 24 jam',
    'Konversi Fidyah ±' || v_porsi || ' porsi makanan bergizi.',
    nullif(trim(p_bukti_bayar_url), ''), nullif(trim(p_catatan_bayar), ''),
    case when v_has_proof then now() else null end,
    'menunggu', 'menunggu',
    1, v_umkm.nama_umkm || ' (Dialokasikan ke Dapur)', 'Estimasi 35 menit',
    jsonb_build_array(
      jsonb_build_object('key', 'pending', 'label', 'Pembayaran Fidyah Diterima',
        'desc', case when v_has_proof
          then p_metode || ' · Bukti pembayaran menunggu konfirmasi Admin & UMKM'
          else p_metode || ' (simulasi) tercatat'
        end,
        'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', false),
      jsonb_build_object('key', 'accepted', 'label', 'Dialokasikan ke Mitra UMKM', 'desc', v_umkm.nama_umkm || ' menerima amanah penyaluran', 'time', to_char(now(), 'HH24:MI'), 'done', true, 'current', true),
      jsonb_build_object('key', 'preparing', 'label', 'Paket Makanan Disiapkan', 'desc', v_porsi || ' porsi dimasak segar', 'time', '-', 'done', false, 'current', false),
      jsonb_build_object('key', 'completed', 'label', 'Fidyah Tersalurkan', 'desc', 'Diserahkan kepada penerima manfaat', 'time', '-', 'done', false, 'current', false)
    )
  ) returning * into v_order;

  perform public.notify(v_umkm.owner_id,
    case when v_has_proof then 'Pembayaran' else 'Fidyah' end,
    case when v_has_proof then 'Amanah Fidyah & Bukti Bayar (' || v_order.kode || ')' else 'Amanah Fidyah Baru' end,
    'Fidyah ' || p_hari || ' hari (±' || v_porsi || ' porsi) dialokasikan ke toko Anda.',
    case when v_has_proof
      then 'Bukti bayar Fidyah ' || v_order.kode || ' sudah diunggah. Anda dapat langsung ACC pembayaran tanpa menunggu Admin.'
      else 'Transaksi ' || v_order.kode || ' perlu disiapkan dan disalurkan.'
    end,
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
  v_owner uuid;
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
        acc_admin = 'menunggu',
        acc_admin_at = null,
        acc_admin_oleh = null,
        alasan_tolak_admin = null,
        acc_umkm = 'menunggu',
        acc_umkm_at = null,
        acc_umkm_oleh = null,
        alasan_tolak_umkm = null,
        updated_at = now()
    where id = p_order
    returning * into v_order;

  for v_admin in select id from public.profiles where role = 'admin' loop
    perform public.notify(v_admin.id, 'Pembayaran', 'Bukti Pembayaran Dikirim (' || v_order.kode || ')',
      coalesce(v_order.nama_donatur, 'Donatur') || ' mengirim bukti pembayaran ' || coalesce(v_order.metode_bayar, ''),
      'Mohon konfirmasi pembayaran untuk transaksi ' || v_order.kode || ' di Panel Admin.',
      '/admin/orders');
  end loop;

  select owner_id into v_owner from public.umkm where id = v_order.umkm_id;
  perform public.notify(v_owner, 'Pembayaran', 'Bukti Bayar Masuk (' || v_order.kode || ')',
    coalesce(v_order.nama_donatur, 'Donatur') || ' mengirim bukti pembayaran ' || coalesce(v_order.metode_bayar, '') || '.',
    'Cek mutasi QRIS lalu ACC atau tolak pembayaran pesanan ' || v_order.kode || ' tanpa menunggu Admin.',
    '/umkm/distributions/' || v_order.kode || '/status');

  return v_order;
end;
$$;
revoke execute on function public.submit_payment_proof(uuid, text, text) from public, anon;
grant execute on function public.submit_payment_proof(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------- 7. Dual Independent ACC (Admin & UMKM)
create or replace function private.proses_keputusan_pembayaran(
  p_order uuid,
  p_party text,
  p_approved boolean,
  p_alasan text default null
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_umkm public.umkm;
  v_new_status text;
  v_steps jsonb;
  v_reason text;
  v_other_status text;
  v_other_reason text;
  v_credit numeric := 0;
  v_admin record;
begin
  select * into v_order from public.orders where id = p_order for update;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;

  if v_order.status_bayar = 'lunas' and v_order.acc_admin = 'disetujui' and v_order.acc_umkm = 'disetujui' then
    perform private.kredit_dompet_order(p_order);
    select * into v_order from public.orders where id = p_order;
    return v_order;
  end if;

  select * into v_umkm from public.umkm where id = v_order.umkm_id;

  if p_approved then
    if p_party = 'admin' then
      update public.orders
        set acc_admin = 'disetujui',
            acc_admin_at = now(),
            acc_admin_oleh = v_uid,
            alasan_tolak_admin = null,
            updated_at = now()
        where id = p_order
        returning * into v_order;
    else
      update public.orders
        set acc_umkm = 'disetujui',
            acc_umkm_at = now(),
            acc_umkm_oleh = v_uid,
            alasan_tolak_umkm = null,
            updated_at = now()
        where id = p_order
        returning * into v_order;
    end if;

    if v_order.acc_admin = 'disetujui' and v_order.acc_umkm = 'disetujui' then
      v_new_status := case when v_order.status = 'pending' then 'diterima' else v_order.status end;
      select jsonb_agg(
        case
          when step->>'key' = 'pending' then step || jsonb_build_object('done', true, 'current', false)
          when step->>'key' = 'accepted' then step || jsonb_build_object('done', true, 'current', v_new_status = 'diterima', 'time', to_char(now(), 'HH24:MI'), 'desc', 'Pembayaran diverifikasi Admin & UMKM')
          else step
        end
        order by ord
      ) into v_steps
      from jsonb_array_elements(v_order.linimasa) with ordinality as t(step, ord);

      update public.orders
        set status_bayar = 'lunas',
            status = v_new_status,
            dikonfirmasi_oleh = v_uid,
            waktu_konfirmasi_bayar = now(),
            alasan_tolak_bayar = null,
            linimasa = coalesce(v_steps, v_order.linimasa),
            progres_lokasi = case when v_order.progres_lokasi < 1 then 1 else v_order.progres_lokasi end,
            updated_at = now()
        where id = p_order
        returning * into v_order;

      v_credit := private.kredit_dompet_order(p_order);
      select * into v_order from public.orders where id = p_order;

      perform public.notify(
        v_order.donor_id,
        case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
        'Pembayaran Lunas! Disetujui Admin & UMKM',
        'Bukti pembayaran ' || v_order.kode || ' telah diverifikasi Admin dan warung mitra (Lunas).',
        'Alhamdulillah, pembayaran untuk ' || v_order.nama_makanan || ' telah disetujui Admin & ' || coalesce(v_umkm.nama_umkm, 'UMKM') || '.',
        '/donor/donation/' || v_order.kode || '/status'
      );

      if v_umkm.owner_id is not null then
        perform public.notify(
          v_umkm.owner_id,
          'Pembayaran',
          'Pembayaran Lunas & Saldo Masuk Dompet (' || v_order.kode || ')',
          'Rp ' || to_char(v_credit, 'FM999G999G999G990') || ' masuk ke Saldo Rekening Shareasa Anda.',
          'Transaksi ' || v_order.kode || ' sudah disetujui Admin & UMKM. Saldo bagian Anda otomatis masuk dompet dan siap dicairkan.',
          '/umkm/wallet'
        );
      end if;

      for v_admin in select id from public.profiles where role = 'admin' loop
        perform public.notify(v_admin.id, 'Pembayaran',
          'Pembayaran Lunas (' || v_order.kode || ')',
          'Admin & ' || coalesce(v_umkm.nama_umkm, 'UMKM') || ' telah menyetujui pembayaran.',
          'Transaksi ' || v_order.kode || ' resmi Lunas dan bagian warung dikreditkan ke dompet UMKM.',
          '/admin/orders');
      end loop;
    else
      v_other_status := case when p_party = 'admin' then v_order.acc_umkm else v_order.acc_admin end;
      v_other_reason := case when p_party = 'admin' then v_order.alasan_tolak_umkm else v_order.alasan_tolak_admin end;

      if v_other_status = 'ditolak' then
        update public.orders
          set status_bayar = 'gagal',
              dikonfirmasi_oleh = v_uid,
              waktu_konfirmasi_bayar = now(),
              alasan_tolak_bayar = coalesce(v_other_reason, v_order.alasan_tolak_bayar),
              updated_at = now()
          where id = p_order
          returning * into v_order;
      else
        update public.orders
          set status_bayar = 'menunggu_konfirmasi',
              dikonfirmasi_oleh = v_uid,
              waktu_konfirmasi_bayar = now(),
              alasan_tolak_bayar = null,
              updated_at = now()
          where id = p_order
          returning * into v_order;

        if p_party = 'admin' then
          perform public.notify(
            v_order.donor_id,
            'Pembayaran',
            'Admin Sudah ACC (' || v_order.kode || ')',
            'Menunggu ACC dari ' || coalesce(v_umkm.nama_umkm, 'pemilik UMKM') || '.',
            'Admin telah menyetujui bukti pembayaran ' || v_order.kode || '. Status menjadi Lunas setelah pemilik UMKM ikut menyetujui.',
            '/donor/donation/' || v_order.kode || '/status'
          );
          if v_umkm.owner_id is not null then
            perform public.notify(
              v_umkm.owner_id,
              'Pembayaran',
              'Admin Sudah ACC · Giliran UMKM ACC (' || v_order.kode || ')',
              'Silakan ACC pembayaran ' || v_order.kode || ' agar berstatus Lunas & masuk saldo.',
              'Admin telah mengonfirmasi bukti pembayaran ' || v_order.kode || '. Klik ACC agar dana segera masuk ke dompet Anda.',
              '/umkm/distributions/' || v_order.kode || '/status'
            );
          end if;
        else
          perform public.notify(
            v_order.donor_id,
            'Pembayaran',
            'UMKM Sudah ACC (' || v_order.kode || ')',
            coalesce(v_umkm.nama_umkm, 'Pemilik UMKM') || ' menyetujui · Menunggu ACC Admin Shareasa.',
            coalesce(v_umkm.nama_umkm, 'Pemilik UMKM') || ' sudah menyetujui pembayaran ' || v_order.kode || '. Menunggu ACC Admin Shareasa agar berstatus Lunas.',
            '/donor/donation/' || v_order.kode || '/status'
          );
          for v_admin in select id from public.profiles where role = 'admin' loop
            perform public.notify(v_admin.id, 'Pembayaran',
              'UMKM Sudah ACC · Giliran Admin ACC (' || v_order.kode || ')',
              coalesce(v_umkm.nama_umkm, 'UMKM') || ' menyetujui pembayaran ' || v_order.kode || '.',
              'Pemilik UMKM sudah menyetujui transaksi ' || v_order.kode || '. Silakan lakukan ACC di Panel Admin.',
              '/admin/orders');
          end loop;
        end if;
      end if;
    end if;
  else
    v_reason := coalesce(nullif(trim(p_alasan), ''),
      case when p_party = 'admin'
        then 'Bukti pembayaran tidak valid atau buram. Silakan unggah ulang.'
        else 'Dana belum masuk ke warung. Silakan cek & unggah ulang bukti.'
      end);

    if p_party = 'admin' then
      update public.orders
        set acc_admin = 'ditolak',
            acc_admin_at = now(),
            acc_admin_oleh = v_uid,
            alasan_tolak_admin = v_reason,
            status_bayar = 'gagal',
            dikonfirmasi_oleh = v_uid,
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

      if v_umkm.owner_id is not null then
        perform public.notify(v_umkm.owner_id, 'Pembayaran',
          'Admin Menolak Bukti Bayar (' || v_order.kode || ')',
          v_reason,
          'Admin menolak bukti pembayaran transaksi ' || v_order.kode || ': ' || v_reason,
          '/umkm/distributions/' || v_order.kode || '/status');
      end if;
    else
      update public.orders
        set acc_umkm = 'ditolak',
            acc_umkm_at = now(),
            acc_umkm_oleh = v_uid,
            alasan_tolak_umkm = v_reason,
            status_bayar = 'gagal',
            dikonfirmasi_oleh = v_uid,
            waktu_konfirmasi_bayar = now(),
            alasan_tolak_bayar = v_reason,
            updated_at = now()
        where id = p_order
        returning * into v_order;

      perform public.notify(
        v_order.donor_id,
        'Pembayaran',
        'Dana Belum Diterima Warung (' || v_order.kode || ')',
        v_reason,
        coalesce(v_umkm.nama_umkm, 'Warung') || ' menolak bukti pembayaran transaksi ' || v_order.kode || '. Alasan: ' || v_reason || '. Silakan unggah ulang bukti pembayaran.',
        '/donor/donation/' || v_order.kode || '/status'
      );

      for v_admin in select id from public.profiles where role = 'admin' loop
        perform public.notify(v_admin.id, 'Pembayaran',
          'Warung Menolak Pembayaran (' || v_order.kode || ')',
          coalesce(v_umkm.nama_umkm, 'UMKM') || ' menandai dana belum masuk.',
          'Keputusan penolakan transaksi ' || v_order.kode || ' oleh ' || coalesce(v_umkm.nama_umkm, 'UMKM') || ': ' || v_reason,
          '/admin/orders');
      end loop;
    end if;
  end if;

  return v_order;
end;
$$;

create or replace function public.admin_confirm_payment(
  p_order uuid,
  p_approved boolean,
  p_alasan text default null
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;
  return private.proses_keputusan_pembayaran(p_order, 'admin', p_approved, p_alasan);
end;
$$;
revoke execute on function public.admin_confirm_payment(uuid, boolean, text) from public, anon;
grant execute on function public.admin_confirm_payment(uuid, boolean, text) to authenticated;

create or replace function public.umkm_confirm_payment(
  p_order uuid,
  p_approved boolean,
  p_alasan text default null
) returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_umkm public.umkm;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  select * into v_order from public.orders where id = p_order;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;

  select * into v_umkm from public.umkm where id = v_order.umkm_id;
  if not found or v_umkm.owner_id is distinct from v_uid then
    raise exception 'Akses ditolak: hanya warung penerima pesanan ini yang dapat mengonfirmasi.';
  end if;

  return private.proses_keputusan_pembayaran(p_order, 'umkm', p_approved, p_alasan);
end;
$$;
revoke execute on function public.umkm_confirm_payment(uuid, boolean, text) from public, anon;
grant execute on function public.umkm_confirm_payment(uuid, boolean, text) to authenticated;

-- ---------------------------------------------------------------- 8. Pencairan Dana langsung oleh akun UMKM
create or replace function public.umkm_cairkan_dana(
  p_jumlah numeric default null,
  p_catatan text default null
) returns public.pencairan_batch
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_umkm public.umkm;
  v_wallet public.dompet_umkm;
  v_s public.pengaturan_pencairan;
  v_tanggal date := (now() at time zone 'Asia/Jakarta')::date;
  v_jumlah numeric;
  v_bank text;
  v_nomor text;
  v_holder text;
  v_kodes text[];
  v_ids uuid[];
  v_komisi numeric := 0;
  v_platform numeric := 0;
  v_ppn numeric := 0;
  v_resto numeric := 0;
  v_id text;
  v_batch public.pencairan_batch;
  v_admin record;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;

  select * into v_umkm from public.umkm where owner_id = v_uid limit 1;
  if not found then raise exception 'Akun ini belum memiliki toko UMKM.'; end if;

  perform pg_advisory_xact_lock(hashtext('shareasa_cairkan_' || v_umkm.id::text));

  select * into v_s from public.pengaturan_pencairan where id = 1;
  if not found then
    insert into public.pengaturan_pencairan (id) values (1) returning * into v_s;
  end if;

  select * into v_wallet from public.dompet_umkm where umkm_id = v_umkm.id for update;
  if not found or coalesce(v_wallet.saldo, 0) <= 0 then
    raise exception 'Saldo rekening Shareasa Anda masih Rp 0.';
  end if;

  v_jumlah := coalesce(p_jumlah, v_wallet.saldo);
  if v_jumlah <= 0 then
    raise exception 'Nominal pencairan harus lebih dari Rp 0.';
  end if;
  if v_jumlah > v_wallet.saldo then
    raise exception 'Nominal pencairan melebihi saldo yang tersedia.';
  end if;
  if v_jumlah < coalesce(v_s.minimum_cair, 0) then
    raise exception 'Minimal pencairan adalah Rp %.', to_char(v_s.minimum_cair, 'FM999G999G999G990');
  end if;

  if v_s.mode_uji and (
    nullif(trim(v_wallet.nama_bank), '') is null
    or nullif(trim(v_wallet.nomor_rekening), '') is null
    or nullif(trim(v_wallet.atas_nama), '') is null
  ) then
    v_bank := 'Bank Percobaan';
    v_nomor := '0000-1234-5678';
    v_holder := coalesce(nullif(trim(v_umkm.nama_umkm), ''), 'UMKM Percobaan');
  else
    v_bank := trim(coalesce(v_wallet.nama_bank, ''));
    v_nomor := trim(coalesce(v_wallet.nomor_rekening, ''));
    v_holder := trim(coalesce(v_wallet.atas_nama, ''));
    if v_bank = '' or v_nomor = '' or v_holder = '' then
      raise exception 'Lengkapi rekening tujuan pencairan terlebih dahulu.';
    end if;
  end if;

  select coalesce(array_agg(o.kode order by o.created_at), '{}'),
         coalesce(array_agg(o.id order by o.created_at), '{}'),
         coalesce(sum(b.komisi), 0),
         coalesce(sum(b.platform), 0),
         coalesce(sum(b.ppn), 0),
         coalesce(sum(b.pajak_resto), 0)
    into v_kodes, v_ids, v_komisi, v_platform, v_ppn, v_resto
    from public.orders o
    cross join lateral private.bagi_hasil(o, v_s) b
    where o.umkm_id = v_umkm.id
      and o.masuk_saldo_at is not null
      and o.pencairan_id is null
      and o.status <> 'dibatalkan';

  v_id := 'PAY-' || to_char(v_tanggal, 'YYYYMMDD') || '-'
    || upper(substr(md5(v_umkm.id::text || clock_timestamp()::text), 1, 6));

  insert into public.pencairan_batch (
    id, umkm_id, tanggal, jumlah, kode_pesanan,
    total_komisi, total_platform, total_pajak_ppn, total_pajak_resto,
    status, ditransfer_at, ditransfer_oleh,
    nama_bank, nomor_rekening, atas_nama, catatan
  ) values (
    v_id, v_umkm.id, v_tanggal, v_jumlah, coalesce(v_kodes, '{}'),
    v_komisi, v_platform, v_ppn, v_resto,
    'sudah_transfer', now(), v_uid,
    v_bank, v_nomor, v_holder,
    coalesce(nullif(trim(p_catatan), ''), 'Pencairan dikonfirmasi oleh pemilik UMKM')
  ) returning * into v_batch;

  if coalesce(array_length(v_ids, 1), 0) > 0 then
    update public.orders
      set pencairan_id = v_id,
          dicairkan_at = now()
      where id = any (v_ids);
  end if;

  update public.dompet_umkm
    set saldo = greatest(saldo - v_jumlah, 0),
        total_ditransfer = total_ditransfer + v_jumlah,
        updated_at = now()
    where umkm_id = v_umkm.id;

  perform public.notify(
    v_uid,
    'Pembayaran',
    'Pencairan Dana Berhasil: Rp ' || to_char(v_jumlah, 'FM999G999G999G990'),
    'Dana dicairkan ke ' || v_bank || ' (' || v_nomor || ').',
    'Konfirmasi pencairan ' || v_id || ' sebesar Rp ' || to_char(v_jumlah, 'FM999G999G999G990')
      || ' ke ' || v_bank || ' · ' || v_nomor || ' a.n. ' || v_holder || ' telah tercatat.',
    '/umkm/wallet'
  );

  for v_admin in select id from public.profiles where role = 'admin' loop
    perform public.notify(
      v_admin.id,
      'Pembayaran',
      'UMKM Mencairkan Dana (' || v_id || ')',
      v_umkm.nama_umkm || ' mencairkan Rp ' || to_char(v_jumlah, 'FM999G999G999G990') || '.',
      v_umkm.nama_umkm || ' mengonfirmasi pencairan ' || v_id || ' ke ' || v_bank || ' (' || v_nomor || ').',
      '/admin/orders'
    );
  end loop;

  return v_batch;
end;
$$;
revoke execute on function public.umkm_cairkan_dana(numeric, text) from public, anon;
grant execute on function public.umkm_cairkan_dana(numeric, text) to authenticated;

-- ---------------------------------------------------------------- 9. Dasbor Analitik UMKM (per toko)
create or replace function public.get_umkm_analytics_summary(p_umkm_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_umkm_id uuid := p_umkm_id;
  v_s public.pengaturan_pencairan;
  v_total_orders integer := 0;
  v_paid_orders integer := 0;
  v_completed_orders integer := 0;
  v_pending_acc integer := 0;
  v_total_gmv numeric := 0;
  v_net_revenue numeric := 0;
  v_wallet_balance numeric := 0;
  v_total_withdrawn numeric := 0;
  v_total_portions integer := 0;
  v_aov numeric := 0;
  v_product_views integer := 0;
  v_add_to_cart integer := 0;
  v_conversion numeric := 0;
  v_total_products integer := 0;
  v_low_stock integer := 0;
  v_avg_rating numeric := 0;
  v_review_count integer := 0;
  v_top_products jsonb := '[]'::jsonb;
  v_daily_trend jsonb := '[]'::jsonb;
  v_by_status jsonb := '{}'::jsonb;
  v_by_courier jsonb := '{}'::jsonb;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if v_umkm_id is null then
    select id into v_umkm_id from public.umkm where owner_id = v_uid limit 1;
  end if;
  if v_umkm_id is null then
    raise exception 'Toko UMKM tidak ditemukan.';
  end if;
  if not (public.is_umkm_owner(v_umkm_id) or private.is_admin()) then
    raise exception 'Akses ditolak: bukan pemilik toko UMKM ini.';
  end if;

  select * into v_s from public.pengaturan_pencairan where id = 1;
  if not found then
    insert into public.pengaturan_pencairan (id) values (1) returning * into v_s;
  end if;

  select
    count(*) filter (where o.status <> 'dibatalkan'),
    count(*) filter (where o.status <> 'dibatalkan' and o.status_bayar = 'lunas'),
    count(*) filter (where o.status = 'disalurkan'),
    count(*) filter (where o.status <> 'dibatalkan' and o.status_bayar <> 'lunas' and o.acc_umkm <> 'disetujui' and (o.bukti_bayar_url is not null or o.status_bayar in ('menunggu_konfirmasi', 'gagal'))),
    coalesce(sum(o.total_harga) filter (where o.status <> 'dibatalkan'), 0),
    coalesce(sum(coalesce(o.bagian_vendor, b.vendor)) filter (where o.status <> 'dibatalkan' and o.status_bayar = 'lunas'), 0),
    coalesce(sum(o.jumlah) filter (where o.status <> 'dibatalkan'), 0)
  into v_total_orders, v_paid_orders, v_completed_orders, v_pending_acc, v_total_gmv, v_net_revenue, v_total_portions
  from public.orders o
  cross join lateral private.bagi_hasil(o, v_s) b
  where o.umkm_id = v_umkm_id;

  v_aov := case when v_total_orders > 0 then round(v_total_gmv / v_total_orders, 0) else 0 end;

  select coalesce(saldo, 0), coalesce(total_ditransfer, 0)
    into v_wallet_balance, v_total_withdrawn
    from public.dompet_umkm
    where umkm_id = v_umkm_id;

  select count(*), count(*) filter (where stok <= 5)
    into v_total_products, v_low_stock
    from public.products
    where umkm_id = v_umkm_id;

  select coalesce(round(avg(rating)::numeric, 1), 0), count(*)
    into v_avg_rating, v_review_count
    from public.product_reviews
    where umkm_id = v_umkm_id;

  select
    count(*) filter (where ae.event_type = 'product_view'),
    count(*) filter (where ae.event_type = 'add_to_cart')
  into v_product_views, v_add_to_cart
  from public.analytics_events ae
  join public.products p on p.id = ae.product_id
  where p.umkm_id = v_umkm_id;

  v_conversion := case
    when v_product_views > 0 then round((v_total_orders::numeric / v_product_views::numeric) * 100, 2)
    else 0
  end;

  select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb) into v_top_products
  from (
    select
      o.nama_makanan as name,
      coalesce(sum(o.jumlah), 0)::integer as portions,
      coalesce(sum(o.total_harga), 0)::numeric as revenue,
      count(*)::integer as orders
    from public.orders o
    where o.umkm_id = v_umkm_id and o.status <> 'dibatalkan'
    group by o.nama_makanan
    order by portions desc, revenue desc
    limit 5
  ) t;

  select coalesce(jsonb_agg(row_to_json(d) order by d.day_date), '[]'::jsonb) into v_daily_trend
  from (
    with days as (
      select generate_series(
        ((now() at time zone 'Asia/Jakarta')::date - interval '6 days')::date,
        (now() at time zone 'Asia/Jakarta')::date,
        interval '1 day'
      )::date as day_date
    )
    select
      days.day_date,
      to_char(days.day_date, 'YYYY-MM-DD') as date,
      to_char(days.day_date, 'DD/MM') as label,
      coalesce(sum(o.total_harga) filter (where o.status <> 'dibatalkan'), 0)::numeric as revenue,
      coalesce(sum(o.jumlah) filter (where o.status <> 'dibatalkan'), 0)::integer as portions,
      count(o.id) filter (where o.status <> 'dibatalkan')::integer as orders
    from days
    left join public.orders o
      on o.umkm_id = v_umkm_id
     and (o.created_at at time zone 'Asia/Jakarta')::date = days.day_date
    group by days.day_date
  ) d;

  select coalesce(jsonb_object_agg(status, cnt), '{}'::jsonb) into v_by_status
    from (select status, count(*) as cnt from public.orders where umkm_id = v_umkm_id group by status) s;

  select coalesce(jsonb_object_agg(kurir_label, cnt), '{}'::jsonb) into v_by_courier
    from (select coalesce(nullif(trim(kurir), ''), 'Lainnya') as kurir_label, count(*) as cnt from public.orders where umkm_id = v_umkm_id group by 1) c;

  return jsonb_build_object(
    'total_orders', v_total_orders,
    'paid_orders', v_paid_orders,
    'completed_orders', v_completed_orders,
    'pending_acc_umkm', v_pending_acc,
    'total_gmv', v_total_gmv,
    'net_revenue', v_net_revenue,
    'wallet_balance', coalesce(v_wallet_balance, 0),
    'total_withdrawn', coalesce(v_total_withdrawn, 0),
    'total_portions', v_total_portions,
    'aov', v_aov,
    'product_views', v_product_views,
    'add_to_cart', v_add_to_cart,
    'conversion_rate', v_conversion,
    'total_products', v_total_products,
    'low_stock_products', v_low_stock,
    'average_rating', v_avg_rating,
    'review_count', v_review_count,
    'top_products', v_top_products,
    'daily_trend', v_daily_trend,
    'orders_by_status', v_by_status,
    'orders_by_courier', v_by_courier
  );
end;
$$;
revoke execute on function public.get_umkm_analytics_summary(uuid) from public, anon;
grant execute on function public.get_umkm_analytics_summary(uuid) to authenticated;

-- ---------------------------------------------------------------- 10. Perbarui Admin dashboard summary untuk Dual ACC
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
         count(*) filter (where status_bayar = 'menunggu_konfirmasi' and acc_admin <> 'disetujui')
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

notify pgrst, 'reload schema';
