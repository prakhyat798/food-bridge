-- FoodBridge Database Schema (Production Hardened)
-- Run this in the Supabase SQL Editor to set up the database tables and policies.

create extension if not exists pgcrypto;

-- Profiles table
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  phone text,
  role text not null check (role in ('donor', 'ngo', 'rider')),
  full_name text,
  organization_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Donations table
create table if not exists public.donations (
  id text primary key default ('d_' || gen_random_uuid()::text),
  user_id uuid references auth.users(id),
  food_name text not null,
  category text not null,
  quantity text not null,
  unit text not null,
  servings integer not null check (servings > 0),
  condition text not null,
  is_urgent boolean not null default false,
  posted_at timestamptz not null default now(),
  status text not null default 'pending' check (status in ('pending', 'matched', 'inTransit', 'delivered')),
  matched_ngo text,
  rider_id text,
  created_at timestamptz not null default now()
);

-- NGO Requests table
create table if not exists public.ngo_requests (
  id text primary key default ('r_' || gen_random_uuid()::text),
  user_id uuid references auth.users(id),
  ngo_name text not null,
  category text not null,
  people_count integer not null check (people_count > 0),
  required_by text not null,
  urgency text not null check (urgency in ('Low', 'Normal', 'High')),
  notes text,
  status text not null default 'open' check (status in ('open', 'matched', 'fulfilled')),
  distance double precision not null default 0,
  created_at timestamptz not null default now()
);

-- Rider Jobs table
create table if not exists public.rider_jobs (
  id text primary key default ('j_' || gen_random_uuid()::text),
  donation_id text not null references public.donations(id) on delete cascade,
  assigned_rider_id uuid references auth.users(id),
  food_quantity text not null,
  ngo_name text not null,
  pickup_distance text not null default '0 km',
  drop_distance text not null default '0 km',
  est_time text not null default 'TBD',
  is_urgent boolean not null default false,
  status text not null default 'available' check (status in ('available', 'accepted', 'going_to_pickup', 'at_pickup', 'in_transit', 'at_dropoff', 'delivered')),
  created_at timestamptz not null default now()
);

-- Enable Row Level Security (RLS)
alter table public.profiles enable row level security;
alter table public.donations enable row level security;
alter table public.ngo_requests enable row level security;
alter table public.rider_jobs enable row level security;

-- Profiles Policies
create policy "Profiles are viewable by authenticated users"
  on public.profiles for select to authenticated using (true);

create policy "Users can update their own profile"
  on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

create policy "Users can insert their own profile"
  on public.profiles for insert to authenticated with check (auth.uid() = id);

-- Donations Policies
create policy "Authenticated users can read donations"
  on public.donations for select to authenticated using (true);

create policy "Authenticated users can create donations"
  on public.donations for insert to authenticated with check (user_id is null or auth.uid() = user_id);

create policy "Users and riders can update donations"
  on public.donations for update to authenticated using (true) with check (true);

-- NGO Requests Policies
create policy "Authenticated users can read NGO requests"
  on public.ngo_requests for select to authenticated using (true);

create policy "Authenticated users can create NGO requests"
  on public.ngo_requests for insert to authenticated with check (user_id is null or auth.uid() = user_id);

create policy "Authenticated users can update NGO requests"
  on public.ngo_requests for update to authenticated using (user_id is null or auth.uid() = user_id) with check (user_id is null or auth.uid() = user_id);

-- Rider Jobs Policies
create policy "Authenticated users can read rider jobs"
  on public.rider_jobs for select to authenticated using (true);

create policy "Authenticated users can create rider jobs"
  on public.rider_jobs for insert to authenticated with check (true);

create policy "Riders can update their jobs"
  on public.rider_jobs for update to authenticated using (true) with check (true);

-- Synchronize Donation status with Rider Job status
create or replace function public.handle_rider_job_status_change()
returns trigger language plpgsql security definer as $$
begin
  if new.status = 'delivered' and (old.status is null or old.status <> 'delivered') then
    update public.donations
      set status = 'delivered'
      where id = new.donation_id;
  elsif new.status in ('in_transit', 'at_pickup', 'going_to_pickup') and (old.status = 'available' or old.status is null) then
    update public.donations
      set status = 'inTransit'
      where id = new.donation_id;
  end if;
  return new;
