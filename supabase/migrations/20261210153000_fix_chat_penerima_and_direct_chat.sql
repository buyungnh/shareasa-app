-- =============================================================================
-- Shareasa — Perbaikan Chat Penerima Manfaat & Dukungan Chat Langsung (Direct)
-- 1. Izinkan peran_pengirim 'penerima' dan 'admin' pada public.chat_messages.
-- 2. Dukung chat langsung (tx_type = 'direct', channel_type = 'direct') tanpa order/request wajib.
-- 3. Tambahkan participant_one_id & participant_two_id ke _chat_row_json.
-- 4. RPC get_chat_contacts() & get_or_create_direct_chat() untuk chat antar akun terdaftar.
-- 5. Perbarui send_chat_message() agar mengirim notifikasi ke lawan bicara.
-- =============================================================================

-- ---------------------------------------------------------------- 1. Perbaikan constraint chat_messages
alter table public.chat_messages drop constraint if exists chat_messages_peran_pengirim_check;
alter table public.chat_messages add constraint chat_messages_peran_pengirim_check
  check (peran_pengirim in ('donatur', 'umkm', 'penerima', 'admin'));

-- ---------------------------------------------------------------- 2. Dukungan direct chat pada chats
alter table public.chats drop constraint if exists chats_tx_type_check;
alter table public.chats add constraint chats_tx_type_check
  check (tx_type in ('food', 'fidyah', 'request', 'direct'));

alter table public.chats drop constraint if exists chats_tx_ref_check;
alter table public.chats add constraint chats_tx_ref_check
  check (order_id is not null or request_id is not null or tx_type = 'direct');

alter table public.chats drop constraint if exists chats_channel_type_check;
alter table public.chats add constraint chats_channel_type_check
  check (channel_type in ('donor_umkm', 'donor_beneficiary', 'umkm_beneficiary', 'direct'));

create unique index if not exists chats_direct_pair_uidx
  on public.chats (
    least(participant_one_id, participant_two_id),
    greatest(participant_one_id, participant_two_id)
  )
  where tx_type = 'direct' and participant_two_id is not null;

-- ---------------------------------------------------------------- 3. _chat_row_json dengan ID peserta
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

-- ---------------------------------------------------------------- 4. Daftar kontak pengguna terdaftar (hanya field publik aman)
create or replace function public.get_chat_contacts()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_result jsonb;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', row_data.id,
        'name', row_data.name,
        'role', row_data.role,
        'city', row_data.city,
        'avatar_url', row_data.avatar_url,
        'umkm_id', row_data.umkm_id,
        'umkm_name', row_data.umkm_name,
        'is_online', row_data.is_online,
        'last_active_at', row_data.last_active_at
      )
      order by row_data.is_online desc, row_data.has_umkm desc, row_data.created_at desc
    ),
    '[]'::jsonb
  ) into v_result
  from (
    select
      p.id,
      coalesce(nullif(p.nama_lengkap, ''), 'Pengguna Shareasa') as name,
      p.role,
      coalesce(p.kota, '') as city,
      case
        when p.role = 'umkm' then coalesce(p.avatar_url, u.foto_url)
        else p.avatar_url
      end as avatar_url,
      u.id as umkm_id,
      u.nama_umkm as umkm_name,
      coalesce(u.is_online, false) as is_online,
      u.terakhir_aktif as last_active_at,
      (u.id is not null) as has_umkm,
      p.created_at
    from public.profiles p
    left join lateral (
      select um.id, um.nama_umkm, um.foto_url, um.is_online, um.terakhir_aktif
      from public.umkm um
      where um.owner_id = p.id
      order by um.created_at asc
      limit 1
    ) u on true
    where p.role in ('donatur', 'umkm', 'penerima')
      and p.id <> v_uid
  ) row_data;

  return v_result;
end;
$$;
revoke execute on function public.get_chat_contacts() from public, anon;
grant execute on function public.get_chat_contacts() to authenticated;

