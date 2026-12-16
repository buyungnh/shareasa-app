-- Pajak & rincian pembayaran transparan.
--
-- Rincian tagihan donatur per pesanan:
--   total = harga makanan + pajak restoran + ongkir + biaya admin + PPN biaya admin - diskon
-- Pembagian uang:
--   bagian vendor  = makanan - komisi + ongkir vendor + pajak restoran (vendor yang menyetor)
--   untung Shareasa = komisi + biaya admin + ongkir GoSend - diskon voucher
--   PPN biaya admin = ditahan Shareasa untuk disetor (bukan keuntungan)
--   bagian vendor + untung Shareasa + PPN = total yang dibayar donatur
-- Tarif default: pajak restoran 10%, PPN biaya admin 11% (bisa diubah Admin; 0 = tidak dipungut).
-- Fidyah tidak dikenai pajak.
--
-- PRASYARAT: jalankan 20261216180000_dompet_vendor_dan_pencairan_harian.sql lebih dulu.
-- NON-DESTRUKTIF: hanya menambah kolom (if not exists) & mengganti fungsi.

-- ---------------------------------------------------------------- 1. Kolom
alter table public.pengaturan_pencairan
  add column if not exists pajak_resto_persen numeric not null default 10 check (pajak_resto_persen between 0 and 100);
alter table public.pengaturan_pencairan
  add column if not exists ppn_admin_persen numeric not null default 11 check (ppn_admin_persen between 0 and 100);

alter table public.orders add column if not exists pajak_resto numeric not null default 0;
alter table public.orders add column if not exists pajak_ppn numeric not null default 0;

alter table public.pencairan_batch add column if not exists total_pajak_ppn numeric not null default 0;
alter table public.pencairan_batch add column if not exists total_pajak_resto numeric not null default 0;

-- ---------------------------------------------------------------- 2. Bagi hasil sadar pajak
drop function if exists private.bagi_hasil(public.orders, public.pengaturan_pencairan);
create function private.bagi_hasil(o public.orders, s public.pengaturan_pencairan)
returns table (vendor numeric, komisi numeric, platform numeric, ppn numeric, pajak_resto numeric)
language sql
stable
set search_path = ''
as $$
  with v as (
    select
      greatest(coalesce(o.ongkir, 0), 0) as ongkir,
      greatest(coalesce(o.biaya_layanan, 0), 0) as layanan,
      greatest(coalesce(o.diskon, 0), 0) as diskon,
      greatest(coalesce(o.pajak_resto, 0), 0) as resto,
      greatest(coalesce(o.pajak_ppn, 0), 0) as ppn,
      coalesce(o.total_harga, 0) as total,
      case when o.jenis = 'fidyah' then s.komisi_fidyah_persen else s.komisi_persen end as pct,
      coalesce(o.kurir, '') ilike '%vendor%' as antar_vendor
  ), m as (
    select v.*, greatest(v.total - v.ongkir - v.layanan - v.resto - v.ppn + v.diskon, 0) as makanan from v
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
    k.makanan - k.komisi + k.ongkir_vendor + k.resto,
    k.komisi,
    k.total - (k.makanan - k.komisi + k.ongkir_vendor + k.resto) - k.ppn,
    k.ppn,
    k.resto
  from k;
$$;

-- ---------------------------------------------------------------- 3. Pencairan harian (catat pajak per batch)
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
  v_ppn numeric;
  v_resto numeric;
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
           coalesce(sum(b.ppn), 0), coalesce(sum(b.pajak_resto), 0),
           array_agg(o.kode order by o.created_at), array_agg(o.id order by o.created_at)
      into v_jumlah, v_komisi, v_platform, v_ppn, v_resto, v_kodes, v_ids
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

    insert into public.pencairan_batch (id, umkm_id, tanggal, jumlah, kode_pesanan, total_komisi, total_platform,
      total_pajak_ppn, total_pajak_resto)
    values (v_id, v_umkm.umkm_id, v_tanggal, v_jumlah, v_kodes, v_komisi, v_platform, v_ppn, v_resto);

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

-- ---------------------------------------------------------------- 4. RPC Donasi v4 (+ pajak restoran & PPN biaya admin)
-- Salinan create_food_donation_v3 dengan pajak yang dihitung & divalidasi server.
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
  -- Pajak dihitung server dari tarif yang berlaku; harus sama dengan yang ditampilkan ke donatur.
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
    lokasi_terkini, eta, linimasa
  ) values (
    p_kode,
    v_uid, v_prod.id, v_umkm.id, 'makanan', 'sponsor_umkm', v_prod.nama_produk, v_nama,
    p_porsi, v_prod.harga, v_total, p_metode, v_status_bayar, 'pending', p_jadwal, p_catatan,
    p_alamat_penerima, v_kurir, v_ongkir, v_resi, nullif(trim(p_kode_voucher), ''), v_diskon,
    coalesce(nullif(trim(p_mata_uang), ''), 'IDR'), v_ref,
    nullif(trim(p_bukti_bayar_url), ''), nullif(trim(p_catatan_bayar), ''),
    case when v_has_proof then now() else null end, v_layanan, v_jarak, v_pajak_resto, v_pajak_ppn,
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
revoke execute on function public.create_food_donation_v4(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text, numeric, numeric, numeric, numeric) from public, anon;
grant execute on function public.create_food_donation_v4(text, uuid, integer, text, text, text, text, text, numeric, text, numeric, text, text, text, text, numeric, numeric, numeric, numeric) to authenticated;

-- ---------------------------------------------------------------- 5. Pengaturan Admin (+ tarif pajak)
drop function if exists public.admin_atur_pencairan(numeric, numeric, text, text, numeric, boolean, boolean, boolean);
create or replace function public.admin_atur_pencairan(
  p_komisi_persen numeric,
  p_komisi_fidyah_persen numeric,
  p_pajak_resto_persen numeric,
  p_ppn_admin_persen numeric,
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
        pajak_resto_persen = p_pajak_resto_persen,
        ppn_admin_persen = p_ppn_admin_persen,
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
revoke execute on function public.admin_atur_pencairan(numeric, numeric, numeric, numeric, text, text, numeric, boolean, boolean, boolean) from public, anon;
grant execute on function public.admin_atur_pencairan(numeric, numeric, numeric, numeric, text, text, numeric, boolean, boolean, boolean) to authenticated;

notify pgrst, 'reload schema';
