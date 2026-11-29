-- FoodBridge initial database schema.

create extension if not exists pgcrypto;

create table if not exists public.donations (
  id text primary key,
  food_name text not null,
  category text not null,
  quantity text not null,
  unit text not null,
  servings integer not null check (servings > 0),
  condition text not null,
  is_urgent boolean not null default false,
  posted_at timestamptz not null default now(),
  status text not null default 'pending' check (status in ('pending', 'matched', 'inTransit', 'delivered')),
  matched_ngo text,
  rider_id text,
  created_at timestamptz not null default now()
);

create table if not exists public.ngo_requests (
  id text primary key,
  ngo_name text not null,
  category text not null,
  people_count integer not null check (people_count > 0),
  required_by text not null,
  urgency text not null check (urgency in ('Low', 'Normal', 'High')),
  notes text,
  status text not null default 'open' check (status in ('open', 'matched', 'fulfilled')),
  distance double precision not null default 0,
  created_at timestamptz not null default now()
);

alter table public.donations enable row level security;
alter table public.ngo_requests enable row level security;

create policy "Public can read donations"
  on public.donations for select
  to anon, authenticated
  using (true);

create policy "Public can create donations"
  on public.donations for insert
  to anon, authenticated
  with check (true);

create policy "Public can read NGO requests"
  on public.ngo_requests for select
  to anon, authenticated
  using (true);

create policy "Public can create NGO requests"
  on public.ngo_requests for insert
  to anon, authenticated
  with check (true);

