-- PRAiGO — Join a Hangout (Optional Supabase Schema)
-- Run this in the Supabase SQL Editor when enabling --dart-define=USE_SUPABASE=true.

create extension if not exists pgcrypto;

create table if not exists public.hangouts (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 60),
  place text not null check (char_length(place) between 2 and 60),
  category text not null default 'chai',
  start_time timestamptz not null,
  max_people int not null check (max_people between 2 and 20),
  host_id text not null,
  host_name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.hangout_attendees (
  hangout_id uuid not null references public.hangouts(id) on delete cascade,
  user_id text not null,
  joined_at timestamptz not null default now(),
  primary key (hangout_id, user_id)
);

create index if not exists idx_hangouts_start_time
  on public.hangouts (start_time asc);

-- Enable Row Level Security
alter table public.hangouts enable row level security;
alter table public.hangout_attendees enable row level security;

-- Read policies (public campus feed MVP)
drop policy if exists "hangouts_read_all" on public.hangouts;
create policy "hangouts_read_all"
  on public.hangouts for select
  using (true);

drop policy if exists "hangouts_insert_all" on public.hangouts;
create policy "hangouts_insert_all"
  on public.hangouts for insert
  with check (char_length(title) between 3 and 60 and max_people between 2 and 20);

drop policy if exists "attendees_read_all" on public.hangout_attendees;
create policy "attendees_read_all"
  on public.hangout_attendees for select
  using (true);

drop policy if exists "attendees_insert_own" on public.hangout_attendees;
create policy "attendees_insert_own"
  on public.hangout_attendees for insert
  with check (true);

drop policy if exists "attendees_delete_own" on public.hangout_attendees;
create policy "attendees_delete_own"
  on public.hangout_attendees for delete
  using (true);

-- Atomic Join RPC: locks the hangout row so capacity can never overflow
-- under concurrent joins for the last spot.
create or replace function public.join_hangout(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_max int;
  v_count int;
begin
  select max_people into v_max
  from public.hangouts
  where id = p_hangout_id
  for update;

  if not found then
    raise exception 'hangout_not_found';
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

  if v_count >= v_max then
    raise exception 'hangout_full';
  end if;

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_hangout_id, p_user_id);
end;
$$;

-- Atomic Leave RPC
create or replace function public.leave_hangout(p_hangout_id uuid, p_user_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_deleted int;
begin
  delete from public.hangout_attendees
  where hangout_id = p_hangout_id and user_id = p_user_id;

  get diagnostics v_deleted = row_count;

  if v_deleted = 0 then
    raise exception 'not_joined';
  end if;
end;
$$;

-- Optional: Create Hangout + auto-join host atomically
create or replace function public.create_hangout_with_host(
  p_id uuid,
  p_title text,
  p_place text,
  p_category text,
  p_start_time timestamptz,
  p_max_people int,
  p_host_id text,
  p_host_name text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.hangouts (id, title, place, category, start_time, max_people, host_id, host_name)
  values (p_id, p_title, p_place, p_category, p_start_time, p_max_people, p_host_id, p_host_name);

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_id, p_host_id);
end;
$$;

-- Explicit grants for Supabase publishable/anon & authenticated roles
grant usage on schema public to anon, authenticated;
grant select, insert, delete on public.hangouts to anon, authenticated;
grant select, insert, delete on public.hangout_attendees to anon, authenticated;
grant execute on function public.join_hangout(uuid, text) to anon, authenticated;
grant execute on function public.leave_hangout(uuid, text) to anon, authenticated;
grant execute on function public.create_hangout_with_host(uuid, text, text, text, timestamptz, int, text, text) to anon, authenticated;

-- User profiles (linked to Supabase Auth)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  email text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "profiles_read_all" on public.profiles;
create policy "profiles_read_all"
  on public.profiles for select
  using (true);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

grant select, insert, update on public.profiles to anon, authenticated;

-- Public avatars storage bucket
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do update set public = true;

drop policy if exists "avatars_public_read" on storage.objects;
create policy "avatars_public_read"
  on storage.objects for select
  using (bucket_id = 'avatars');

drop policy if exists "avatars_upload_own" on storage.objects;
create policy "avatars_upload_own"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "avatars_update_own" on storage.objects;
create policy "avatars_update_own"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

notify pgrst, 'reload schema';
