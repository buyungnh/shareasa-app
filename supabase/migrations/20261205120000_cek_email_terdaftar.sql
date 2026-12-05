-- =============================================================================
-- Shareasa — cek email terdaftar untuk form Daftar (5 Des 2026)
--
-- Form Daftar memanggil fungsi ini SEBELUM mengirim kode OTP, supaya akun baru
-- tidak bisa memakai email yang sudah punya akun (dan tidak ada email kode yang
-- terkirim ke pemilik akun tersebut). Hanya MENAMBAH satu fungsi; tidak ada tabel
-- atau data yang diubah.
--
-- Fungsi hanya mengembalikan true/false. Informasi yang sama sudah bisa diketahui
-- dari endpoint OTP Supabase (`otp_disabled` untuk email yang belum terdaftar).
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
  );
$$;

comment on function public.email_terdaftar(text) is
  'Form Daftar Shareasa: true bila email sudah punya akun (dicek sebelum kirim kode OTP).';

revoke execute on function public.email_terdaftar(text) from public;
grant execute on function public.email_terdaftar(text) to anon, authenticated;
