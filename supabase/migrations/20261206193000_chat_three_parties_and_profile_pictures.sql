-- =============================================================================
-- Shareasa — Fitur Chat 3 Pihak (Donatur, UMKM, Penerima) & Profile Pictures
--
-- 1. Bucket Storage `profile-pictures` + Policies + `profiles.avatar_path`
-- 2. Relasi 3 pihak pada `orders.penerima_id` & `food_requests.order_id`
-- 3. Tabel `public.chats` & perluasan `public.chat_messages` untuk 3 pihak
-- 4. Realtime publication untuk `chats` & `chat_messages`
-- 5. RLS & RPC aman (`SECURITY DEFINER`) untuk percakapan & profil lawan bicara
-- =============================================================================

-- ---------------------------------------------------------------- 1. Profile Pictures Storage & Columns
alter table public.profiles
  add column if not exists avatar_path text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'profile-pictures',
  'profile-pictures',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = true,
      file_size_limit = 5242880,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- Helper cek apakah pengguna yang login berhak melihat foto profil folder `<uid>`
create or replace function public.can_view_profile_picture(p_folder text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_target uuid;
  v_me uuid := auth.uid();
begin
  if v_me is null or p_folder is null then
    return false;
  end if;
  if p_folder !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  v_target := p_folder::uuid;
  if v_target = v_me then
    return true;
  end if;
  -- Pemilik UMKM dapat dilihat pengguna terautentikasi; atau pihak yang terhubung di order/request/chat
  if exists (select 1 from public.umkm u where u.owner_id = v_target) then
    return true;
  end if;
  if exists (
    select 1 from public.chats c
    where (c.participant_one_id = v_me and c.participant_two_id = v_target)
       or (c.participant_two_id = v_me and c.participant_one_id = v_target)
  ) then
    return true;
  end if;
  if exists (
    select 1 from public.orders o
    left join public.umkm u on u.id = o.umkm_id
    where (o.donor_id = v_me and (o.penerima_id = v_target or u.owner_id = v_target))
       or (o.penerima_id = v_me and (o.donor_id = v_target or u.owner_id = v_target))
       or (u.owner_id = v_me and (o.donor_id = v_target or o.penerima_id = v_target))
  ) then
    return true;
  end if;
  if exists (
    select 1 from public.food_requests fr
    left join public.umkm u on u.id = fr.umkm_id
    left join public.orders o on o.id = fr.order_id
    where (fr.penerima_id = v_me and (u.owner_id = v_target or o.donor_id = v_target))
       or (u.owner_id = v_me and fr.penerima_id = v_target)
       or (o.donor_id = v_me and fr.penerima_id = v_target)
  ) then
    return true;
  end if;
  return false;
end;
$$;
revoke execute on function public.can_view_profile_picture(text) from public, anon;

drop policy if exists "Profile pictures select authorized" on storage.objects;
create policy "Profile pictures select authorized" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'profile-pictures'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or public.can_view_profile_picture((storage.foldername(name))[1])
    )
  );

drop policy if exists "Profile pictures insert own" on storage.objects;
create policy "Profile pictures insert own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'profile-pictures'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Profile pictures update own" on storage.objects;
create policy "Profile pictures update own" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'profile-pictures'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'profile-pictures'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Profile pictures delete own" on storage.objects;
create policy "Profile pictures delete own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'profile-pictures'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- ---------------------------------------------------------------- 2. Relasi orders <-> food_requests (3 pihak)
alter table public.orders
  add column if not exists penerima_id uuid references public.profiles(id) on delete set null;
create index if not exists orders_penerima_id_idx on public.orders(penerima_id);

alter table public.food_requests
  add column if not exists order_id uuid references public.orders(id) on delete set null;
create index if not exists food_requests_order_id_idx on public.food_requests(order_id);

-- Helper anti-rekursi RLS antara orders & food_requests
create or replace function public.is_beneficiary_of_order(p_order_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.orders o
    where o.id = p_order_id and o.penerima_id = auth.uid()
  )
  or exists (
    select 1 from public.food_requests fr
    where fr.order_id = p_order_id and fr.penerima_id = auth.uid()
  );
$$;
revoke execute on function public.is_beneficiary_of_order(uuid) from public, anon;

