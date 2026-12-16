-- =============================================================================
-- Shareasa — Sinkronisasi Foto Profil UMKM ke `umkm.foto_url` & Akses Storage Media
-- 1. Backfill `umkm.foto_url` dari `profiles.avatar_url` untuk toko milik UMKM terdaftar.
-- 2. Trigger `profiles` -> `umkm.foto_url` saat foto profil diunggah/dihapus.
-- 3. Trigger `umkm` BEFORE INSERT agar toko baru otomatis membawa `profiles.avatar_url`.
-- 4. Policy SELECT publik untuk bucket media (`product-images`, `proof-photos`, `avatars`).
-- =============================================================================

-- 1. Backfill UMKM yang sudah punya `owner_id` & `profiles.avatar_url`
update public.umkm u
set foto_url = p.avatar_url
from public.profiles p
where u.owner_id = p.id
  and p.avatar_url is not null
  and p.avatar_url <> ''
  and (u.foto_url is null or u.foto_url = '' or u.foto_url like 'assets/%');

-- 2. Trigger saat `profiles.avatar_url` diperbarui/dihapus
create or replace function public.sync_profile_avatar_to_umkm()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.avatar_url is distinct from old.avatar_url then
    update public.umkm
    set foto_url = new.avatar_url
    where owner_id = new.id;
  end if;
  return new;
end;
$$;

drop trigger if exists sync_profile_avatar_to_umkm on public.profiles;
create trigger sync_profile_avatar_to_umkm
  after update of avatar_url on public.profiles
  for each row execute function public.sync_profile_avatar_to_umkm();

-- 3. Trigger saat baris baru `umkm` dibuat setelah pemilik sudah unggah foto profil
create or replace function public.fill_umkm_foto_from_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.owner_id is not null and (new.foto_url is null or new.foto_url = '') then
    select p.avatar_url
    into new.foto_url
    from public.profiles p
    where p.id = new.owner_id;
  end if;
  return new;
end;
$$;

drop trigger if exists fill_umkm_foto_from_owner on public.umkm;
create trigger fill_umkm_foto_from_owner
  before insert on public.umkm
  for each row execute function public.fill_umkm_foto_from_owner();

-- 4. Policy SELECT agar bucket media publik bisa dibaca dan mendukung upsert
drop policy if exists "Shareasa public read media buckets" on storage.objects;
create policy "Shareasa public read media buckets" on storage.objects
  for select to anon, authenticated
  using (bucket_id in ('product-images', 'proof-photos', 'avatars'));
