-- M-1: limit who can read donations, NGO requests and rider jobs.
-- Before this, every signed-in user could read every row of all three tables.
-- Each role now sees only what its screens use:
--
--   Donor : own donations; open requests from VERIFIED NGOs (to match);
--           rider jobs for own donations (tracking).
--   NGO   : own requests; donations matched to own requests; rider jobs for
--           those donations; and, if verified, pending unmatched donations
--           (the "available surplus" list).
--   Rider : available unassigned jobs plus own jobs; donations behind own jobs
--           (for meals-rescued stats). No NGO requests.
--
-- Realtime (postgres_changes) applies the same rules, so live updates only
-- deliver rows the user may see. Trusted SECURITY DEFINER functions (matching,
-- status triggers, admin tools) are unaffected.

-- Helper checks. SECURITY DEFINER so policies on one table can look at another
-- table without recursive policy evaluation.
create or replace function public.owns_donation(p_donation_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.donations
     where id = p_donation_id and user_id = auth.uid())
$$;

create or replace function public.owns_ngo_request(p_request_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.ngo_requests
     where id = p_request_id and user_id = auth.uid())
$$;

create or replace function public.is_verified_ngo(p_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
     where id = p_user_id and role = 'ngo' and verified)
$$;

create or replace function public.is_my_rider_job_donation(p_donation_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.rider_jobs
     where donation_id = p_donation_id and assigned_rider_id = auth.uid())
$$;

create or replace function public.is_donation_for_my_request(p_donation_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
      from public.donations d
      join public.ngo_requests r on r.id = d.matched_request_id
     where d.id = p_donation_id and r.user_id = auth.uid())
$$;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.owns_donation(text)',
    'public.owns_ngo_request(text)',
    'public.is_verified_ngo(uuid)',
    'public.is_my_rider_job_donation(text)',
    'public.is_donation_for_my_request(text)'
  ] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;

-- Remove the old "everyone can read everything" policies.
drop policy if exists "Public can read donations" on public.donations;
drop policy if exists "Authenticated users can read donations" on public.donations;
drop policy if exists "Public can read NGO requests" on public.ngo_requests;
drop policy if exists "Authenticated users can read NGO requests" on public.ngo_requests;
drop policy if exists "Public can read rider jobs" on public.rider_jobs;
drop policy if exists "Authenticated users can read rider jobs" on public.rider_jobs;

-- Donations ----------------------------------------------------------------
drop policy if exists "Donors read own donations" on public.donations;
create policy "Donors read own donations" on public.donations
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "Verified NGOs read available donations" on public.donations;
create policy "Verified NGOs read available donations" on public.donations
  for select to authenticated
  using (
    status = 'pending'
    and matched_ngo is null
    and public.current_foodbridge_role() = 'ngo'
    and public.current_foodbridge_verified()
  );

drop policy if exists "NGOs read donations matched to their requests" on public.donations;
create policy "NGOs read donations matched to their requests" on public.donations
  for select to authenticated
  using (
    matched_request_id is not null
    and public.owns_ngo_request(matched_request_id)
  );

drop policy if exists "Riders read donations for their jobs" on public.donations;
create policy "Riders read donations for their jobs" on public.donations
  for select to authenticated
  using (
    public.current_foodbridge_role() = 'rider'
    and public.is_my_rider_job_donation(id)
  );

-- NGO requests -------------------------------------------------------------
drop policy if exists "NGOs read own requests" on public.ngo_requests;
create policy "NGOs read own requests" on public.ngo_requests
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "Donors read open requests from verified NGOs" on public.ngo_requests;
create policy "Donors read open requests from verified NGOs" on public.ngo_requests
  for select to authenticated
  using (
    status = 'open'
    and public.current_foodbridge_role() = 'donor'
    and public.is_verified_ngo(user_id)
  );

-- Rider jobs ---------------------------------------------------------------
drop policy if exists "Riders read available and own jobs" on public.rider_jobs;
create policy "Riders read available and own jobs" on public.rider_jobs
  for select to authenticated
  using (
    public.current_foodbridge_role() = 'rider'
    and (
      (status = 'available' and assigned_rider_id is null)
      or assigned_rider_id = auth.uid()
    )
  );

drop policy if exists "Donors read jobs for their donations" on public.rider_jobs;
create policy "Donors read jobs for their donations" on public.rider_jobs
  for select to authenticated
  using (public.owns_donation(donation_id));

drop policy if exists "NGOs read jobs for their requests" on public.rider_jobs;
create policy "NGOs read jobs for their requests" on public.rider_jobs
  for select to authenticated
  using (public.is_donation_for_my_request(donation_id));