create or replace function public.is_donor_of_request(p_order_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_order_id is not null and exists (
    select 1 from public.orders o
    where o.id = p_order_id and o.donor_id = auth.uid()
  );
$$;
revoke execute on function public.is_donor_of_request(uuid) from public, anon;

drop policy if exists "Beneficiary can read linked orders" on public.orders;
create policy "Beneficiary can read linked orders" on public.orders
  for select to authenticated
  using (public.is_beneficiary_of_order(id));

drop policy if exists "Donor can read linked requests" on public.food_requests;
create policy "Donor can read linked requests" on public.food_requests
  for select to authenticated
  using (public.is_donor_of_request(order_id));

-- Perbarui can_access_order agar mencakup penerima terkait
create or replace function public.can_access_order(p_order uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.orders o
    where o.id = p_order
      and (
        o.donor_id = auth.uid()
        or o.penerima_id = auth.uid()
        or public.is_umkm_owner(o.umkm_id)
        or exists (
          select 1 from public.food_requests fr
          where fr.order_id = o.id and fr.penerima_id = auth.uid()
        )
      )
  );
$$;
revoke execute on function public.can_access_order(uuid) from public, anon;

-- Perbarui request_food_portions agar otomatis menautkan order donasi aktif (bila ada)
create or replace function public.request_food_portions(
  p_kode text, p_kode_ambil text, p_product_id uuid, p_porsi integer, p_slot text, p_catatan text default null
) returns public.food_requests
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_prof public.profiles;
  v_prod public.products;
  v_req public.food_requests;
  v_order_id uuid;
begin
  select * into v_prof from public.profiles where id = v_uid;
  if v_prof.role is distinct from 'penerima' then raise exception 'Hanya penerima manfaat yang dapat meminta makanan.'; end if;
  if p_kode !~ '^REQ-[0-9]{4}-[0-9A-Z]{3,8}$' then raise exception 'Kode permintaan tidak valid.'; end if;
  if p_kode_ambil !~ '^SHR-[0-9]{4}$' then raise exception 'Kode pengambilan tidak valid.'; end if;
  if p_porsi not between 1 and 3 then raise exception 'Maksimal 3 porsi per permintaan.'; end if;

  select * into v_prod from public.products where id = p_product_id for update;
  if not found or not v_prod.tersedia then raise exception 'Makanan tidak tersedia.'; end if;
  if v_prod.stok < p_porsi then raise exception 'Stok tidak mencukupi.'; end if;

  -- Tautkan ke order donasi aktif untuk produk atau UMKM terkait bila ada
  select o.id into v_order_id
  from public.orders o
  where o.product_id = p_product_id
    and o.status in ('pending', 'diterima', 'diproses', 'siap', 'disalurkan')
  order by o.created_at desc
  limit 1;

  if v_order_id is null then
    select o.id into v_order_id
    from public.orders o
    where o.umkm_id = v_prod.umkm_id
      and o.status in ('pending', 'diterima', 'diproses', 'siap', 'disalurkan')
    order by o.created_at desc
    limit 1;
  end if;

  update public.products set stok = stok - p_porsi, updated_at = now() where id = v_prod.id;

  insert into public.food_requests (
    kode, penerima_id, product_id, umkm_id, order_id, nama_makanan, nama_penerima, hp_penerima,
    porsi, slot_ambil, kode_ambil, catatan
  ) values (
    p_kode,
    v_uid, v_prod.id, v_prod.umkm_id, v_order_id, v_prod.nama_produk, v_prof.nama_lengkap, v_prof.no_hp,
    p_porsi, p_slot, p_kode_ambil, p_catatan
  ) returning * into v_req;

  if v_order_id is not null then
    update public.orders
    set penerima_id = coalesce(penerima_id, v_uid),
        updated_at = now()
    where id = v_order_id;
  end if;

  perform public.notify(
    (select owner_id from public.umkm where id = v_prod.umkm_id), 'Permintaan',
    'Permintaan Makanan Baru Masuk',
    coalesce(v_prof.nama_lengkap, 'Penerima') || ' mengajukan ' || p_porsi || ' porsi ' || v_prod.nama_produk || '.',
    'Permintaan ' || v_req.kode || ' untuk slot ' || p_slot || '.',
    '/umkm/requests/' || v_req.kode);
  return v_req;
end;
$$;
revoke execute on function public.request_food_portions(text, text, uuid, integer, text, text) from public, anon;
grant execute on function public.request_food_portions(text, text, uuid, integer, text, text) to authenticated;

-- ---------------------------------------------------------------- 3. Tabel `chats` & perluasan `chat_messages`
create table if not exists public.chats (
  id uuid primary key default gen_random_uuid(),
  order_id uuid references public.orders(id) on delete cascade,
  request_id uuid references public.food_requests(id) on delete cascade,
  umkm_id uuid references public.umkm(id) on delete set null,
  tx_code text not null,
  tx_type text not null default 'food' check (tx_type in ('food', 'fidyah', 'request')),
  channel_type text not null default 'donor_umkm'
    check (channel_type in ('donor_umkm', 'donor_beneficiary', 'umkm_beneficiary')),
  participant_one_id uuid not null references public.profiles(id) on delete cascade,
  participant_two_id uuid references public.profiles(id) on delete set null,
  participant_one_role text not null check (participant_one_role in ('donatur', 'umkm', 'penerima')),
  participant_two_role text not null check (participant_two_role in ('donatur', 'umkm', 'penerima')),
  last_message text,
  last_message_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint chats_tx_ref_check check (order_id is not null or request_id is not null),
  constraint chats_distinct_participants check (participant_two_id is null or participant_one_id <> participant_two_id)
);

alter table public.chats enable row level security;

create unique index if not exists chats_order_channel_uidx
  on public.chats(order_id, channel_type)
  where order_id is not null and request_id is null;

create unique index if not exists chats_request_channel_uidx
  on public.chats(request_id, channel_type)
  where request_id is not null;

create index if not exists chats_p1_idx on public.chats(participant_one_id);
create index if not exists chats_p2_idx on public.chats(participant_two_id);
create index if not exists chats_umkm_idx on public.chats(umkm_id);

-- Perluas `chat_messages` agar mendukung chat berbasis `chats`, `orders`, dan `food_requests`
alter table public.chat_messages
  alter column order_id drop not null,
  add column if not exists chat_id uuid references public.chats(id) on delete cascade,
  add column if not exists request_id uuid references public.food_requests(id) on delete cascade;

alter table public.chat_messages drop constraint if exists chat_messages_peran_pengirim_check;
alter table public.chat_messages
  add constraint chat_messages_peran_pengirim_check check (peran_pengirim in ('donatur', 'umkm', 'penerima'));

alter table public.chat_messages drop constraint if exists chat_messages_ref_check;
alter table public.chat_messages
  add constraint chat_messages_ref_check check (chat_id is not null or order_id is not null or request_id is not null);

create index if not exists chat_messages_chat_idx on public.chat_messages(chat_id, created_at);
create index if not exists chat_messages_request_idx on public.chat_messages(request_id, created_at);

-- Backfill pesan lama ke `public.chats`
insert into public.chats (
  order_id, umkm_id, tx_code, tx_type, channel_type,
  participant_one_id, participant_two_id,
  participant_one_role, participant_two_role,
  last_message, last_message_at, created_at, updated_at
)
select distinct on (o.id)
  o.id,
  o.umkm_id,
  coalesce(o.kode, o.id::text),
  case when o.jenis = 'fidyah' then 'fidyah' else 'food' end,
  'donor_umkm',
  o.donor_id,
  u.owner_id,
  'donatur',
  'umkm',
  cm.isi,
  cm.created_at,
  cm.created_at,
  cm.created_at
from public.chat_messages cm
join public.orders o on o.id = cm.order_id
left join public.umkm u on u.id = o.umkm_id
where cm.chat_id is null
  and o.donor_id is not null
order by o.id, cm.created_at desc
on conflict do nothing;

update public.chat_messages cm
set chat_id = c.id
from public.chats c
where cm.chat_id is null
  and cm.order_id = c.order_id
  and c.channel_type = 'donor_umkm';

-- Trigger update last_message & last_message_at di `chats`
create or replace function public.sync_chat_last_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.chat_id is not null then
    update public.chats
    set last_message = new.isi,
        last_message_at = new.created_at,
        updated_at = now()
    where id = new.chat_id;
  end if;
  return new;
end;
$$;
revoke execute on function public.sync_chat_last_message() from public, anon, authenticated;

drop trigger if exists trg_sync_chat_last_message on public.chat_messages;
create trigger trg_sync_chat_last_message
  after insert on public.chat_messages
  for each row execute function public.sync_chat_last_message();

-- ---------------------------------------------------------------- 4. RLS & Akses Chat Ketat per Pihak
create or replace function public.can_access_chat(p_chat_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.chats c
    where c.id = p_chat_id
      and (
        c.participant_one_id = auth.uid()
        or c.participant_two_id = auth.uid()
        or (
          c.umkm_id is not null
          and (c.participant_one_role = 'umkm' or c.participant_two_role = 'umkm')
          and public.is_umkm_owner(c.umkm_id)
        )
      )
  );
$$;
revoke execute on function public.can_access_chat(uuid) from public, anon;
grant execute on function public.can_access_chat(uuid) to authenticated;

drop policy if exists "Participants read chats" on public.chats;
create policy "Participants read chats" on public.chats
  for select to authenticated
  using (public.can_access_chat(id));

drop policy if exists "Participants read chat" on public.chat_messages;
create policy "Participants read chat" on public.chat_messages
  for select to authenticated
  using (
    (chat_id is not null and public.can_access_chat(chat_id))
    or (chat_id is null and order_id is not null and public.can_access_order(order_id))
  );

drop policy if exists "Participants send chat" on public.chat_messages;
create policy "Participants send chat" on public.chat_messages
  for insert to authenticated
  with check (
    pengirim_id = (select auth.uid())
    and (
      (chat_id is not null and public.can_access_chat(chat_id))
      or (chat_id is null and order_id is not null and public.can_access_order(order_id))
    )
  );

drop policy if exists "Participants mark chat read" on public.chat_messages;
create policy "Participants mark chat read" on public.chat_messages
  for update to authenticated
  using (
    (chat_id is not null and public.can_access_chat(chat_id))
    or (chat_id is null and order_id is not null and public.can_access_order(order_id))
  )
  with check (
    (chat_id is not null and public.can_access_chat(chat_id))
    or (chat_id is null and order_id is not null and public.can_access_order(order_id))
  );

-- ---------------------------------------------------------------- 5. RPC Percakapan 3 Pihak & Identitas Lawan Bicara
create or replace function public._chat_row_json(p_chat public.chats, p_uid uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p_chat.id,
    'order_id', p_chat.order_id,
    'request_id', p_chat.request_id,
    'umkm_id', p_chat.umkm_id,
    'tx_code', p_chat.tx_code,
    'tx_type', p_chat.tx_type,
    'channel_type', p_chat.channel_type,
    'participant_one_id', p_chat.participant_one_id,
    'participant_two_id', p_chat.participant_two_id,
    'participant_one_role', p_chat.participant_one_role,
    'participant_two_role', p_chat.participant_two_role,
    'participant_one_name', case
      when p_chat.participant_one_role = 'umkm' then coalesce(nullif(u.nama_umkm, ''), nullif(p1.nama_lengkap, ''), 'Mitra UMKM')
      else coalesce(nullif(p1.nama_lengkap, ''), 'Pengguna')
    end,
    'participant_one_avatar', case
      when p_chat.participant_one_role = 'umkm' then coalesce(p1.avatar_url, u.foto_url)
      else p1.avatar_url
    end,
    'participant_two_name', case
      when p_chat.participant_two_role = 'umkm' then coalesce(nullif(u.nama_umkm, ''), nullif(p2.nama_lengkap, ''), 'Mitra UMKM')
      else coalesce(nullif(p2.nama_lengkap, ''), 'Pengguna')
    end,
    'participant_two_avatar', case
      when p_chat.participant_two_role = 'umkm' then coalesce(p2.avatar_url, u.foto_url)
      else p2.avatar_url
    end,
    'umkm_name', coalesce(u.nama_umkm, '-'),
    'umkm_foto_url', u.foto_url,
    'food_name', coalesce(o.nama_makanan, fr.nama_makanan, '-'),
    'tx_status', coalesce(o.status, fr.status, ''),
    'last_message', p_chat.last_message,
    'last_message_at', p_chat.last_message_at,
    'updated_at', p_chat.updated_at,
    'unread_count', (
      select count(*)::integer
      from public.chat_messages cm
      where cm.chat_id = p_chat.id
        and cm.dibaca = false
        and cm.pengirim_id <> p_uid
    )
  )
  from (select 1) dummy
  left join public.profiles p1 on p1.id = p_chat.participant_one_id
  left join public.profiles p2 on p2.id = p_chat.participant_two_id
  left join public.umkm u on u.id = p_chat.umkm_id
  left join public.orders o on o.id = p_chat.order_id
  left join public.food_requests fr on fr.id = p_chat.request_id;
$$;
revoke execute on function public._chat_row_json(public.chats, uuid) from public, anon, authenticated;

create or replace function public.get_or_create_chat(
  p_tx_code text,
  p_channel_type text default 'donor_umkm'
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_req public.food_requests;
  v_umkm public.umkm;
  v_chat public.chats;
  v_tx_type text;
  v_p1 uuid;
  v_p2 uuid;
  v_r1 text;
  v_r2 text;
  v_order_id uuid := null;
  v_req_id uuid := null;
  v_umkm_id uuid := null;
  v_ben_id uuid := null;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if p_channel_type not in ('donor_umkm', 'donor_beneficiary', 'umkm_beneficiary') then
    raise exception 'Tipe kanal chat tidak valid.';
  end if;

  -- Coba cocokkan sebagai `food_requests` (`REQ-...`) terlebih dahulu bila kode diawali REQ-
  if p_tx_code like 'REQ-%' then
    select * into v_req from public.food_requests where kode = p_tx_code;
    if not found then raise exception 'Permintaan makanan tidak ditemukan.'; end if;
    v_req_id := v_req.id;
    v_umkm_id := v_req.umkm_id;
    select * into v_umkm from public.umkm where id = v_req.umkm_id;
    if v_req.order_id is not null then
      select * into v_order from public.orders where id = v_req.order_id;
      v_order_id := v_order.id;
    end if;

    if p_channel_type = 'umkm_beneficiary' then
      if v_req.penerima_id <> v_uid and not public.is_umkm_owner(v_req.umkm_id) then
        raise exception 'Tidak memiliki akses ke percakapan permintaan ini.';
      end if;
      v_tx_type := 'request';
      v_p1 := v_req.penerima_id; v_r1 := 'penerima';
      v_p2 := v_umkm.owner_id; v_r2 := 'umkm';
    elsif p_channel_type = 'donor_beneficiary' then
      if v_order.id is null or v_order.donor_id is null then
        raise exception 'Permintaan ini belum terhubung dengan transaksi donatur.';
      end if;
      if v_order.donor_id <> v_uid and v_req.penerima_id <> v_uid then
        raise exception 'Tidak memiliki akses ke percakapan ini.';
      end if;
      v_tx_type := case when v_order.jenis = 'fidyah' then 'fidyah' else 'food' end;
      v_p1 := v_order.donor_id; v_r1 := 'donatur';
      v_p2 := v_req.penerima_id; v_r2 := 'penerima';
    else
      raise exception 'Kanal donor_umkm tidak berlaku untuk kode REQ-.';
    end if;

    select * into v_chat from public.chats
    where request_id = v_req_id and channel_type = p_channel_type
    limit 1;
  else
    select * into v_order from public.orders where kode = p_tx_code;
    if not found then raise exception 'Transaksi tidak ditemukan.'; end if;
    v_order_id := v_order.id;
    v_umkm_id := v_order.umkm_id;
    select * into v_umkm from public.umkm where id = v_order.umkm_id;
    v_tx_type := case when v_order.jenis = 'fidyah' then 'fidyah' else 'food' end;

    if p_channel_type = 'donor_umkm' then
      if v_order.donor_id <> v_uid and not public.is_umkm_owner(v_order.umkm_id) then
        raise exception 'Tidak memiliki akses ke percakapan transaksi ini.';
      end if;
      v_p1 := v_order.donor_id; v_r1 := 'donatur';
      v_p2 := v_umkm.owner_id; v_r2 := 'umkm';
      select * into v_chat from public.chats
      where order_id = v_order_id and request_id is null and channel_type = 'donor_umkm'
      limit 1;
    else
      -- donor_beneficiary atau umkm_beneficiary dari kode DON-/FID-
      select * into v_req from public.food_requests
      where order_id = v_order.id
      order by created_at desc
      limit 1;

      if v_req.id is not null then
        v_req_id := v_req.id;
      end if;

      v_ben_id := coalesce(v_req.penerima_id, v_order.penerima_id);
      if v_ben_id is null then
        raise exception 'Belum ada penerima manfaat yang terhubung pada transaksi ini.';
      end if;
      if p_channel_type = 'donor_beneficiary' then
        if v_order.donor_id <> v_uid and v_ben_id <> v_uid then
          raise exception 'Tidak memiliki akses ke percakapan donatur & penerima.';
        end if;
        v_p1 := v_order.donor_id; v_r1 := 'donatur';
        v_p2 := v_ben_id; v_r2 := 'penerima';
      else
        if not public.is_umkm_owner(v_order.umkm_id) and v_ben_id <> v_uid then
          raise exception 'Tidak memiliki akses ke percakapan UMKM & penerima.';
        end if;
        v_p1 := v_ben_id; v_r1 := 'penerima';
        v_p2 := v_umkm.owner_id; v_r2 := 'umkm';
      end if;

      if v_req_id is not null then
        select * into v_chat from public.chats
        where request_id = v_req_id and channel_type = p_channel_type
        limit 1;
      else
        select * into v_chat from public.chats
        where order_id = v_order_id and request_id is null and channel_type = p_channel_type
        limit 1;
      end if;
    end if;
  end if;

  if v_chat.id is null then
    if v_p2 is not null and v_p1 = v_p2 then
      raise exception 'Tidak dapat membuat percakapan dengan akun yang sama.';
    end if;
    insert into public.chats (
      order_id, request_id, umkm_id, tx_code, tx_type, channel_type,
      participant_one_id, participant_two_id,
      participant_one_role, participant_two_role
    ) values (
      v_order_id, v_req_id, v_umkm_id, p_tx_code, v_tx_type, p_channel_type,
      v_p1, v_p2, v_r1, v_r2
    ) returning * into v_chat;
  elsif v_chat.participant_two_id is null and v_p2 is not null then
    update public.chats
    set participant_two_id = v_p2, updated_at = now()
    where id = v_chat.id
    returning * into v_chat;
  end if;

  return public._chat_row_json(v_chat, v_uid);
end;
$$;
revoke execute on function public.get_or_create_chat(text, text) from public, anon;
grant execute on function public.get_or_create_chat(text, text) to authenticated;

create or replace function public.get_my_chat_threads()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    jsonb_agg(
      public._chat_row_json(c, auth.uid())
      order by coalesce(c.last_message_at, c.updated_at, c.created_at) desc
    ),
    '[]'::jsonb
  )
  from public.chats c
  where public.can_access_chat(c.id);
$$;
revoke execute on function public.get_my_chat_threads() from public, anon;
grant execute on function public.get_my_chat_threads() to authenticated;

create or replace function public.get_transaction_counterparts()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_orders jsonb;
  v_requests jsonb;
begin
  if v_uid is null then return '{"orders":{},"requests":{}}'::jsonb; end if;

  select coalesce(jsonb_object_agg(
    coalesce(o.kode, o.id::text),
    jsonb_build_object(
      'donor_id', o.donor_id,
      'donor_name', coalesce(nullif(pd.nama_lengkap, ''), nullif(o.nama_donatur, ''), 'Donatur'),
      'donor_avatar', pd.avatar_url,
      'umkm_owner_id', u.owner_id,
      'umkm_name', coalesce(u.nama_umkm, '-'),
      'umkm_avatar', coalesce(pu.avatar_url, u.foto_url),
      'beneficiary_id', coalesce(fr.penerima_id, o.penerima_id),
      'beneficiary_name', coalesce(nullif(pb.nama_lengkap, ''), nullif(fr.nama_penerima, '')),
      'beneficiary_avatar', pb.avatar_url
    )
  ), '{}'::jsonb) into v_orders
  from public.orders o
  left join public.umkm u on u.id = o.umkm_id
  left join public.profiles pd on pd.id = o.donor_id
  left join public.profiles pu on pu.id = u.owner_id
  left join lateral (
    select f.penerima_id, f.nama_penerima
    from public.food_requests f
    where f.order_id = o.id
    order by f.created_at desc
    limit 1
  ) fr on true
  left join public.profiles pb on pb.id = coalesce(fr.penerima_id, o.penerima_id)
  where public.can_access_order(o.id);

  select coalesce(jsonb_object_agg(
    fr.kode,
    jsonb_build_object(
      'order_code', o.kode,
      'donor_id', o.donor_id,
      'donor_name', coalesce(nullif(pd.nama_lengkap, ''), nullif(o.nama_donatur, ''), 'Donatur'),
      'donor_avatar', pd.avatar_url,
      'umkm_owner_id', u.owner_id,
      'umkm_name', coalesce(u.nama_umkm, '-'),
      'umkm_avatar', coalesce(pu.avatar_url, u.foto_url),
      'beneficiary_id', fr.penerima_id,
      'beneficiary_name', coalesce(nullif(pb.nama_lengkap, ''), nullif(fr.nama_penerima, ''), 'Penerima'),
      'beneficiary_avatar', pb.avatar_url
    )
  ), '{}'::jsonb) into v_requests
  from public.food_requests fr
  left join public.umkm u on u.id = fr.umkm_id
  left join public.orders o on o.id = fr.order_id
  left join public.profiles pd on pd.id = o.donor_id
  left join public.profiles pu on pu.id = u.owner_id
  left join public.profiles pb on pb.id = fr.penerima_id
  where fr.penerima_id = v_uid
     or public.is_umkm_owner(fr.umkm_id)
     or (o.id is not null and o.donor_id = v_uid);

  return jsonb_build_object('orders', v_orders, 'requests', v_requests);
end;
$$;
revoke execute on function public.get_transaction_counterparts() from public, anon;
grant execute on function public.get_transaction_counterparts() to authenticated;

create or replace function public.send_chat_message(
  p_chat_id uuid,
  p_isi text
) returns public.chat_messages
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_chat public.chats;
  v_role text;
  v_msg public.chat_messages;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  select * into v_chat from public.chats where id = p_chat_id;
  if not found then raise exception 'Percakapan tidak ditemukan.'; end if;
  if not public.can_access_chat(p_chat_id) then raise exception 'Tidak diizinkan mengirim pesan ke percakapan ini.'; end if;

  if v_chat.participant_one_id = v_uid then
    v_role := v_chat.participant_one_role;
  elsif v_chat.participant_two_id = v_uid then
    v_role := v_chat.participant_two_role;
  elsif v_chat.umkm_id is not null and public.is_umkm_owner(v_chat.umkm_id) then
    v_role := 'umkm';
  else
    raise exception 'Peran pengirim tidak valid.';
  end if;

  insert into public.chat_messages (
    chat_id, order_id, request_id, pengirim_id, peran_pengirim, isi
  ) values (
    v_chat.id, v_chat.order_id, v_chat.request_id, v_uid, v_role, trim(p_isi)
  ) returning * into v_msg;

  return v_msg;
end;
$$;
revoke execute on function public.send_chat_message(uuid, text) from public, anon;
grant execute on function public.send_chat_message(uuid, text) to authenticated;

create or replace function public.mark_chat_read(p_chat_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then return; end if;
  if not public.can_access_chat(p_chat_id) then raise exception 'Tidak diizinkan.'; end if;
  update public.chat_messages
  set dibaca = true
  where chat_id = p_chat_id
    and pengirim_id <> v_uid
    and dibaca = false;
end;
$$;
revoke execute on function public.mark_chat_read(uuid) from public, anon;
grant execute on function public.mark_chat_read(uuid) to authenticated;

-- ---------------------------------------------------------------- 6. Realtime Publication
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin alter publication supabase_realtime add table public.chats; exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.chat_messages; exception when duplicate_object then null; end;
  end if;
end $$;
