-- H-1: NGO and rider accounts must be approved by an admin before they can act.
--   * New column profiles.verified (default false).
--   * Clients can never set it: it is not in the profiles INSERT grant and
--     profiles has no client UPDATE grant. An admin sets it in the Supabase
--     dashboard (Table editor -> profiles) or the SQL editor.
--   * Unverified NGOs cannot post or change requests.
--   * Unverified riders cannot accept or move jobs.
--   * Donors can only match to requests owned by a verified NGO.
-- Donors do not need verification.

alter table public.profiles
  add column if not exists verified boolean not null default false;

create or replace function public.current_foodbridge_verified()
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select verified from public.profiles where id = auth.uid()),
    false)
$$;
revoke all on function public.current_foodbridge_verified() from public, anon;
grant execute on function public.current_foodbridge_verified() to authenticated;

-- NGO requests -------------------------------------------------------------
drop policy if exists "NGOs create owned requests" on public.ngo_requests;
create policy "NGOs create owned requests" on public.ngo_requests
  for insert to authenticated with check (
    user_id = auth.uid()
    and public.current_foodbridge_role() = 'ngo'
    and public.current_foodbridge_verified()
  );

drop policy if exists "NGOs update owned requests" on public.ngo_requests;
create policy "NGOs update owned requests" on public.ngo_requests
  for update to authenticated
  using (
    user_id = auth.uid()
    and public.current_foodbridge_role() = 'ngo'
    and public.current_foodbridge_verified()
  )
  with check (
    user_id = auth.uid()
    and public.current_foodbridge_role() = 'ngo'
    and public.current_foodbridge_verified()
  );

-- Rider jobs ---------------------------------------------------------------
drop policy if exists "Riders update assigned jobs" on public.rider_jobs;
create policy "Riders update assigned jobs" on public.rider_jobs
  for update to authenticated
  using (
    public.current_foodbridge_role() = 'rider'
    and public.current_foodbridge_verified()
    and (assigned_rider_id is null or assigned_rider_id = auth.uid())
  )
  with check (
    public.current_foodbridge_role() = 'rider'
    and public.current_foodbridge_verified()
    and assigned_rider_id = auth.uid()
  );

-- Matching: only to an open request owned by a verified NGO ------------------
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

  select r.ngo_name into v_ngo_name
    from public.ngo_requests r
    join public.profiles p on p.id = r.user_id
    where r.id = p_request_id
      and r.status = 'open'
      and p.role = 'ngo'
      and p.verified
    for update of r;
  if not found then
    raise exception 'Selected NGO request is no longer open or the NGO is not verified';
  end if;

  update public.donations
    set status = 'matched',
        matched_ngo = v_ngo_name,
        matched_request_id = p_request_id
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

-- To approve an account (run in the SQL editor as the project owner):
--   update public.profiles set verified = true where email = 'ngo@example.org';
