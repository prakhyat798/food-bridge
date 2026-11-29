-- L-1: donors must not be able to set rider_id when posting a donation.
-- rider_id is filled in by the rider-job trigger once a rider accepts.
-- The app and website send rider_id = null explicitly, so the column grant is
-- kept and the rule requires the value to be null instead.
drop policy if exists "Donors create owned pending donations" on public.donations;
create policy "Donors create owned pending donations" on public.donations
  for insert to authenticated with check (
    user_id = auth.uid()
    and public.current_foodbridge_role() = 'donor'
    and status = 'pending'
    and matched_ngo is null
    and rider_id is null
  );