-- ---------------------------------------------------------------- 5. Mulai / ambil ruang chat langsung antar akun terdaftar
create or replace function public.get_or_create_direct_chat(
  p_target_user_id uuid default null,
  p_umkm_id uuid default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_me public.profiles;
  v_target public.profiles;
  v_umkm public.umkm;
  v_target_uid uuid;
  v_umkm_id uuid := null;
  v_channel text;
  v_chat public.chats;
  v_code text;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;

  select * into v_me from public.profiles where id = v_uid;
  if not found then raise exception 'Profil pengguna tidak ditemukan.'; end if;

  if p_umkm_id is not null then
    select * into v_umkm from public.umkm where id = p_umkm_id;
    if not found then raise exception 'Mitra UMKM tidak ditemukan.'; end if;
    if v_umkm.owner_id is null then
      raise exception 'Mitra UMKM ini belum memiliki akun pemilik aktif untuk dihubungi lewat chat.';
    end if;
    v_target_uid := v_umkm.owner_id;
    v_umkm_id := v_umkm.id;
  elsif p_target_user_id is not null then
    v_target_uid := p_target_user_id;
    select * into v_umkm from public.umkm where owner_id = v_target_uid order by created_at asc limit 1;
    if found then v_umkm_id := v_umkm.id; end if;
  else
    raise exception 'Pilih pengguna atau mitra UMKM tujuan.';
  end if;

  if v_target_uid = v_uid then
    raise exception 'Tidak dapat mengirim chat ke akun sendiri.';
  end if;

  select * into v_target from public.profiles where id = v_target_uid;
  if not found then raise exception 'Akun tujuan tidak ditemukan.'; end if;

  if (v_me.role = 'donatur' and v_target.role = 'umkm') or (v_me.role = 'umkm' and v_target.role = 'donatur') then
    v_channel := 'donor_umkm';
  elsif (v_me.role = 'donatur' and v_target.role = 'penerima') or (v_me.role = 'penerima' and v_target.role = 'donatur') then
    v_channel := 'donor_beneficiary';
  elsif (v_me.role = 'umkm' and v_target.role = 'penerima') or (v_me.role = 'penerima' and v_target.role = 'umkm') then
    v_channel := 'umkm_beneficiary';
  else
    v_channel := 'direct';
  end if;

  select * into v_chat
  from public.chats
  where tx_type = 'direct'
    and (
      (participant_one_id = v_uid and participant_two_id = v_target_uid)
      or (participant_one_id = v_target_uid and participant_two_id = v_uid)
    )
  limit 1;

  if not found then
    v_code := 'DM-' || upper(substr(md5(least(v_uid::text, v_target_uid::text) || ':' || greatest(v_uid::text, v_target_uid::text)), 1, 8));
    begin
      insert into public.chats (
        umkm_id, tx_code, tx_type, channel_type,
        participant_one_id, participant_one_role,
        participant_two_id, participant_two_role
      ) values (
        v_umkm_id, v_code, 'direct', v_channel,
        v_uid, v_me.role,
        v_target_uid, v_target.role
      ) returning * into v_chat;
    exception when unique_violation then
      select * into v_chat
      from public.chats
      where tx_type = 'direct'
        and (
          (participant_one_id = v_uid and participant_two_id = v_target_uid)
          or (participant_one_id = v_target_uid and participant_two_id = v_uid)
        )
      limit 1;
    end;
  end if;

  return public._chat_row_json(v_chat, v_uid);
end;
$$;
revoke execute on function public.get_or_create_direct_chat(uuid, uuid) from public, anon;
grant execute on function public.get_or_create_direct_chat(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------- 6. send_chat_message dengan notifikasi ke penerima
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
  v_other_uid uuid;
  v_sender_name text;
begin
  if v_uid is null then raise exception 'Harus login.'; end if;
  if nullif(trim(coalesce(p_isi, '')), '') is null then
    raise exception 'Pesan tidak boleh kosong.';
  end if;

  select * into v_chat from public.chats where id = p_chat_id;
  if not found then raise exception 'Percakapan tidak ditemukan.'; end if;
  if not public.can_access_chat(p_chat_id) then
    raise exception 'Tidak diizinkan mengirim pesan ke percakapan ini.';
  end if;

  if v_chat.participant_one_id = v_uid then
    v_role := v_chat.participant_one_role;
    v_other_uid := v_chat.participant_two_id;
  elsif v_chat.participant_two_id = v_uid then
    v_role := v_chat.participant_two_role;
    v_other_uid := v_chat.participant_one_id;
  elsif v_chat.umkm_id is not null and public.is_umkm_owner(v_chat.umkm_id) then
    v_role := 'umkm';
    v_other_uid := v_chat.participant_one_id;
  else
    raise exception 'Peran pengirim tidak valid.';
  end if;

  if v_other_uid is null and v_chat.umkm_id is not null then
    select owner_id into v_other_uid from public.umkm where id = v_chat.umkm_id;
  end if;

  insert into public.chat_messages (
    chat_id,
    order_id,
    request_id,
    pengirim_id,
    peran_pengirim,
    isi
  ) values (
    v_chat.id,
    case when v_chat.channel_type = 'donor_umkm' then v_chat.order_id else null end,
    v_chat.request_id,
    v_uid,
    v_role,
    trim(p_isi)
  ) returning * into v_msg;

  if v_role = 'umkm' and v_chat.umkm_id is not null then
    select nullif(nama_umkm, '') into v_sender_name from public.umkm where id = v_chat.umkm_id;
  end if;
  if v_sender_name is null then
    select coalesce(nullif(nama_lengkap, ''), 'Pengguna Shareasa') into v_sender_name
    from public.profiles where id = v_uid;
  end if;

  if v_other_uid is not null and v_other_uid <> v_uid then
    perform public.notify(
      v_other_uid,
      'Chat',
      'Pesan Baru dari ' || coalesce(v_sender_name, 'Pengguna Shareasa'),
      left(trim(p_isi), 120),
      trim(p_isi),
      '/chat/' || v_chat.tx_code || '?channel=' || v_chat.channel_type
    );
  end if;

  return v_msg;
end;
$$;
revoke execute on function public.send_chat_message(uuid, text) from public, anon;
grant execute on function public.send_chat_message(uuid, text) to authenticated;

notify pgrst, 'reload schema';
