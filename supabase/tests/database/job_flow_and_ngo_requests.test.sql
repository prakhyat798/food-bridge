-- Database tests for the rider job flow and NGO request rules.
-- Run with a local Supabase stack:  supabase test db
-- Everything runs inside one transaction and is rolled back at the end.

begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(65);

-- ---------------------------------------------------------------------------
-- Helper: run one SQL statement as a signed-in app user.
-- ---------------------------------------------------------------------------
create function pg_temp.as_user(p_uid uuid, p_sql text) returns void
language plpgsql as $fn$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  set local role authenticated;
  execute p_sql;
  reset role;
end;
$fn$;

-- ---------------------------------------------------------------------------
-- Test data (inserted as the database owner, so no rules apply)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000d1', 'donor@test.local'),
  ('00000000-0000-0000-0000-0000000000a1', 'rider-a@test.local'),
  ('00000000-0000-0000-0000-0000000000b1', 'rider-b@test.local'),
  ('00000000-0000-0000-0000-0000000000e1', 'ngo-1@test.local'),
  ('00000000-0000-0000-0000-0000000000e2', 'ngo-2@test.local'),
  ('00000000-0000-0000-0000-0000000000e3', 'ngo-unverified@test.local'),
  ('00000000-0000-0000-0000-0000000000c1', 'rider-unverified@test.local'),
  ('00000000-0000-0000-0000-0000000000f1', 'no-profile@test.local'),
  ('00000000-0000-0000-0000-0000000000aa', 'admin@test.local'),
  ('00000000-0000-0000-0000-0000000000d2', 'donor-2@test.local');

insert into public.profiles (id, role, email, verified) values
  ('00000000-0000-0000-0000-0000000000d1', 'donor', 'donor@test.local',            false),
  ('00000000-0000-0000-0000-0000000000a1', 'rider', 'rider-a@test.local',          true),
  ('00000000-0000-0000-0000-0000000000b1', 'rider', 'rider-b@test.local',          true),
  ('00000000-0000-0000-0000-0000000000e1', 'ngo',   'ngo-1@test.local',            true),
  ('00000000-0000-0000-0000-0000000000e2', 'ngo',   'ngo-2@test.local',            true),
  ('00000000-0000-0000-0000-0000000000e3', 'ngo',   'ngo-unverified@test.local',   false),
  ('00000000-0000-0000-0000-0000000000c1', 'rider', 'rider-unverified@test.local', false),
  ('00000000-0000-0000-0000-0000000000aa', 'donor', 'admin@test.local',            false),
  ('00000000-0000-0000-0000-0000000000d2', 'donor', 'donor-2@test.local',          false);

insert into public.foodbridge_admins (user_id) values
  ('00000000-0000-0000-0000-0000000000aa');

-- Helper: how many accounts awaiting approval a user sees in the admin list.
create function pg_temp.admin_pending_count(p_uid uuid) returns int
language plpgsql as $fn$
declare
  n int;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.admin_list_accounts() where not verified;
  reset role;
  return n;
end;
$fn$;

insert into public.donations
  (id, user_id, food_name, category, quantity, unit, servings, condition, status)
values
  ('d_job',   '00000000-0000-0000-0000-0000000000d1', 'Rice', 'Cooked Meals', '5', 'kg', 20, 'Fresh', 'matched'),
  ('d_match', '00000000-0000-0000-0000-0000000000d1', 'Bread', 'Baked Goods', '2', 'boxes', 10, 'Fresh', 'pending'),
  ('d_unv',   '00000000-0000-0000-0000-0000000000d1', 'Soup',  'Cooked Meals', '4', 'kg', 16, 'Fresh', 'pending'),
  ('d_other', '00000000-0000-0000-0000-0000000000d2', 'Idli',  'Cooked Meals', '20', 'items', 20, 'Fresh', 'pending');

insert into public.rider_jobs (id, donation_id, food_quantity, ngo_name, status) values
  ('j_flow', 'd_job', '5 kg', 'Helping Hands', 'available'),
  ('j_unv',  'd_job', '5 kg', 'Helping Hands', 'available');

insert into public.ngo_requests
  (id, user_id, ngo_name, category, people_count, required_by, urgency, status)
