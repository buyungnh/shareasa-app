-- MODE UJI pencairan: untuk mencoba alur dompet vendor tanpa menunggu 23:59.
-- Bila Admin menyalakan mode uji, vendor bisa mengeklaim sendiri bagian dananya
-- 1 menit setelah pesanan memenuhi syarat cair (Lunas [+ selesai disalurkan]), dan dananya
-- langsung tercatat cair ke rekening percobaan (bukan transfer uang sungguhan).
-- Default MATI → perilaku produksi (pencairan harian 23:59) tidak berubah.
-- NON-DESTRUKTIF. Prasyarat: 20261216180000 & 20261216200000.

alter table public.pengaturan_pencairan
  add column if not exists mode_uji boolean not null default false;

-- Admin menyalakan / mematikan mode uji.
create or replace function public.admin_atur_mode_uji(p_aktif boolean)
returns public.pengaturan_pencairan
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.pengaturan_pencairan;
begin
  if not private.is_admin() then
    raise exception 'Akses ditolak: khusus Administrator.';
  end if;
  insert into public.pengaturan_pencairan (id, mode_uji) values (1, coalesce(p_aktif, false))
  on conflict (id) do update set mode_uji = excluded.mode_uji
  returning * into v_s;
  return v_s;
end;
$$;
revoke execute on function public.admin_atur_mode_uji(boolean) from public, anon;
grant execute on function public.admin_atur_mode_uji(boolean) to authenticated;

-- Vendor mengeklaim dana tokonya sendiri (hanya saat mode uji aktif).
-- Mengembalikan id batch pencairan, atau null bila belum ada dana yang bisa diklaim.
create or replace function public.umkm_klaim_pencairan()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_s public.pengaturan_pencairan;
  v_umkm_id uuid;
  v_tanggal date := (now() at time zone 'Asia/Jakarta')::date;
  v_jumlah numeric;
  v_komisi numeric;
  v_platform numeric;
  v_ppn numeric;
  v_resto numeric;
  v_kodes text[];
  v_ids uuid[];
  v_id text;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  select * into v_s from public.pengaturan_pencairan where id = 1;
  if not found or not v_s.mode_uji then
    raise exception 'Klaim dana hanya tersedia saat Mode Uji pencairan dinyalakan Admin.';
  end if;
  select id into v_umkm_id from public.umkm where owner_id = v_uid limit 1;
  if v_umkm_id is null then raise exception 'Akun ini belum punya toko UMKM.'; end if;

  -- Satu proses pencairan pada satu waktu (sama dengan pencairan harian).
  perform pg_advisory_xact_lock(hashtext('shareasa_pencairan_harian'));

  select coalesce(sum(b.vendor), 0), coalesce(sum(b.komisi), 0), coalesce(sum(b.platform), 0),
         coalesce(sum(b.ppn), 0), coalesce(sum(b.pajak_resto), 0),
         array_agg(o.kode order by o.created_at), array_agg(o.id order by o.created_at)
    into v_jumlah, v_komisi, v_platform, v_ppn, v_resto, v_kodes, v_ids
    from public.orders o
    cross join lateral private.bagi_hasil(o, v_s) b
    where o.umkm_id = v_umkm_id
      and o.pencairan_id is null
      and o.status_bayar = 'lunas'
      and o.status <> 'dibatalkan'
      and (v_s.syarat_cair = 'lunas' or o.status = 'disalurkan')
      -- Timer 1 menit sejak pesanan terakhir berubah (Lunas / selesai disalurkan).
      and o.updated_at <= now() - interval '1 minute';

  if v_jumlah is null or v_jumlah <= 0 then return null; end if;

  v_id := 'PAY-' || to_char(v_tanggal, 'YYYYMMDD') || '-'
    || upper(substr(md5(v_umkm_id::text || clock_timestamp()::text), 1, 6));

  insert into public.pencairan_batch (id, umkm_id, tanggal, jumlah, kode_pesanan, total_komisi, total_platform,
    total_pajak_ppn, total_pajak_resto, status, ditransfer_at, catatan)
  values (v_id, v_umkm_id, v_tanggal, v_jumlah, v_kodes, v_komisi, v_platform, v_ppn, v_resto,
    'sudah_transfer', now(),
    'Cair langsung ke rekening percobaan (mode uji, bukan transfer sungguhan)');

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

  -- Mode uji: langsung tercatat cair ke rekening percobaan (tanpa menunggu transfer Admin).
  insert into public.dompet_umkm (umkm_id, saldo, total_ditransfer, updated_at)
  values (v_umkm_id, 0, v_jumlah, now())
  on conflict (umkm_id) do update
    set total_ditransfer = public.dompet_umkm.total_ditransfer + excluded.total_ditransfer, updated_at = now();

  perform public.notify(v_uid, 'Pembayaran',
    'Dana Cair (Percobaan): Rp ' || to_char(v_jumlah, 'FM999G999G999G990'),
    coalesce(array_length(v_kodes, 1), 0) || ' pesanan cair ke rekening percobaan.',
    'Bagian Anda dari ' || coalesce(array_length(v_kodes, 1), 0) || ' pesanan (' || v_id
      || ') langsung cair ke rekening percobaan. Ini mode uji, bukan transfer uang sungguhan.',
    '/umkm/wallet');

  return v_id;
end;
$$;
revoke execute on function public.umkm_klaim_pencairan() from public, anon;
grant execute on function public.umkm_klaim_pencairan() to authenticated;

notify pgrst, 'reload schema';
