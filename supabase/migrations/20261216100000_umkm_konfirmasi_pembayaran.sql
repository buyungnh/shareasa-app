-- Warung makan (UMKM) ikut mengonfirmasi pembayaran pesanan tokonya sendiri,
-- tidak hanya Admin. NON-DESTRUKTIF: hanya menambah fungsi baru;
-- admin_confirm_payment tetap seperti semula.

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
  v_new_status text;
  v_steps jsonb;
  v_reason text;
  v_admin record;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;

  select * into v_order from public.orders where id = p_order for update;
  if not found then raise exception 'Transaksi tidak ditemukan.'; end if;

  select * into v_umkm from public.umkm where id = v_order.umkm_id;
  if not found or v_umkm.owner_id is distinct from v_uid then
    raise exception 'Akses ditolak: hanya warung penerima pesanan ini yang dapat mengonfirmasi.';
  end if;

  if v_order.status_bayar = 'lunas' then
    return v_order; -- sudah dikonfirmasi (oleh Admin atau warung)
  end if;

  if p_approved then
    v_new_status := case when v_order.status = 'pending' then 'diterima' else v_order.status end;
    select jsonb_agg(
      case
        when step->>'key' = 'pending' then step || jsonb_build_object('done', true, 'current', false)
        when step->>'key' = 'accepted' then step || jsonb_build_object('done', true, 'current', v_new_status = 'diterima', 'time', to_char(now(), 'HH24:MI'), 'desc', 'Dana diverifikasi masuk oleh ' || v_umkm.nama_umkm)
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

    perform public.notify(
      v_order.donor_id,
      case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
      'Pembayaran Dikonfirmasi Warung!',
      'Dana ' || v_order.kode || ' sudah diterima ' || v_umkm.nama_umkm || ' (Lunas).',
      'Alhamdulillah, ' || v_umkm.nama_umkm || ' mengonfirmasi dana untuk ' || v_order.nama_makanan || ' sudah masuk.',
      '/donor/donation/' || v_order.kode || '/status'
    );
  else
    v_reason := coalesce(nullif(trim(p_alasan), ''), 'Dana belum masuk ke warung. Silakan cek & unggah ulang bukti.');
    update public.orders
      set status_bayar = 'gagal',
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
      v_umkm.nama_umkm || ' belum menerima dana transaksi ' || v_order.kode || '. Alasan: ' || v_reason || '. Silakan unggah ulang bukti pembayaran.',
      '/donor/donation/' || v_order.kode || '/status'
    );
  end if;

  -- Admin tetap diberi tahu keputusan warung.
  for v_admin in select id from public.profiles where role = 'admin' loop
    perform public.notify(v_admin.id, 'Pembayaran',
      'Warung ' || case when p_approved then 'Mengonfirmasi' else 'Menolak' end || ' Pembayaran (' || v_order.kode || ')',
      v_umkm.nama_umkm || ' menandai dana ' || case when p_approved then 'sudah masuk.' else 'belum masuk.' end,
      'Keputusan pembayaran transaksi ' || v_order.kode || ' dibuat oleh ' || v_umkm.nama_umkm || '.',
      '/admin/orders');
  end loop;

  return v_order;
end;
$$;
revoke execute on function public.umkm_confirm_payment(uuid, boolean, text) from public, anon;
grant execute on function public.umkm_confirm_payment(uuid, boolean, text) to authenticated;

notify pgrst, 'reload schema';
