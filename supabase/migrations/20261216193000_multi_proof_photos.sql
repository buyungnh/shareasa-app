-- Dukungan multi-foto bukti pengiriman produk UMKM (hingga beberapa foto per transaksi).
alter table public.orders
  add column if not exists bukti_penyaluran_urls text[] not null default '{}';

update public.orders
set bukti_penyaluran_urls = array[bukti_penyaluran_url]
where bukti_penyaluran_url is not null
  and btrim(bukti_penyaluran_url) <> ''
  and cardinality(bukti_penyaluran_urls) = 0;

drop function if exists public.complete_order_with_proof(uuid, text, text, text, text);

create or replace function public.complete_order_with_proof(
  p_order uuid,
  p_foto_url text,
  p_diterima_oleh text,
  p_lokasi text,
  p_catatan text,
  p_foto_urls text[] default null
)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
  v_urls text[] := '{}';
  v_primary text;
begin
  if p_foto_urls is not null and cardinality(p_foto_urls) > 0 then
    select coalesce(array_agg(u order by first_ord), '{}')
    into v_urls
    from (
      select u, min(ord) as first_ord
      from (
        select nullif(btrim(x), '') as u, ord
        from unnest(p_foto_urls) with ordinality as t(x, ord)
      ) s
      where u is not null
      group by u
    ) q;
  end if;

  if cardinality(v_urls) = 0 and nullif(btrim(coalesce(p_foto_url, '')), '') is not null then
    v_urls := array[btrim(p_foto_url)];
  end if;

  v_primary := coalesce(nullif(btrim(coalesce(p_foto_url, '')), ''), v_urls[1]);

  perform public.update_order_status(p_order, 'disalurkan');

  update public.orders
  set
    bukti_penyaluran_url = v_primary,
    bukti_penyaluran_urls = v_urls,
    diterima_oleh = p_diterima_oleh,
    lokasi_serah = p_lokasi,
    catatan_serah = p_catatan,
    kode_verifikasi = 'VER-' || right(kode, 3),
    waktu_serah = now(),
    lokasi_terkini = 'Tiba di ' || p_lokasi
  where id = p_order
  returning * into v_order;

  update public.umkm
  set total_tersalurkan = total_tersalurkan + v_order.jumlah
  where id = v_order.umkm_id;

  perform public.notify(
    v_order.donor_id,
    case when v_order.jenis = 'fidyah' then 'Fidyah' else 'Donasi' end,
    'Bukti Penyerahan Donasi Diunggah!',
    case
      when cardinality(v_urls) > 1 then 'Bukti selesai (' || cardinality(v_urls) || ' foto) untuk ' || v_order.kode || ' telah diunggah.'
      else 'Bukti selesai untuk ' || v_order.kode || ' telah diunggah.'
    end,
    v_order.jumlah || ' porsi ' || v_order.nama_makanan || ' telah diterima oleh ' || p_diterima_oleh || ' di ' || p_lokasi || '.',
    '/donor/donation/' || v_order.kode || '/proof'
  );

  return v_order;
end;
$$;

revoke all on function public.complete_order_with_proof(uuid, text, text, text, text, text[]) from public, anon;
grant execute on function public.complete_order_with_proof(uuid, text, text, text, text, text[]) to authenticated;
