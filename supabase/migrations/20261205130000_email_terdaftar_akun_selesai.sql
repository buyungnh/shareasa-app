-- =============================================================================
-- Shareasa — cek email terdaftar, versi 2 (5 Des 2026)
--
-- Menggantikan isi fungsi dari 20261205120000_cek_email_terdaftar.sql. Boleh
-- dijalankan langsung walaupun versi 1 belum pernah dijalankan (create or replace).
-- Hanya mengganti satu fungsi; tidak ada tabel atau data yang diubah.
--
-- Alur Daftar: form → kode OTP ke email baru → kata sandi disimpan &
-- `pendaftaran_selesai = true` di metadata. Akun dari form yang kodenya tidak
-- pernah dimasukkan (punya `pendaftaran_id` tapi belum selesai) TIDAK dihitung
-- terdaftar, supaya pemilik email bisa mendaftar ulang dan tidak terkunci.
-- Akun lama (tanpa `pendaftaran_id`, mis. akun uji) tetap dihitung terdaftar.
-- =============================================================================

create or replace function public.email_terdaftar(p_email text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from auth.users u
    where lower(u.email) = lower(trim(p_email))
      and u.deleted_at is null
      and not (
        u.raw_user_meta_data ? 'pendaftaran_id'
        and coalesce(u.raw_user_meta_data->>'pendaftaran_selesai', '') <> 'true'
      )
  );
$$;

comment on function public.email_terdaftar(text) is
  'Form Daftar Shareasa: true bila email sudah dipakai akun yang selesai mendaftar.';

revoke execute on function public.email_terdaftar(text) from public;
grant execute on function public.email_terdaftar(text) to anon, authenticated;
