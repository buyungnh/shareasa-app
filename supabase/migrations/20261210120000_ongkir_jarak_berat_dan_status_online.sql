-- Ongkir berbasis jarak & berat (GoSend / Diantar Vendor) + status Online/Offline UMKM.
-- Migrasi ini NON-DESTRUKTIF: hanya menambah kolom (if not exists) & fungsi baru.
-- Kolom profiles.no_hp TIDAK dihapus (hanya tidak lagi ditampilkan di aplikasi).

-- ---------------------------------------------------------------- 1. Berat per porsi produk
alter table public.products add column if not exists berat_gram integer not null default 500;
do $$ begin
  alter table public.products add constraint products_berat_gram_check check (berat_gram between 1 and 20000);
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------- 2. Rincian biaya pesanan
alter table public.orders add column if not exists biaya_layanan numeric not null default 0;
alter table public.orders add column if not exists jarak_km numeric;

-- ---------------------------------------------------------------- 3. Status Online/Offline UMKM
alter table public.umkm add column if not exists is_online boolean not null default false;
alter table public.umkm add column if not exists terakhir_aktif timestamptz;

-- Realtime: perubahan status toko langsung terlihat oleh donatur.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'umkm'
     ) then
    alter publication supabase_realtime add table public.umkm;
  end if;
end $$;

-- ---------------------------------------------------------------- 4. RPC Donasi v3 (ongkir + biaya layanan + jarak)
-- Salinan create_food_donation_v2 (20261209130000) dengan p_biaya_layanan & p_jarak_km.
-- total = subtotal - diskon + ongkir + biaya_layanan.
create or replace function public.create_food_donation_v3(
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
  p_jarak_km numeric default null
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
  v_total := greatest(0, v_subtotal - v_diskon + v_ongkir + v_layanan);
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
    bukti_bayar_url, catatan_bayar, waktu_unggah_bayar, biaya_layanan, jarak_km,
    lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_prod.id, v_umkm.id, 'makanan', 'sponsor_umkm', v_prod.nama_produk, v_nama,
    p_porsi, v_prod.harga, v_total, p_metode, v_status_bayar, 'pending', p_jadwal, p_catatan,
    p_alamat_penerima, v_kurir, v_ongkir, v_resi, nullif(trim(p_kode_voucher), ''), v_diskon,
    coalesce(nullif(trim(p_mata_uang), ''), 'IDR'), v_ref,
    nullif(trim(p_bukti_bayar_url), ''), nullif(trim(p_catatan_bayar), ''),
    case when v_has_proof then now() else null end, v_layanan, v_jarak,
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
revoke execute on function public.create_food_donation_v3(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text, numeric, numeric) from public, anon;
grant execute on function public.create_food_donation_v3(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text, numeric, numeric) to authenticated;

-- ---------------------------------------------------------------- 5. Supaya PostgREST mengenali kolom & fungsi baru
notify pgrst, 'reload schema';