end;
$$;

drop trigger if exists on_rider_job_status_change on public.rider_jobs;
create trigger on_rider_job_status_change
  after update on public.rider_jobs
  for each row
  execute function public.handle_rider_job_status_change();

-- Atomic procedure for matching
create or replace function public.match_donation_and_create_job(
  p_donation_id text,
  p_ngo_name text,
  p_food_quantity text,
  p_pickup_distance text default 'TBD',
  p_drop_distance text default 'TBD',
  p_est_time text default 'TBD',
  p_is_urgent boolean default false
) returns text language plpgsql security definer as $$
declare
  v_job_id text := 'j_' || gen_random_uuid()::text;
begin
  update public.donations
    set status = 'matched',
        matched_ngo = p_ngo_name
    where id = p_donation_id;

  insert into public.rider_jobs (
    id, donation_id, food_quantity, ngo_name, pickup_distance, drop_distance, est_time, is_urgent, status
  ) values (
    v_job_id, p_donation_id, p_food_quantity, p_ngo_name, p_pickup_distance, p_drop_distance, p_est_time, p_is_urgent, 'available'
  );

  return v_job_id;
end;
$$;
-- Replace the permissive policies above with ownership and role checks.
create or replace function public.current_foodbridge_role()
returns text language sql stable security definer set search_path = '' as $$
  select role from public.profiles where id = auth.uid()
$$;
revoke all on function public.current_foodbridge_role() from public, anon;
grant execute on function public.current_foodbridge_role() to authenticated;

drop policy if exists "Authenticated users can create donations" on public.donations;
drop policy if exists "Users and riders can update donations" on public.donations;
create policy "Donors create owned pending donations" on public.donations
  for insert to authenticated with check
  (user_id = auth.uid() and public.current_foodbridge_role() = 'donor' and status = 'pending' and matched_ngo is null);
-- No direct client update policy for donations; trusted RPC/trigger owns lifecycle changes.

drop policy if exists "Authenticated users can create NGO requests" on public.ngo_requests;
drop policy if exists "Authenticated users can update NGO requests" on public.ngo_requests;
create policy "NGOs create owned requests" on public.ngo_requests
  for insert to authenticated with check (user_id = auth.uid() and public.current_foodbridge_role() = 'ngo');
create policy "NGOs update owned requests" on public.ngo_requests
  for update to authenticated using (user_id = auth.uid() and public.current_foodbridge_role() = 'ngo')
  with check (user_id = auth.uid() and public.current_foodbridge_role() = 'ngo');

drop policy if exists "Authenticated users can create rider jobs" on public.rider_jobs;
drop policy if exists "Riders can update their jobs" on public.rider_jobs;
create policy "Riders update assigned jobs" on public.rider_jobs
  for update to authenticated using (public.current_foodbridge_role() = 'rider' and (assigned_rider_id is null or assigned_rider_id = auth.uid()))
  with check (public.current_foodbridge_role() = 'rider' and assigned_rider_id = auth.uid());

revoke all on public.profiles, public.donations, public.ngo_requests, public.rider_jobs from anon, authenticated;
grant select on public.profiles, public.donations, public.ngo_requests, public.rider_jobs to authenticated;
grant insert (id, role, email, phone, full_name, organization_name) on public.profiles to authenticated;
grant insert (id, user_id, food_name, category, quantity, unit, servings, condition, is_urgent, posted_at, status, matched_ngo, rider_id) on public.donations to authenticated;
grant insert (id, user_id, ngo_name, category, people_count, required_by, urgency, notes, status, distance) on public.ngo_requests to authenticated;
grant update (assigned_rider_id, status) on public.rider_jobs to authenticated;

-- Only the donor who owns a pending donation can request a match.
create or replace function public.match_donation_and_create_job(
  p_donation_id text, p_ngo_name text, p_food_quantity text,
  p_pickup_distance text default 'TBD', p_drop_distance text default 'TBD',
  p_est_time text default 'TBD', p_is_urgent boolean default false
) returns text language plpgsql security definer set search_path = '' as $$
declare
  v_job_id text := 'j_' || gen_random_uuid()::text;
