-- The existing FoodBridge database predates the shared Flutter/website schema.
-- PostgreSQL combines permissive RLS policies with OR, so retaining these
-- legacy rules would weaken or contradict the new role and ownership checks.
drop policy if exists donations_claim_verified_ngo on public.donations;
drop policy if exists donations_insert_owner on public.donations;
drop policy if exists donations_read_feed on public.donations;

drop policy if exists ngo_requests_insert_owner on public.ngo_requests;
drop policy if exists ngo_requests_read_open on public.ngo_requests;
drop policy if exists ngo_requests_update_owner on public.ngo_requests;

drop policy if exists profiles_insert_self on public.profiles;
drop policy if exists profiles_read_self on public.profiles;
drop policy if exists profiles_update_self on public.profiles;
drop policy if exists "Users can update their own profile" on public.profiles;

drop policy if exists rider_jobs_read_available on public.rider_jobs;
drop policy if exists rider_jobs_update_assigned on public.rider_jobs;
