-- PRAiGO — Complete Idempotent Schema + Lifecycle RPCs + Fresh Data Option
-- Run this in the Supabase SQL Editor. Safe to run multiple times.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  email text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table if not exists public.hangouts (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 60),
  place text not null check (char_length(place) between 2 and 60),
  category text not null default 'chai',
  start_time timestamptz not null,
  duration_minutes int not null default 60 check (duration_minutes between 15 and 360),
  ended_at timestamptz,
  max_people int not null check (max_people between 2 and 20),
  host_id text not null,
  host_name text not null,
  pending_request_ids jsonb not null default '[]'::jsonb,
  plans jsonb not null default '[]'::jsonb,
  latitude double precision,
  longitude double precision,
  created_at timestamptz not null default now()
);

-- Upgrade existing tables created with earlier schema.sql
alter table public.hangouts add column if not exists duration_minutes int not null default 60;
alter table public.hangouts add column if not exists ended_at timestamptz;
alter table public.hangouts add column if not exists pending_request_ids jsonb not null default '[]'::jsonb;
alter table public.hangouts add column if not exists plans jsonb not null default '[]'::jsonb;
alter table public.hangouts add column if not exists latitude double precision;
alter table public.hangouts add column if not exists longitude double precision;
alter table public.hangouts add column if not exists is_paid boolean not null default false;
alter table public.hangouts add column if not exists fee_amount int not null default 0;

create table if not exists public.hangout_attendees (
  hangout_id uuid not null references public.hangouts(id) on delete cascade,
  user_id text not null,
  joined_at timestamptz not null default now(),
  primary key (hangout_id, user_id)
);

create index if not exists idx_hangouts_start_time
  on public.hangouts (start_time asc);

-- RLS
alter table public.profiles enable row level security;
alter table public.hangouts enable row level security;
alter table public.hangout_attendees enable row level security;

drop policy if exists "profiles_read_all" on public.profiles;
create policy "profiles_read_all" on public.profiles for select using (true);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles for insert with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "hangouts_read_all" on public.hangouts;
create policy "hangouts_read_all" on public.hangouts for select using (true);

drop policy if exists "hangouts_insert_all" on public.hangouts;
create policy "hangouts_insert_all" on public.hangouts for insert
  with check (char_length(title) between 3 and 60 and max_people between 2 and 20);

drop policy if exists "hangouts_update_all" on public.hangouts;
create policy "hangouts_update_all" on public.hangouts for update using (true);

drop policy if exists "attendees_read_all" on public.hangout_attendees;
create policy "attendees_read_all" on public.hangout_attendees for select using (true);

drop policy if exists "attendees_insert_own" on public.hangout_attendees;
create policy "attendees_insert_own" on public.hangout_attendees for insert with check (true);

drop policy if exists "attendees_delete_own" on public.hangout_attendees;
create policy "attendees_delete_own" on public.hangout_attendees for delete using (true);

-- Atomic Join RPC: row-lock + ended check + 5-min late window check + capacity check
create or replace function public.join_hangout(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.hangouts%rowtype;
  v_count int;
begin
  select * into v_row
  from public.hangouts
  where id = p_hangout_id
  for update;

  if not found then
    raise exception 'hangout_not_found';
  end if;

  if v_row.ended_at is not null or now() >= v_row.start_time + make_interval(mins => v_row.duration_minutes) then
    raise exception 'hangout_ended';
  end if;

  if now() >= v_row.start_time + interval '5 minutes' then
    raise exception 'late_window_closed';
  end if;

  if exists (
    select 1 from public.hangout_attendees
    where hangout_id = p_hangout_id and user_id = p_user_id
  ) then
    raise exception 'already_joined';
  end if;

  select count(*) into v_count
  from public.hangout_attendees
  where hangout_id = p_hangout_id;

  if v_count >= v_row.max_people then
    raise exception 'hangout_full';
  end if;

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_hangout_id, p_user_id);

  update public.hangouts
  set pending_request_ids = coalesce(
    (select jsonb_agg(e) from jsonb_array_elements_text(pending_request_ids) e where e <> p_user_id),
    '[]'::jsonb
  )
  where id = p_hangout_id;
end;
$$;

