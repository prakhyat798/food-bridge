-- Rider jobs are created when a donation is matched to an NGO.

create table if not exists public.rider_jobs (
  id text primary key,
  donation_id text not null references public.donations(id) on delete cascade,
  food_quantity text not null,
  ngo_name text not null,
  pickup_distance text not null default '0 km',
  drop_distance text not null default '0 km',
  est_time text not null default 'TBD',
  is_urgent boolean not null default false,
  status text not null default 'available' check (status in ('available', 'accepted', 'going_to_pickup', 'at_pickup', 'in_transit', 'at_dropoff', 'delivered')),
  created_at timestamptz not null default now()
);

alter table public.rider_jobs enable row level security;

create policy "Public can read rider jobs"
  on public.rider_jobs for select
  to anon, authenticated
  using (true);

create policy "Public can create rider jobs"
  on public.rider_jobs for insert
  to anon, authenticated
  with check (true);

create policy "Public can update rider jobs"
  on public.rider_jobs for update
  to anon, authenticated
  using (true)
  with check (true);
