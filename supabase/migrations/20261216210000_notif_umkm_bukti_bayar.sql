-- Notifikasi ke akun UMKM saat donatur mengirim bukti pembayaran.
-- Sejak warung ikut mengonfirmasi pembayaran (20261216100000), pemilik warung juga
-- harus tahu ada bukti bayar masuk — sebelumnya hanya Admin yang dikabari.
-- NON-DESTRUKTIF: hanya mengganti isi fungsi dengan tanda tangan yang sama.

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
        updated_at = now()
    where id = p_order
    returning * into v_order;

  for v_admin in select id from public.profiles where role = 'admin' loop
    perform public.notify(v_admin.id, 'Pembayaran', 'Bukti Pembayaran Dikirim (' || v_order.kode || ')',
      coalesce(v_order.nama_donatur, 'Donatur') || ' mengirim bukti pembayaran ' || coalesce(v_order.metode_bayar, ''),
      'Mohon konfirmasi pembayaran untuk transaksi ' || v_order.kode || ' di Panel Admin.',
      '/admin/orders');
  end loop;

  -- Pemilik warung (bila tokonya sudah tertaut ke akun UMKM).
  select owner_id into v_owner from public.umkm where id = v_order.umkm_id;
  perform public.notify(v_owner, 'Pembayaran', 'Bukti Bayar Masuk (' || v_order.kode || ')',
    coalesce(v_order.nama_donatur, 'Donatur') || ' mengirim bukti pembayaran ' || coalesce(v_order.metode_bayar, '') || '.',
    'Cek mutasi QRIS lalu ACC atau tolak pembayaran pesanan ' || v_order.kode || '.',
    '/umkm/distributions/' || v_order.kode || '/status');

  return v_order;
end;
$$;
revoke execute on function public.submit_payment_proof(uuid, text, text) from public, anon;
grant execute on function public.submit_payment_proof(uuid, text, text) to authenticated;

notify pgrst, 'reload schema';
