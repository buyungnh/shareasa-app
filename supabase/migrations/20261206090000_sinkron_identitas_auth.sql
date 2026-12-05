-- =============================================================================
-- Shareasa — isi "Display name" & "Phone" di Authentication → Users (6 Des 2026)
--
-- Aplikasi memanggil fungsi ini setelah daftar, saat masuk, dan saat profil diubah,
-- supaya kolom Display name & Phone di dashboard Supabase ikut terisi dari profil.
-- Hanya MENAMBAH satu fungsi; tidak ada tabel atau data lain yang diubah.
--
-- * Display name → raw_user_meta_data.display_name (+ full_name).
-- * Phone        → auth.users.phone, format 62xxxxxxxxxx (tanpa "+"). Nomor ini
--   TIDAK diverifikasi lewat SMS (penyedia SMS belum aktif); verifikasi email tetap
--   lewat kode OTP. Bila nomor sudah dipakai akun lain, nomor dilewati.
-- * Hanya mengubah akun yang sedang login (auth.uid()).
-- =============================================================================

create or replace function public.sinkron_identitas_auth(p_nama text, p_no_hp text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_nama text := trim(coalesce(p_nama, ''));
  v_hp text := regexp_replace(coalesce(p_no_hp, ''), '[^0-9]', '', 'g');
  v_hasil text := 'ok';
begin
  if v_uid is null then
    raise exception 'Harus masuk terlebih dahulu.' using errcode = '42501';
  end if;

  if v_nama <> '' then
    update auth.users
       set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
             || jsonb_build_object('display_name', v_nama, 'full_name', v_nama)
     where id = v_uid;
  end if;

  -- 0812… → 62812…
  if v_hp like '0%' then
    v_hp := '62' || substr(v_hp, 2);
  end if;

  if length(v_hp) between 10 and 15 then
    begin
      update auth.users set phone = v_hp where id = v_uid;
    exception when unique_violation then
      v_hasil := 'hp_dipakai';
    end;
  elsif v_hp <> '' then
    v_hasil := 'hp_tidak_valid';
  end if;

  return v_hasil;
end;
$$;

comment on function public.sinkron_identitas_auth(text, text) is
  'Shareasa: salin nama & no HP profil ke Display name & Phone di Supabase Auth (akun yang login).';

revoke execute on function public.sinkron_identitas_auth(text, text) from public, anon;
grant execute on function public.sinkron_identitas_auth(text, text) to authenticated;