values
  ('r_open',    '00000000-0000-0000-0000-0000000000e1', 'Helping Hands', 'Cooked Meals', 50, 'Today', 'Normal', 'open'),
  ('r_matched', '00000000-0000-0000-0000-0000000000e1', 'Helping Hands', 'Cooked Meals', 30, 'Today', 'Normal', 'matched'),
  ('r_rpc',     '00000000-0000-0000-0000-0000000000e1', 'Helping Hands', 'Baked Goods',  10, 'Today', 'Low',    'open'),
  -- A different NGO that happens to use the same name (L-2).
  ('r_same',    '00000000-0000-0000-0000-0000000000e2', 'Helping Hands', 'Baked Goods',  10, 'Today', 'Low',    'open'),
  -- Posted before the NGO lost (or never had) approval.
  ('r_unv',     '00000000-0000-0000-0000-0000000000e3', 'Unverified NGO', 'Cooked Meals', 20, 'Today', 'High',  'open');

-- ===========================================================================
-- Rider job flow
-- ===========================================================================

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'at_pickup' where id = 'j_flow'$q$)$$,
  '42501', null,
  'an available job cannot skip straight past "accepted"');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'accepted' where id = 'j_flow'$q$)$$,
  'rider A can accept an available job');

select is(
  (select assigned_rider_id from public.rider_jobs where id = 'j_flow'),
  '00000000-0000-0000-0000-0000000000a1'::uuid,
  'the database records rider A as the assigned rider');

-- Rider B cannot see the job for updating any more, so nothing changes.
select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1',
    $q$update public.rider_jobs set status = 'at_pickup' where id = 'j_flow'$q$)$$,
  'rider B''s update is silently ignored');
select is(
  (select status from public.rider_jobs where id = 'j_flow'), 'accepted',
  'rider B could not move rider A''s job');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'delivered' where id = 'j_flow'$q$)$$,
  '42501', null,
  'rider A cannot jump from accepted to delivered');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'in_transit' where id = 'j_flow'$q$)$$,
  '42501', null,
  'rider A cannot skip the pickup step');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs
         set assigned_rider_id = '00000000-0000-0000-0000-0000000000b1'
       where id = 'j_flow'$q$)$$,
  '42501', null,
  'rider A cannot hand the job to rider B');

-- Donors cannot update rider jobs at all.
select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1',
    $q$update public.rider_jobs set status = 'at_pickup' where id = 'j_flow'$q$)$$,
  'a donor''s update is silently ignored');
select is(
  (select status from public.rider_jobs where id = 'j_flow'), 'accepted',
  'the donor could not move the job');

-- The app skips going_to_pickup; that must stay allowed.
select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'at_pickup' where id = 'j_flow'$q$)$$,
  'accepted -> at_pickup is allowed');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'accepted' where id = 'j_flow'$q$)$$,
  '42501', null,
  'a job cannot go backwards');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'in_transit' where id = 'j_flow'$q$)$$,
  'at_pickup -> in_transit is allowed');

select is(
  (select status from public.donations where id = 'd_job'), 'inTransit',
  'the donation shows as in transit');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'at_dropoff' where id = 'j_flow'$q$)$$,
  'in_transit -> at_dropoff is allowed');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'delivered' where id = 'j_flow'$q$)$$,
  'at_dropoff -> delivered is allowed');

select is(
  (select status from public.donations where id = 'd_job'), 'delivered',
  'the donation shows as delivered');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1',
    $q$update public.rider_jobs set status = 'at_dropoff' where id = 'j_flow'$q$)$$,
  '42501', null,
  'delivered is final');

-- ===========================================================================
-- NGO request rules
-- ===========================================================================

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests
         set people_count = 80, urgency = 'High', notes = 'Veg only'
       where id = 'r_open'$q$)$$,
  'an NGO can edit its own open request');
select is(
  (select people_count from public.ngo_requests where id = 'r_open'), 80,
  'the edit was saved');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set ngo_name = 'Someone Else' where id = 'r_open'$q$)$$,
  '42501', null,
  'the NGO name cannot be changed');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set status = 'matched' where id = 'r_open'$q$)$$,
  '42501', null,
  'an NGO cannot mark its own request as matched');

