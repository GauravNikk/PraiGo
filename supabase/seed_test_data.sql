-- PRAiGO Test Data Dump (100 Auth Users + 100 Profiles + 100 Upcoming Hangouts)
-- Run this once in the Supabase SQL Editor AFTER running supabase/schema.sql.
--
-- Login credentials for ALL 100 seeded accounts:
--   Password:  1234  (requires min password length <= 4 in Supabase Auth settings,
--                     OR replace '1234' below with '123456' to keep Supabase's default 6)
--   Emails:    admin@test.in, gaurav@test.in, user@test.in, + 97 more @test.in accounts
--
-- Safe & idempotent: uses deterministic UUIDs + ON CONFLICT DO NOTHING.
-- Real users can still sign up normally via the app at any time.

create extension if not exists pgcrypto;

-- Ensure required tables, grants & avatars bucket exist (idempotent)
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
  on public.profiles for select using (true);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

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

grant usage on schema public to anon, authenticated;
grant select, insert, update on public.profiles to anon, authenticated;
grant select, insert, delete on public.hangouts to anon, authenticated;
grant select, insert, delete on public.hangout_attendees to anon, authenticated;

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do update set public = true;

do $$
declare
  -- Change to '123456' if keeping Supabase Auth minimum password length at 6
  v_password constant text := '123456';
  v_hash text := crypt(v_password, gen_salt('bf'));

  v_emails text[] := array[
    'admin@test.in', 'gaurav@test.in', 'user@test.in',
    'ananya@test.in', 'rohan@test.in', 'meera@test.in', 'kabir@test.in', 'tanya@test.in',
    'arjun@test.in', 'priya@test.in', 'dev@test.in', 'sara@test.in', 'nikhil@test.in',
    'riya@test.in', 'sid@test.in', 'isha@test.in', 'vihaan@test.in', 'diya@test.in',
    'aarav@test.in', 'kavya@test.in', 'reyansh@test.in', 'aditi@test.in', 'krishna@test.in',
    'nisha@test.in', 'yash@test.in', 'pooja@test.in', 'harsh@test.in', 'sneha@test.in',
    'kunal@test.in', 'simran@test.in', 'manav@test.in', 'tanvi@test.in', 'rahul@test.in',
    'shreya@test.in', 'varun@test.in', 'neha@test.in', 'sahil@test.in', 'palak@test.in',
    'akash@test.in', 'muskan@test.in', 'pranav@test.in', 'khushi@test.in', 'ritik@test.in',
    'payal@test.in', 'mohit@test.in', 'anjali@test.in', 'deepak@test.in', 'komal@test.in',
    'vivek@test.in', 'shruti@test.in', 'sumit@test.in', 'ritika@test.in', 'amit@test.in',
    'divya@test.in', 'sagar@test.in', 'megha@test.in', 'kartik@test.in', 'bhavna@test.in',
    'pankaj@test.in', 'sonal@test.in', 'naman@test.in', 'aisha@test.in', 'tushar@test.in',
    'preeti@test.in', 'rajat@test.in', 'kiran@test.in', 'saurabh@test.in', 'swati@test.in',
    'abhinav@test.in', 'sakshi@test.in', 'chirag@test.in', 'garima@test.in', 'mayank@test.in',
    'radhika@test.in', 'ayush@test.in', 'tarun@test.in', 'kashish@test.in', 'vikram@test.in',
    'naina@test.in', 'piyush@test.in', 'kriti@test.in', 'aditya@test.in', 'saloni@test.in',
    'rohit@test.in', 'prachi@test.in', 'aman@test.in', 'jyoti@test.in', 'vishal@test.in',
    'mahima@test.in', 'nitin@test.in', 'arpita@test.in', 'parth@test.in', 'urvashi@test.in',
    'dhruv@test.in', 'kanika@test.in', 'ashish@test.in', 'mitali@test.in', 'lokesh@test.in',
    'trisha@test.in', 'ravi@test.in'
  ];

  v_names text[] := array[
    'Admin User', 'Gaurav Shukla', 'Test User',
    'Ananya Sharma', 'Rohan Verma', 'Meera Nair', 'Kabir Mehta', 'Tanya Kapoor',
    'Arjun Rao', 'Priya Singh', 'Dev Patel', 'Sara Khan', 'Nikhil Joshi',
    'Riya Malhotra', 'Sid Kulkarni', 'Isha Bansal', 'Vihaan Gupta', 'Diya Menon',
    'Aarav Jain', 'Kavya Iyer', 'Reyansh Desai', 'Aditi Sinha', 'Krishna Pillai',
    'Nisha Yadav', 'Yash Tiwari', 'Pooja Mishra', 'Harsh Agarwal', 'Sneha Chatterjee',
    'Kunal Bhatia', 'Simran Kaur', 'Manav Saxena', 'Tanvi Gokhale', 'Rahul Pandey',
    'Shreya Dubey', 'Varun Chopra', 'Neha Reddy', 'Sahil Arora', 'Palak Sethi',
    'Akash Chauhan', 'Muskan Jain', 'Pranav Hegde', 'Khushi Tomar', 'Ritik Saini',
    'Payal Ghosh', 'Mohit Rajput', 'Anjali Tiwari', 'Deepak Kumar', 'Komal Sharma',
    'Vivek Mishra', 'Shruti Kulkarni', 'Sumit Verma', 'Ritika Bose', 'Amit Srivastava',
    'Divya Shetty', 'Sagar More', 'Megha Pawar', 'Kartikeya Rai', 'Bhavna Joshi',
    'Pankaj Rana', 'Sonal Dave', 'Naman Garg', 'Aisha Siddiqui', 'Tushar Kale',
    'Preeti Rawat', 'Rajat Malhotra', 'Kiran Deshmukh', 'Saurabh Tiwari', 'Swati Nair',
    'Abhinav Dutta', 'Sakshi Mittal', 'Chirag Solanki', 'Garima Verma', 'Mayank Gupta',
    'Radhika Menon', 'Ayush Jain', 'Tarun Kapoor', 'Kashish Arora', 'Vikram Rathore',
    'Naina Bansal', 'Piyush Sharma', 'Kriti Agarwal', 'Aditya Kulkarni', 'Saloni Mehta',
    'Rohit Chawla', 'Prachi Deshpande', 'Aman Verma', 'Jyoti Kumari', 'Vishal Singh',
    'Mahima Saxena', 'Nitin Joshi', 'Arpita Sen', 'Parth Trivedi', 'Urvashi Gill',
    'Dhruv Malhotra', 'Kanika Batra', 'Ashish Tiwari', 'Mitali Shah', 'Lokesh Yadav',
    'Trisha Banerjee', 'Ravi Kumar'
  ];

  v_categories text[] := array['chai', 'sports', 'study', 'walk', 'food'];
  v_places text[] := array[
    'Nescafe', 'Library Lawns', 'Basketball Court',
    'Main Canteen', 'Hostel 4 Common Room', 'SAC Steps'
  ];
  v_titles text[] := array[
    'Chai & gossip break at Nescafe',
    'Quick 3v3 pickup basketball',
    'Graphs & DP sprint before quiz',
    'Golden hour loop around main gate',
    'Late-evening Maggi & cold coffee',
    'Adrak chai before next lecture',
    'Badminton doubles warmup',
    'OS notes recap & doubt solve',
    'Quick sunset walk past lake',
    'Samosa & iced tea run',
    'Filter coffee catchup after lab',
    '5v5 futsal on turf court',
    'System design whiteboard jam',
    'Fresh air stroll after dinner',
    'Momos crawl near north gate',
    'Morning espresso & chill',
    'Table tennis knockout bracket',
    'DBMS viva prep together',
    'Evening walk & playlist swap',
    'Paneer roll run at canteen'
  ];

  i int;
  j int;
  v_uid uuid;
  v_hid uuid;
  v_email text;
  v_name text;
  v_avatar text;
  v_cat text;
  v_place text;
  v_title text;
  v_max int;
  v_extra int;
  v_guest_idx int;
  v_guest_id text;
  v_start timestamptz;
begin
  -- 1. Seed 100 Auth Users + Identities + Profiles
  for i in 1..100 loop
    v_email := v_emails[i];
    v_name := v_names[i];
    v_avatar := 'https://i.pravatar.cc/300?img=' || (((i - 1) % 70) + 1);
    v_uid := (
      substr(md5('praigo-user-' || i), 1, 8) || '-' ||
      substr(md5('praigo-user-' || i), 9, 4) || '-' ||
      '4' || substr(md5('praigo-user-' || i), 14, 3) || '-' ||
      'a' || substr(md5('praigo-user-' || i), 18, 3) || '-' ||
      substr(md5('praigo-user-' || i), 21, 12)
    )::uuid;

    insert into auth.users (
      instance_id,
      id,
      aud,
      role,
      email,
      encrypted_password,
      email_confirmed_at,
      raw_app_meta_data,
      raw_user_meta_data,
      created_at,
      updated_at,
      confirmation_token,
      email_change,
      email_change_token_new,
      recovery_token
    )
    values (
      '00000000-0000-0000-0000-000000000000',
      v_uid,
      'authenticated',
      'authenticated',
      v_email,
      v_hash,
      now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('name', v_name, 'avatar_url', v_avatar),
      now(),
      now(),
      '',
      '',
      '',
      ''
    )
    on conflict (id) do nothing;

    insert into auth.identities (
      id,
      user_id,
      identity_data,
      provider,
      provider_id,
      last_sign_in_at,
      created_at,
      updated_at
    )
    values (
      (
        substr(md5('praigo-ident-' || i), 1, 8) || '-' ||
        substr(md5('praigo-ident-' || i), 9, 4) || '-' ||
        '4' || substr(md5('praigo-ident-' || i), 14, 3) || '-' ||
        'a' || substr(md5('praigo-ident-' || i), 18, 3) || '-' ||
        substr(md5('praigo-ident-' || i), 21, 12)
      )::uuid,
      v_uid,
      jsonb_build_object('sub', v_uid::text, 'email', v_email, 'email_verified', true),
      'email',
      v_uid::text,
      now(),
      now(),
      now()
    )
    on conflict do nothing;

    insert into public.profiles (id, name, email, avatar_url)
    values (v_uid, v_name, v_email, v_avatar)
    on conflict (id) do update
      set name = excluded.name,
          avatar_url = excluded.avatar_url;
  end loop;

  -- 2. Seed 100 Upcoming Hangouts across the next ~5.5 hours
  for i in 1..100 loop
    v_hid := (
      substr(md5('praigo-hangout-' || i), 1, 8) || '-' ||
      substr(md5('praigo-hangout-' || i), 9, 4) || '-' ||
      '4' || substr(md5('praigo-hangout-' || i), 14, 3) || '-' ||
      'a' || substr(md5('praigo-hangout-' || i), 18, 3) || '-' ||
      substr(md5('praigo-hangout-' || i), 21, 12)
    )::uuid;

    v_uid := (
      substr(md5('praigo-user-' || i), 1, 8) || '-' ||
      substr(md5('praigo-user-' || i), 9, 4) || '-' ||
      '4' || substr(md5('praigo-user-' || i), 14, 3) || '-' ||
      'a' || substr(md5('praigo-user-' || i), 18, 3) || '-' ||
      substr(md5('praigo-user-' || i), 21, 12)
    )::uuid;

    v_cat := v_categories[((i - 1) % array_length(v_categories, 1)) + 1];
    v_place := v_places[((i - 1) % array_length(v_places, 1)) + 1];
    v_title := v_titles[((i - 1) % array_length(v_titles, 1)) + 1];
    v_max := 2 + ((i * 3) % 7); -- ranges 2..8
    v_start := now() + make_interval(mins => 10 + ((i - 1) * 3) % 315);

    insert into public.hangouts (
      id, title, place, category, start_time, max_people, host_id, host_name
    )
    values (
      v_hid, v_title, v_place, v_cat, v_start, v_max, v_uid::text, v_names[i]
    )
    on conflict (id) do nothing;

    -- Host auto-joined
    insert into public.hangout_attendees (hangout_id, user_id)
    values (v_hid, v_uid::text)
    on conflict do nothing;

    -- Add 0..(v_max - 1) extra attendees so feed has open, 1-spot-left, and full cards
    v_extra := (i % v_max);
    for j in 1..v_extra loop
      v_guest_idx := ((i + j * 7 - 1) % 100) + 1;
      v_guest_id := (
        substr(md5('praigo-user-' || v_guest_idx), 1, 8) || '-' ||
        substr(md5('praigo-user-' || v_guest_idx), 9, 4) || '-' ||
        '4' || substr(md5('praigo-user-' || v_guest_idx), 14, 3) || '-' ||
        'a' || substr(md5('praigo-user-' || v_guest_idx), 18, 3) || '-' ||
        substr(md5('praigo-user-' || v_guest_idx), 21, 12)
      );
      if v_guest_id <> v_uid::text then
        insert into public.hangout_attendees (hangout_id, user_id)
        values (v_hid, v_guest_id)
        on conflict do nothing;
      end if;
    end loop;
  end loop;
end $$;

-- Quick verification counts
select
  (select count(*) from auth.users where email like '%@test.in') as test_auth_users,
  (select count(*) from public.profiles where email like '%@test.in') as test_profiles,
  (select count(*) from public.hangouts) as total_hangouts,
  (select count(*) from public.hangout_attendees) as total_attendees;