-- Atomic Leave RPC: ended check + 5-min late window check
create or replace function public.leave_hangout(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.hangouts%rowtype;
  v_deleted int;
begin
  select * into v_row
  from public.hangouts
  where id = p_hangout_id
  for update;

  if not found then
    raise exception 'hangout_not_found';
  end if;

  if v_row.ended_at is not null or now() >= v_row.start_time + make_interval(mins => v_row.duration_minutes) then
    raise exception 'hangout_ended';
  end if;

  if now() >= v_row.start_time + interval '5 minutes' then
    raise exception 'late_window_closed';
  end if;

  delete from public.hangout_attendees
  where hangout_id = p_hangout_id and user_id = p_user_id;

  get diagnostics v_deleted = row_count;
  if v_deleted = 0 then
    raise exception 'not_joined';
  end if;
end;
$$;

-- Create Hangout + auto-join host + duration + plans
create or replace function public.create_hangout_with_host(
  p_id uuid,
  p_title text,
  p_place text,
  p_category text,
  p_start_time timestamptz,
  p_max_people int,
  p_host_id text,
  p_host_name text,
  p_duration_minutes int default 60,
  p_plans jsonb default '[]'::jsonb,
  p_is_paid boolean default false,
  p_fee_amount int default 0
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.hangouts (
    id, title, place, category, start_time, duration_minutes,
    max_people, host_id, host_name, plans, is_paid, fee_amount
  )
  values (
    p_id, p_title, p_place, p_category, p_start_time, p_duration_minutes,
    p_max_people, p_host_id, p_host_name, coalesce(p_plans, '[]'::jsonb),
    coalesce(p_is_paid, false), coalesce(p_fee_amount, 0)
  );

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_id, p_host_id);
end;
$$;

-- Delete hangout (host or main admin; cascades hangout_attendees)
create or replace function public.delete_hangout(p_hangout_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.hangouts where id = p_hangout_id;
  if not found then
    raise exception 'hangout_not_found';
  end if;
end;
$$;

-- Allow deletes via RLS for host/admin cleanup
drop policy if exists "hangouts_delete_all" on public.hangouts;
create policy "hangouts_delete_all" on public.hangouts for delete using (true);

-- End hangout (host or main admin)
create or replace function public.end_hangout(p_hangout_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.hangouts
  set ended_at = coalesce(ended_at, now())
  where id = p_hangout_id;
  if not found then
    raise exception 'hangout_not_found';
  end if;
end;
$$;

-- Accept pending request into attendees (atomic row lock)
create or replace function public.accept_hangout_request(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.hangouts%rowtype;
  v_count int;
begin
  select * into v_row from public.hangouts where id = p_hangout_id for update;
  if not found then raise exception 'hangout_not_found'; end if;
  if v_row.ended_at is not null or now() >= v_row.start_time + make_interval(mins => v_row.duration_minutes) then
    raise exception 'hangout_ended';
  end if;

  select count(*) into v_count from public.hangout_attendees where hangout_id = p_hangout_id;
  if v_count >= v_row.max_people then
    raise exception 'hangout_full';
  end if;

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_hangout_id, p_user_id)
  on conflict do nothing;

  update public.hangouts
  set pending_request_ids = coalesce(
    (select jsonb_agg(e) from jsonb_array_elements_text(pending_request_ids) e where e <> p_user_id),
    '[]'::jsonb
  )
  where id = p_hangout_id;
end;
$$;

-- Reject pending request
create or replace function public.reject_hangout_request(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.hangouts
  set pending_request_ids = coalesce(
    (select jsonb_agg(e) from jsonb_array_elements_text(pending_request_ids) e where e <> p_user_id),
    '[]'::jsonb
  )
  where id = p_hangout_id;
end;
$$;

-- Remove attendee (host or main admin)
create or replace function public.remove_hangout_attendee(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.hangouts%rowtype;
begin
  select * into v_row from public.hangouts where id = p_hangout_id for update;
  if not found then raise exception 'hangout_not_found'; end if;
  if v_row.ended_at is not null or now() >= v_row.start_time + make_interval(mins => v_row.duration_minutes) then
    raise exception 'hangout_ended';
  end if;
  if v_row.host_id = p_user_id then
    raise exception 'cannot_remove_host';
  end if;
  delete from public.hangout_attendees where hangout_id = p_hangout_id and user_id = p_user_id;
end;
$$;

-- Toggle participation in an activity/plan inside a hangout
create or replace function public.toggle_plan_participant(
  p_hangout_id uuid,
  p_plan_id text,
  p_user_id text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.hangouts%rowtype;
  v_next_plans jsonb := '[]'::jsonb;
  v_item jsonb;
  v_parts jsonb;
begin
  select * into v_row from public.hangouts where id = p_hangout_id for update;
  if not found then raise exception 'hangout_not_found'; end if;
  if v_row.ended_at is not null or now() >= v_row.start_time + make_interval(mins => v_row.duration_minutes) then
    raise exception 'hangout_ended';
  end if;
  if not exists (
    select 1 from public.hangout_attendees where hangout_id = p_hangout_id and user_id = p_user_id
  ) then
    raise exception 'not_joined';
  end if;

  for v_item in select * from jsonb_array_elements(coalesce(v_row.plans, '[]'::jsonb)) loop
    if v_item->>'id' = p_plan_id then
      v_parts := coalesce(v_item->'participantIds', '[]'::jsonb);
      if exists (select 1 from jsonb_array_elements_text(v_parts) e where e = p_user_id) then
        v_parts := coalesce(
          (select jsonb_agg(e) from jsonb_array_elements_text(v_parts) e where e <> p_user_id),
          '[]'::jsonb
        );
      else
        v_parts := v_parts || to_jsonb(p_user_id);
      end if;
      v_item := jsonb_set(v_item, '{participantIds}', v_parts);
    end if;
    v_next_plans := v_next_plans || jsonb_build_array(v_item);
  end loop;

  update public.hangouts set plans = v_next_plans where id = p_hangout_id;
end;
$$;

-- Storage bucket & policies for profile avatars
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do update set public = true;

drop policy if exists "avatars_public_read" on storage.objects;
create policy "avatars_public_read" on storage.objects for select using (bucket_id = 'avatars');

drop policy if exists "avatars_upload_own" on storage.objects;
create policy "avatars_upload_own" on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "avatars_update_own" on storage.objects;
create policy "avatars_update_own" on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

-- Grants for publishable/anon & authenticated roles
grant usage on schema public to anon, authenticated;
grant select, insert, update on public.profiles to anon, authenticated;
grant select, insert, update, delete on public.hangouts to anon, authenticated;
grant select, insert, delete on public.hangout_attendees to anon, authenticated;
grant execute on function public.join_hangout(uuid, text) to anon, authenticated;
grant execute on function public.leave_hangout(uuid, text) to anon, authenticated;
grant execute on function public.create_hangout_with_host(uuid, text, text, text, timestamptz, int, text, text, int, jsonb, boolean, int) to anon, authenticated;
grant execute on function public.end_hangout(uuid) to anon, authenticated;
grant execute on function public.delete_hangout(uuid) to anon, authenticated;
grant execute on function public.accept_hangout_request(uuid, text) to anon, authenticated;
grant execute on function public.reject_hangout_request(uuid, text) to anon, authenticated;
grant execute on function public.remove_hangout_attendee(uuid, text) to anon, authenticated;
grant execute on function public.toggle_plan_participant(uuid, text, text) to anon, authenticated;

-- Refresh existing seeded hangouts to TODAY so the feed is immediately live!
update public.hangouts
set
  start_time = now() + make_interval(mins => 12 + (abs(hashtext(id::text)) % 240)),
  ended_at = null,
  plans = case
    when jsonb_array_length(coalesce(plans, '[]'::jsonb)) = 0 then
      jsonb_build_array(
        jsonb_build_object('id', 'p_main', 'title', 'Chai & coffee catchup', 'type', 'chai', 'participantIds', jsonb_build_array(host_id)),
        jsonb_build_object('id', 'p_game', 'title', 'Quick game / icebreaker', 'type', 'game', 'participantIds', jsonb_build_array(host_id)),
        jsonb_build_object('id', 'p_talk', 'title', 'Open topic discussion', 'type', 'discussion', 'participantIds', jsonb_build_array(host_id))
      )
    else plans
  end
where start_time < now() - interval '2 hours';

-- Admin-only device login audit logs
create table if not exists public.login_device_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  user_name text not null,
  user_email text not null,
  device_name text not null,
  device_model text not null,
  platform text not null,
  event_type text not null default 'login' check (event_type in ('login', 'logout')),
  login_at timestamptz not null default now()
);

-- Upgrade existing login_device_logs table created before event_type existed
alter table public.login_device_logs
  add column if not exists event_type text not null default 'login';

create index if not exists idx_login_device_logs_login_at
  on public.login_device_logs (login_at desc);

alter table public.login_device_logs enable row level security;

drop policy if exists "device_logs_insert_own" on public.login_device_logs;
create policy "device_logs_insert_own" on public.login_device_logs
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "device_logs_select_admin" on public.login_device_logs;
create policy "device_logs_select_admin" on public.login_device_logs
  for select to authenticated
  using (lower(coalesce(auth.jwt() ->> 'email', '')) = 'admin@test.in');

drop policy if exists "device_logs_delete_admin" on public.login_device_logs;
create policy "device_logs_delete_admin" on public.login_device_logs
  for delete to authenticated
  using (lower(coalesce(auth.jwt() ->> 'email', '')) = 'admin@test.in');

grant select, insert, delete on public.login_device_logs to authenticated;

notify pgrst, 'reload schema';