-- Another NGO cannot touch it.
select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2',
    $q$update public.ngo_requests set status = 'fulfilled' where id = 'r_open'$q$)$$,
  'another NGO''s update is silently ignored');
select is(
  (select status from public.ngo_requests where id = 'r_open'), 'open',
  'another NGO could not close the request');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set people_count = 99 where id = 'r_matched'$q$)$$,
  '42501', null,
  'a matched request''s details are locked');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set status = 'fulfilled' where id = 'r_matched'$q$)$$,
  'a matched request can be marked fulfilled');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set status = 'fulfilled' where id = 'r_open'$q$)$$,
  'an open request can be marked fulfilled');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set status = 'open' where id = 'r_open'$q$)$$,
  '42501', null,
  'a fulfilled request cannot be reopened');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$update public.ngo_requests set notes = 'late edit' where id = 'r_open'$q$)$$,
  '42501', null,
  'a fulfilled request cannot be edited');

-- ===========================================================================
-- The matching function must still work with the new rules in place
-- ===========================================================================

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1',
    $q$select public.match_donation_request_and_create_job('d_match', 'r_rpc', '2 boxes')$q$)$$,
  'a donor can still match a donation to an open request');

select is(
  (select status from public.ngo_requests where id = 'r_rpc'), 'matched',
  'matching marks the request as matched');

select is(
  (select matched_request_id from public.donations where id = 'd_match'), 'r_rpc',
  'the donation is linked to the exact request by ID');

select is(
  (select status from public.ngo_requests where id = 'r_same'), 'open',
  'a same-named request from another NGO is untouched');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1',
    $q$insert into public.donations
         (id, user_id, food_name, category, quantity, unit, servings, condition, status, matched_request_id)
       values ('d_link', '00000000-0000-0000-0000-0000000000d1', 'Dal', 'Cooked Meals', '3', 'kg', 12, 'Fresh', 'pending', 'r_same')$q$)$$,
  '42501', null,
  'a donor cannot set the request link directly');

-- ===========================================================================
-- Donation insert rule (L-1)
-- ===========================================================================

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1',
    $q$insert into public.donations
         (id, user_id, food_name, category, quantity, unit, servings, condition, status, matched_ngo, rider_id)
       values ('d_ok', '00000000-0000-0000-0000-0000000000d1', 'Dal', 'Cooked Meals', '3', 'kg', 12, 'Fresh', 'pending', null, null)$q$)$$,
  'a donor can post a donation with an empty rider field');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1',
    $q$insert into public.donations
         (id, user_id, food_name, category, quantity, unit, servings, condition, status, rider_id)
       values ('d_bad', '00000000-0000-0000-0000-0000000000d1', 'Dal', 'Cooked Meals', '3', 'kg', 12, 'Fresh', 'pending',
               '00000000-0000-0000-0000-0000000000a1')$q$)$$,
  '42501', null,
  'a donor cannot pre-assign a rider when posting');

select is(
  (select count(*)::int from public.donations where id = 'd_bad'), 0,
  'the donation with a pre-set rider was not saved');

-- ===========================================================================
-- Verification (H-1)
-- ===========================================================================

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e3',
    $q$insert into public.ngo_requests
         (id, user_id, ngo_name, category, people_count, required_by, urgency, status)
       values ('r_new_unv', '00000000-0000-0000-0000-0000000000e3', 'Unverified NGO', 'Cooked Meals', 10, 'Today', 'Normal', 'open')$q$)$$,
  '42501', null,
  'an unverified NGO cannot post a request');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1',
    $q$update public.rider_jobs set status = 'accepted' where id = 'j_unv'$q$)$$,
  'an unverified rider''s accept is silently ignored');
select is(
  (select status from public.rider_jobs where id = 'j_unv'), 'available',
  'the job stays available for verified riders');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1',
    $q$select public.match_donation_request_and_create_job('d_unv', 'r_unv', '4 kg')$q$)$$,
  null, null,
  'a donor cannot match to a request from an unverified NGO');
