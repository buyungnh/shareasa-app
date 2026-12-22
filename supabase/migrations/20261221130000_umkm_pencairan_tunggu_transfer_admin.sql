-- =============================================================================
-- Shareasa — Alur Pengajuan Pencairan Dana UMKM Menunggu Transfer Admin
-- NON-DESTRUKTIF: hanya menambah kolom flag (if not exists) & memperbarui RPC.
--
-- Perubahan:
-- 1. Tambah `pencairan_batch.saldo_sudah_dipotong` (default false) untuk membedakan
--    batch dari `umkm_cairkan_dana` (saldo sudah ditahan saat pengajuan) vs batch
--    dari `jalankan_pencairan_harian` (saldo baru dipotong saat Admin menandai transfer).
-- 2. `public.umkm_cairkan_dana`:
--    - status awal `'perlu_transfer'`, `ditransfer_at = null`, `ditransfer_oleh = null`.
--    - `saldo_sudah_dipotong = true`.
--    - `dompet_umkm.saldo` langsung dikurangi (ditahan), `total_ditransfer` BELUM ditambah.
--    - Notifikasi UMKM: "Pengajuan Pencairan Diterima (Menunggu Transfer Admin)".
--    - Notifikasi Admin mengarah ke `/admin/payouts`.
-- 3. `public.admin_tandai_pencairan_ditransfer`:
--    - Ubah status menjadi `'sudah_transfer'`, isi `ditransfer_at = now()`, `ditransfer_oleh = auth.uid()`.
--    - Jangan memotong `dompet_umkm.saldo` dua kali bila `saldo_sudah_dipotong = true`.
--    - Tambahkan `total_ditransfer = total_ditransfer + v_b.jumlah`.
-- =============================================================================

alter table public.pencairan_batch
  add column if not exists saldo_sudah_dipotong boolean not null default false;

-- ---------------------------------------------------------------- 1. UMKM mengajukan pencairan dana
create or replace function public.umkm_cairkan_dana(
  p_jumlah numeric default null,
  p_catatan text default null
)
returns public.pencairan_batch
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
    status, ditransfer_at, ditransfer_oleh, saldo_sudah_dipotong,
    nama_bank, nomor_rekening, atas_nama, catatan
  ) values (
    v_id, v_umkm.id, v_tanggal, v_jumlah, coalesce(v_kodes, '{}'),
    v_komisi, v_platform, v_ppn, v_resto,
    'perlu_transfer', null, null, true,
    v_bank, v_nomor, v_holder,
    coalesce(nullif(trim(p_catatan), ''), 'Pengajuan pencairan dana oleh pemilik UMKM')
  ) returning * into v_batch;

  if coalesce(array_length(v_ids, 1), 0) > 0 then
    update public.orders
      set pencairan_id = v_id,
          dicairkan_at = now()
      where id = any (v_ids);
  end if;

  -- Tahan dana dengan mengurangi saldo saat pengajuan; total_ditransfer baru bertambah saat Admin transfer.
  update public.dompet_umkm
    set saldo = greatest(saldo - v_jumlah, 0),
        updated_at = now()
    where umkm_id = v_umkm.id;

  perform public.notify(
    v_uid,
    'Pembayaran',
    'Pengajuan Pencairan Diterima (Menunggu Transfer Admin)',
    'Pengajuan Rp ' || to_char(v_jumlah, 'FM999G999G999G990') || ' ke ' || v_bank || ' (' || v_nomor || ') menunggu transfer Admin.',
    'Pengajuan pencairan ' || v_id || ' sebesar Rp ' || to_char(v_jumlah, 'FM999G999G999G990')
      || ' ke ' || v_bank || ' · ' || v_nomor || ' a.n. ' || v_holder
      || ' telah diterima dan menunggu transfer oleh Admin Shareasa.',
    '/umkm/wallet'
  );

  for v_admin in select id from public.profiles where role = 'admin' loop
    perform public.notify(
      v_admin.id,
      'Pembayaran',
      'Pengajuan Pencairan UMKM (' || v_id || ')',
      v_umkm.nama_umkm || ' mengajukan pencairan Rp ' || to_char(v_jumlah, 'FM999G999G999G990') || '.',
      v_umkm.nama_umkm || ' mengajukan pencairan ' || v_id || ' sebesar Rp '
        || to_char(v_jumlah, 'FM999G999G999G990') || ' ke ' || v_bank || ' (' || v_nomor
        || ' a.n. ' || v_holder || '). Silakan transfer lalu tandai Sudah Ditransfer.',
      '/admin/payouts'
    );
  end loop;

  return v_batch;
end;
$$;
revoke execute on function public.umkm_cairkan_dana(numeric, text) from public, anon;
grant execute on function public.umkm_cairkan_dana(numeric, text) to authenticated;

-- ---------------------------------------------------------------- 2. Admin tandai sudah ditransfer
create or replace function public.admin_tandai_pencairan_ditransfer(
  p_batch text,
  p_catatan text default null
)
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
        catatan = coalesce(nullif(trim(coalesce(p_catatan, '')), ''), catatan)
    where id = p_batch
    returning * into v_b;

  update public.dompet_umkm
    set saldo = case
          when coalesce(v_b.saldo_sudah_dipotong, false) then saldo
          else greatest(saldo - v_b.jumlah, 0)
        end,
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

notify pgrst, 'reload schema';
