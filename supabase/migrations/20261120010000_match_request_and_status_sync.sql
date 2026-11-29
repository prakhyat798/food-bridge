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
