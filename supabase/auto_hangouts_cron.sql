-- PRAiGO — Auto Main Admin Hangouts (Every 6 Hours via pg_cron)
-- Run this in Supabase SQL Editor after supabase/schema.sql.
-- Creates a reusable function + schedules it every 6 hours so the campus feed
-- always stays alive even if no students post.

-- Ensure required lifecycle columns exist even if schema.sql wasn't re-run yet
alter table public.hangouts add column if not exists duration_minutes int not null default 60;
alter table public.hangouts add column if not exists ended_at timestamptz;
alter table public.hangouts add column if not exists pending_request_ids jsonb not null default '[]'::jsonb;
alter table public.hangouts add column if not exists plans jsonb not null default '[]'::jsonb;
alter table public.hangouts add column if not exists latitude double precision;
alter table public.hangouts add column if not exists longitude double precision;

create or replace function public.seed_auto_main_admin_hangouts()
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  v_admin_id text;
  v_admin_name text;
  v_active_count int;
  v_to_create int;
  v_i int;
  v_idx int;
  v_hid uuid;

  v_titles text[] := array[
    'Drop-in filter coffee & chai break',
    'Casual UNO & Codenames meetup',
    'Open campus topic discussion',
    'Golden hour walk around main gate',
    'Quick Maggi & iced tea hangout',
    'Afternoon espresso & study sprint',
    'Table tennis & chill bracket',
    'Evening playlist swap at SAC Steps'
  ];
  v_categories text[] := array['chai', 'sports', 'study', 'walk', 'food', 'chai', 'sports', 'walk'];
  v_places text[] := array[
    'Nescafe', 'Hostel 4 Common Room', 'Library Lawns',
    'SAC Steps', 'Main Canteen', 'Library Lawns',
    'Basketball Court', 'SAC Steps'
  ];
  v_plan_titles text[] := array[
    'Chai / coffee round',
    'Quick icebreaker game',
    'Open topic discussion',
    'Snacks & cold drink run'
  ];
  v_plan_types text[] := array['chai', 'game', 'discussion', 'food'];
begin
  -- Find main admin profile (admin@test.in)
  select id::text, name into v_admin_id, v_admin_name
  from public.profiles
  where lower(email) = 'admin@test.in'
  limit 1;

  if v_admin_id is null then
    v_admin_id := 'praigo_main_admin';
    v_admin_name := 'PRAiGO Campus';
  end if;

  -- Only top up if fewer than 3 live/upcoming hangouts exist in the next 6 hours
  select count(*) into v_active_count
  from public.hangouts
  where ended_at is null
    and start_time >= now() - interval '5 minutes'
    and start_time <= now() + interval '6 hours';

  v_to_create := greatest(0, 3 - v_active_count);

  for v_i in 1..v_to_create loop
    v_idx := 1 + floor(random() * array_length(v_titles, 1))::int;
    v_hid := gen_random_uuid();

    insert into public.hangouts (
      id, title, place, category, start_time, duration_minutes,
      max_people, host_id, host_name, plans
    )
    values (
      v_hid,
      v_titles[v_idx],
      v_places[v_idx],
      v_categories[v_idx],
      now() + make_interval(mins => 20 + (v_i - 1) * 75 + floor(random() * 25)::int),
      60,
      4 + floor(random() * 5)::int,
      v_admin_id,
      v_admin_name,
      jsonb_build_array(
        jsonb_build_object(
          'id', 'p1_' || substr(v_hid::text, 1, 8),
          'title', v_plan_titles[1 + floor(random() * 2)::int],
          'type', v_plan_types[1 + floor(random() * 2)::int],
          'participantIds', jsonb_build_array(v_admin_id)
        ),
        jsonb_build_object(
          'id', 'p2_' || substr(v_hid::text, 1, 8),
          'title', v_plan_titles[3 + floor(random() * 2)::int],
          'type', v_plan_types[3 + floor(random() * 2)::int],
          'participantIds', jsonb_build_array(v_admin_id)
        )
      )
    );

    insert into public.hangout_attendees (hangout_id, user_id)
    values (v_hid, v_admin_id)
    on conflict do nothing;
  end loop;

  return v_to_create;
end;
$$;

-- Schedule via pg_cron every 6 hours (enable pg_cron in Dashboard > Database > Extensions if needed)
do $$
begin
  create extension if not exists pg_cron;
  perform cron.unschedule('praigo-auto-hangouts-6h')
  where exists (select 1 from cron.job where jobname = 'praigo-auto-hangouts-6h');

  perform cron.schedule(
    'praigo-auto-hangouts-6h',
    '0 */6 * * *',
    $job$select public.seed_auto_main_admin_hangouts();$job$
  );
exception
  when others then
    raise notice 'pg_cron not enabled yet (%). Enable it in Database > Extensions, then re-run the cron block.', sqlerrm;
end $$;

-- Run immediately so the feed has fresh Main Admin hangouts right now!
select public.seed_auto_main_admin_hangouts() as created_now;
