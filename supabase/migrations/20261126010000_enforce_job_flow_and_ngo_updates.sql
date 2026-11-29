-- 1. Riders must move a delivery forward one step at a time.
-- 2. NGOs can edit and close their own requests.
--
-- Both rules apply only to direct client writes (database role "authenticated").
-- Trusted SECURITY DEFINER functions such as match_donation_request_and_create_job
-- run as the function owner and are not affected, nor is the SQL editor.
-- The trigger functions are SECURITY INVOKER on purpose: current_user must be
-- the caller's role for that check to work.

-- ---------------------------------------------------------------------------
-- 1. Rider job status flow
--    available -> accepted -> [going_to_pickup] -> at_pickup -> in_transit
--              -> at_dropoff -> delivered
-- ---------------------------------------------------------------------------
create or replace function public.enforce_rider_job_transition()
returns trigger language plpgsql security invoker set search_path = '' as $$
declare
  v_allowed text[];
begin
  if current_user <> 'authenticated' then
    return new;
  end if;

  if new.id is distinct from old.id
     or new.donation_id is distinct from old.donation_id then
    raise exception 'Rider jobs cannot be reassigned to another donation'
      using errcode = '42501';
  end if;

  -- Accepting: only an unassigned, available job; the caller becomes its rider.
  if old.status = 'available' then
    if new.status <> 'accepted' then
      raise exception 'An available job must be accepted first'
        using errcode = '42501';
    end if;
    if old.assigned_rider_id is not null then
      raise exception 'This job was already taken by another rider'
        using errcode = '42501';
    end if;
    new.assigned_rider_id := auth.uid();
    return new;
  end if;

  -- After acceptance, only the assigned rider may update, and only forward.
  if old.assigned_rider_id is distinct from auth.uid() then
    raise exception 'Only the assigned rider can update this job'
      using errcode = '42501';
  end if;
  if new.assigned_rider_id is distinct from old.assigned_rider_id then
    raise exception 'The assigned rider cannot be changed'
      using errcode = '42501';
  end if;
  if new.status = old.status then
    return new; -- no status change
  end if;

  v_allowed := case old.status
    when 'accepted'        then array['going_to_pickup', 'at_pickup']
    when 'going_to_pickup' then array['at_pickup']
    when 'at_pickup'       then array['in_transit']
    when 'in_transit'      then array['at_dropoff']
    when 'at_dropoff'      then array['delivered']
    else array[]::text[]   -- delivered is final
  end;

  if not (new.status = any (v_allowed)) then
    raise exception 'Invalid delivery step: % -> %', old.status, new.status
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists enforce_rider_job_transition on public.rider_jobs;
create trigger enforce_rider_job_transition
  before update on public.rider_jobs
  for each row
  execute function public.enforce_rider_job_transition();

-- ---------------------------------------------------------------------------
-- 2. NGO request updates
--    The "NGOs update owned requests" policy already exists, but NGOs were
--    never granted UPDATE on the table, so it had no effect. Grant only the
--    editable columns; id, user_id, ngo_name, distance and created_at stay
--    fixed (ngo_name is what matched donations point to).
-- ---------------------------------------------------------------------------
grant update (category, people_count, required_by, urgency, notes, status)
  on public.ngo_requests to authenticated;

create or replace function public.enforce_ngo_request_update()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  if current_user <> 'authenticated' then
    return new;
  end if;

  if old.status = 'fulfilled' then
    raise exception 'A fulfilled request can no longer be changed'
      using errcode = '42501';
  end if;

  -- Only the matching function may set "matched"; NGOs may close a request.
  if new.status is distinct from old.status
     and new.status <> 'fulfilled' then
    raise exception 'Requests can only be closed (fulfilled) by the NGO'
      using errcode = '42501';
  end if;

  -- Details are editable only while the request is still open.
  if old.status <> 'open' and (
       new.category     is distinct from old.category or
       new.people_count is distinct from old.people_count or
       new.required_by  is distinct from old.required_by or
       new.urgency      is distinct from old.urgency or
       new.notes        is distinct from old.notes) then
    raise exception 'Request details can only be edited while it is open'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists enforce_ngo_request_update on public.ngo_requests;
create trigger enforce_ngo_request_update
  before update on public.ngo_requests
  for each row
  execute function public.enforce_ngo_request_update();