select is(
  (select status from public.donations where id = 'd_unv'), 'pending',
  'the donation stays pending');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1',
    $q$insert into public.profiles (id, role, email, verified)
       values ('00000000-0000-0000-0000-0000000000f1', 'ngo', 'no-profile@test.local', true)$q$)$$,
  '42501', null,
  'a new user cannot mark themselves verified at signup');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e3',
    $q$update public.profiles set verified = true
       where id = '00000000-0000-0000-0000-0000000000e3'$q$)$$,
  '42501', null,
  'an unverified NGO cannot approve itself');

-- ===========================================================================
-- Admin approvals
-- ===========================================================================

select throws_ok(
  $$select pg_temp.admin_pending_count('00000000-0000-0000-0000-0000000000e1')$$,
  '42501', null,
  'a non-admin cannot list accounts');

select is(
  pg_temp.admin_pending_count('00000000-0000-0000-0000-0000000000aa'), 2,
  'the admin sees the 2 NGO/rider accounts awaiting approval (donors are not listed)');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e3',
    $q$select public.admin_set_verified('00000000-0000-0000-0000-0000000000e3', true)$q$)$$,
  '42501', null,
  'a non-admin cannot approve an account, not even their own');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000aa',
    $q$select public.admin_set_verified('00000000-0000-0000-0000-0000000000d1', true)$q$)$$,
  '22023', null,
  'donor accounts cannot be approved (they do not need it)');

select throws_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1',
    $q$select * from public.foodbridge_admins$q$)$$,
  '42501', null,
  'clients cannot read the admin list');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000aa',
    $q$select public.admin_set_verified('00000000-0000-0000-0000-0000000000c1', true)$q$)$$,
  'the admin can approve a rider');

select is(
  (select verified from public.profiles where id = '00000000-0000-0000-0000-0000000000c1'), true,
  'the rider is now verified');

select lives_ok(
  $$select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1',
    $q$update public.rider_jobs set status = 'accepted' where id = 'j_unv'$q$)$$,
  'the newly approved rider can accept a job');

select is(
  (select status from public.rider_jobs where id = 'j_unv'), 'accepted',
  'the job was accepted');

-- ===========================================================================
-- Read access (M-1). State at this point:
--   donations : d_job (delivered), d_match (matched to r_rpc), d_unv, d_ok,
--               d_other (pending, donor 2)
--   requests  : r_open, r_matched (fulfilled), r_rpc (matched), r_same (open,
--               verified NGO 2), r_unv (open, unverified NGO)
--   jobs      : j_flow (rider A, delivered), j_unv (rider C), one available
--               job created by matching d_match
-- ===========================================================================

create function pg_temp.count_as(p_uid uuid, p_sql text) returns int
language plpgsql as $fn$
declare
  n int;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  set local role authenticated;
  execute p_sql into n;
  reset role;
  return n;
end;
$fn$;

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000d2', 'select count(*)::int from public.donations'), 1,
  'a donor sees only their own donations');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000d2', 'select count(*)::int from public.ngo_requests'), 1,
  'a donor sees only open requests from verified NGOs');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000d2', 'select count(*)::int from public.rider_jobs'), 0,
  'a donor sees no rider jobs for other donors'' donations');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000d1', 'select count(*)::int from public.rider_jobs'), 3,
  'a donor sees the rider jobs for their own donations');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000e1', 'select count(*)::int from public.donations'), 4,
  'a verified NGO sees available donations plus donations matched to its requests');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000e3', 'select count(*)::int from public.donations'), 0,
  'an unverified NGO sees no donations');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000e1', 'select count(*)::int from public.ngo_requests'), 3,
  'an NGO sees only its own requests');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000e1', 'select count(*)::int from public.rider_jobs'), 1,
  'an NGO sees the rider job for donations matched to its requests');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000a1', 'select count(*)::int from public.rider_jobs'), 2,
  'a rider sees available jobs and their own jobs, not other riders'' jobs');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000b1', 'select count(*)::int from public.rider_jobs'), 1,
  'another rider sees only the available job');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000a1', 'select count(*)::int from public.donations'), 1,
  'a rider sees only the donations behind their own jobs');

select is(
  pg_temp.count_as('00000000-0000-0000-0000-0000000000a1', 'select count(*)::int from public.ngo_requests'), 0,
  'a rider sees no NGO requests');

select * from finish();
rollback;
