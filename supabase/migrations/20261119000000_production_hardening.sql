-- Production Hardening Migration for FoodBridge
-- 1. Enable pgcrypto for UUID generation
create extension if not exists pgcrypto;

-- 2. Profiles table linked to auth.users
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

-- Older FoodBridge projects already have profiles with only id and role.
alter table public.profiles
  add column if not exists email text,
  add column if not exists phone text,
  add column if not exists full_name text,
  add column if not exists organization_name text,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

alter table public.profiles enable row level security;

drop policy if exists "Profiles are viewable by authenticated users" on public.profiles;
create policy "Profiles are viewable by authenticated users"
  on public.profiles for select
  to authenticated
  using (true);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "Users can insert their own profile" on public.profiles;
create policy "Users can insert their own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

-- 3. Add user_id columns if not present
alter table public.donations
  add column if not exists user_id uuid references auth.users(id);

alter table public.ngo_requests
  add column if not exists user_id uuid references auth.users(id);

alter table public.rider_jobs
  add column if not exists assigned_rider_id uuid references auth.users(id);

-- 4. Secure RLS on donations
alter table public.donations enable row level security;

drop policy if exists "Public can read donations" on public.donations;
drop policy if exists "Public can create donations" on public.donations;
drop policy if exists "Authenticated users can read donations" on public.donations;
drop policy if exists "Authenticated users can create donations" on public.donations;
drop policy if exists "Users and riders can update donations" on public.donations;

-- Authenticated users can view donations
create policy "Authenticated users can read donations"
  on public.donations for select
  to authenticated
  using (true);

-- Authenticated users can create donations (bound to user_id when present)
create policy "Authenticated users can create donations"
  on public.donations for insert
  to authenticated
  with check (user_id is null or auth.uid() = user_id);

-- Donors or assigned system/riders can update donations
create policy "Users and riders can update donations"
  on public.donations for update
  to authenticated
  using (true)
  with check (true);

-- 5. Secure RLS on ngo_requests
alter table public.ngo_requests enable row level security;

drop policy if exists "Public can read NGO requests" on public.ngo_requests;
drop policy if exists "Public can create NGO requests" on public.ngo_requests;
drop policy if exists "Authenticated users can read NGO requests" on public.ngo_requests;
drop policy if exists "Authenticated users can create NGO requests" on public.ngo_requests;
drop policy if exists "Authenticated users can update NGO requests" on public.ngo_requests;

create policy "Authenticated users can read NGO requests"
  on public.ngo_requests for select
  to authenticated
  using (true);

create policy "Authenticated users can create NGO requests"
  on public.ngo_requests for insert
  to authenticated
  with check (user_id is null or auth.uid() = user_id);

create policy "Authenticated users can update NGO requests"
  on public.ngo_requests for update
  to authenticated
  using (user_id is null or auth.uid() = user_id)
  with check (user_id is null or auth.uid() = user_id);

-- 6. Secure RLS on rider_jobs
alter table public.rider_jobs enable row level security;

drop policy if exists "Public can read rider jobs" on public.rider_jobs;
drop policy if exists "Public can create rider jobs" on public.rider_jobs;
drop policy if exists "Public can update rider jobs" on public.rider_jobs;
drop policy if exists "Authenticated users can read rider jobs" on public.rider_jobs;
drop policy if exists "Authenticated users can create rider jobs" on public.rider_jobs;
drop policy if exists "Riders can update their jobs" on public.rider_jobs;

create policy "Authenticated users can read rider jobs"
  on public.rider_jobs for select
  to authenticated
  using (true);

create policy "Authenticated users can create rider jobs"
  on public.rider_jobs for insert
  to authenticated
  with check (true);

create policy "Riders can update their jobs"
  on public.rider_jobs for update
  to authenticated
  using (true)
  with check (true);

-- 7. Trigger to keep donation lifecycle synchronized with rider jobs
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

-- 8. Atomic procedure to match donation and create rider job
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
drop policy if exists "Donors create owned pending donations" on public.donations;
create policy "Donors create owned pending donations" on public.donations
  for insert to authenticated with check
  (user_id = auth.uid() and public.current_foodbridge_role() = 'donor' and status = 'pending' and matched_ngo is null);
-- No direct client update policy for donations; trusted RPC/trigger owns lifecycle changes.

drop policy if exists "Authenticated users can create NGO requests" on public.ngo_requests;
drop policy if exists "Authenticated users can update NGO requests" on public.ngo_requests;
drop policy if exists "NGOs create owned requests" on public.ngo_requests;
drop policy if exists "NGOs update owned requests" on public.ngo_requests;
create policy "NGOs create owned requests" on public.ngo_requests
  for insert to authenticated with check (user_id = auth.uid() and public.current_foodbridge_role() = 'ngo');
create policy "NGOs update owned requests" on public.ngo_requests
  for update to authenticated using (user_id = auth.uid() and public.current_foodbridge_role() = 'ngo')
  with check (user_id = auth.uid() and public.current_foodbridge_role() = 'ngo');

drop policy if exists "Authenticated users can create rider jobs" on public.rider_jobs;
drop policy if exists "Riders can update their jobs" on public.rider_jobs;
drop policy if exists "Riders update assigned jobs" on public.rider_jobs;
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
drop policy if exists "Users read their own profile" on public.profiles;
create policy "Users read their own profile" on public.profiles
  for select to authenticated using (id = auth.uid());
revoke update on public.profiles from authenticated;
