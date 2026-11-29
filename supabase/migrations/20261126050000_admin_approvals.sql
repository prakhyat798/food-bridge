-- Admin approval screen: lets chosen accounts approve or revoke NGO and rider
-- accounts from the app and website instead of the Supabase dashboard.
--
-- Make yourself an admin once (SQL editor, as the project owner):
--   insert into public.foodbridge_admins (user_id)
--   select id from auth.users where email = 'you@example.com';
--
-- An admin is a normal FoodBridge account (any role) that is listed in
-- foodbridge_admins. Clients cannot read or change that table.

create table if not exists public.foodbridge_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.foodbridge_admins enable row level security;
revoke all on public.foodbridge_admins from anon, authenticated;
-- No policies on purpose: only the functions below (security definer) use it.

create or replace function public.is_foodbridge_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.foodbridge_admins where user_id = auth.uid()
  )
$$;
revoke all on function public.is_foodbridge_admin() from public, anon;
grant execute on function public.is_foodbridge_admin() to authenticated;

-- NGO and rider accounts with their approval state (donors never need it).
create or replace function public.admin_list_accounts()
returns table (
  id uuid,
  email text,
  full_name text,
  organization_name text,
  role text,
  verified boolean,
  created_at timestamptz
) language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_foodbridge_admin() then
    raise exception 'Only admins can list accounts' using errcode = '42501';
  end if;
  return query
    select p.id, p.email, p.full_name, p.organization_name, p.role,
           p.verified, p.created_at
      from public.profiles p
     where p.role in ('ngo', 'rider')
     order by p.verified, p.created_at desc;
end;
$$;
revoke all on function public.admin_list_accounts() from public, anon;
grant execute on function public.admin_list_accounts() to authenticated;

create or replace function public.admin_set_verified(
  p_user_id uuid,
  p_verified boolean
) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_foodbridge_admin() then
    raise exception 'Only admins can approve accounts' using errcode = '42501';
  end if;
  update public.profiles
     set verified = p_verified,
         updated_at = now()
   where id = p_user_id
     and role in ('ngo', 'rider');
  if not found then
    raise exception 'No NGO or rider account with that id' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.admin_set_verified(uuid, boolean) from public, anon;
grant execute on function public.admin_set_verified(uuid, boolean) to authenticated;
