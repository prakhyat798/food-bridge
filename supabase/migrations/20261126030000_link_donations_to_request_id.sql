-- L-2: link a matched donation to the exact NGO request by ID instead of by
-- NGO name, so two NGOs with the same name never see each other's donations.
-- matched_ngo is kept for display only.

alter table public.donations
  add column if not exists matched_request_id text
    references public.ngo_requests(id) on delete set null;

create index if not exists donations_matched_request_id_idx
  on public.donations (matched_request_id);

-- Clients have no INSERT/UPDATE grant on this column, so only the trusted
-- matching function below can set it.

-- Backfill existing matches, but only where the name points to exactly one
-- matched/fulfilled request. Ambiguous rows are left empty rather than guessed.
with candidates as (
  select d.id as donation_id, min(r.id) as request_id, count(*) as n
  from public.donations d
  join public.ngo_requests r
    on r.ngo_name = d.matched_ngo
   and r.status in ('matched', 'fulfilled')
  where d.matched_ngo is not null
    and d.matched_request_id is null
  group by d.id
)
update public.donations d
   set matched_request_id = c.request_id
  from candidates c
 where d.id = c.donation_id
   and c.n = 1;

-- Same signature as before, so the app's call does not change.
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
