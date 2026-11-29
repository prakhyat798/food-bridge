-- Publish shared tables to Supabase Realtime so the app and website receive
-- changes instantly. The app's 30-second poll is only a fallback.
do $$
declare
  t text;
begin
  foreach t in array array['donations', 'ngo_requests', 'rider_jobs'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;