begin
  if auth.uid() is null or public.current_foodbridge_role() <> 'donor' then
    raise exception 'Only signed-in donors may match donations';
  end if;
  if not exists (select 1 from public.ngo_requests
      where ngo_name = p_ngo_name and status = 'open') then
    raise exception 'Selected NGO has no open request';
  end if;
  update public.donations
    set status = 'matched', matched_ngo = p_ngo_name
    where id = p_donation_id and user_id = auth.uid() and status = 'pending';
  if not found then
    raise exception 'Donation is unavailable or not owned by caller';
  end if;
  insert into public.rider_jobs
    (id, donation_id, food_quantity, ngo_name, pickup_distance,
     drop_distance, est_time, is_urgent, status)
  values (v_job_id, p_donation_id, p_food_quantity, p_ngo_name,
    p_pickup_distance, p_drop_distance, p_est_time, p_is_urgent, 'available');
  return v_job_id;
end;
$$;
revoke all on function public.match_donation_and_create_job(text,text,text,text,text,text,boolean) from public, anon;
grant execute on function public.match_donation_and_create_job(text,text,text,text,text,text,boolean) to authenticated;

-- Keep profile roles private and immutable after signup.
drop policy if exists "Profiles are viewable by authenticated users" on public.profiles;
create policy "Users read their own profile" on public.profiles
  for select to authenticated using (id = auth.uid());
revoke update on public.profiles from authenticated;

-- Match the exact NGO request and keep donor tracking aligned with rider progress.

create or replace function public.handle_rider_job_status_change()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status is distinct from old.status then
    if new.status = 'delivered' then
      update public.donations
        set status = 'delivered',
            rider_id = new.assigned_rider_id::text
        where id = new.donation_id;
    elsif new.status in
      ('going_to_pickup', 'at_pickup', 'in_transit', 'at_dropoff') then
      update public.donations
        set status = 'inTransit',
            rider_id = new.assigned_rider_id::text
        where id = new.donation_id and status <> 'delivered';
    elsif new.status = 'accepted' then
      update public.donations
        set rider_id = new.assigned_rider_id::text
        where id = new.donation_id;
    end if;
  end if;
  return new;
end;
$$;

-- Retire the old name-based RPC without dropping an existing database object.
revoke all on function public.match_donation_and_create_job(
  text, text, text, text, text, text, boolean
) from public, anon, authenticated;

create or replace function public.match_donation_request_and_create_job(
  p_donation_id text,
  p_request_id text,
  p_food_quantity text,
  p_pickup_distance text default 'TBD',
  p_drop_distance text default 'TBD',
  p_est_time text default 'TBD',
  p_is_urgent boolean default false
) returns text language plpgsql security definer set search_path = '' as $$
declare
  v_job_id text := 'j_' || gen_random_uuid()::text;
  v_ngo_name text;
begin
  if auth.uid() is null or public.current_foodbridge_role() <> 'donor' then
    raise exception 'Only signed-in donors may match donations';
  end if;

  select ngo_name into v_ngo_name
    from public.ngo_requests
    where id = p_request_id and status = 'open'
    for update;
  if not found then
    raise exception 'Selected NGO request is no longer open';
  end if;

  update public.donations
    set status = 'matched', matched_ngo = v_ngo_name
    where id = p_donation_id and user_id = auth.uid() and status = 'pending';
  if not found then
    raise exception 'Donation is unavailable or not owned by caller';
  end if;

  update public.ngo_requests
    set status = 'matched'
    where id = p_request_id;

  insert into public.rider_jobs
    (id, donation_id, food_quantity, ngo_name, pickup_distance,
     drop_distance, est_time, is_urgent, status)
  values
    (v_job_id, p_donation_id, p_food_quantity, v_ngo_name,
     p_pickup_distance, p_drop_distance, p_est_time, p_is_urgent, 'available');

  return v_job_id;
end;
$$;

revoke all on function public.match_donation_request_and_create_job(
  text, text, text, text, text, text, boolean
) from public, anon;
grant execute on function public.match_donation_request_and_create_job(
  text, text, text, text, text, text, boolean
) to authenticated;

