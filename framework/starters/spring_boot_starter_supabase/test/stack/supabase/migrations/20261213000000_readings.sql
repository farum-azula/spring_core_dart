-- The table of `Readings` (test/app/supabase_app.dart): the inserts of
-- @PostgrestInsert that skip or merge the rows already there
-- (stack_inserts_test.dart). The id comes from the source of the readings;
-- one sensor reads once at a time. A user reaches the rows of `user_id`:
-- an insert needs the policy of insert, a merge the one of update too.

create table public.readings (
  id text primary key,
  sensor text not null,
  value double precision not null,
  unit text not null default 'celsius',
  taken_at timestamptz not null,
  calibration jsonb,
  recorded_at timestamptz,
  user_id uuid not null default auth.uid(),
  unique (sensor, taken_at)
);

alter table public.readings enable row level security;

create policy stack_read_own_readings on public.readings
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy stack_insert_own_readings on public.readings
  for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy stack_update_own_readings on public.readings
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke all on public.readings from anon;
grant select, insert, update, delete on public.readings
  to authenticated, service_role;

-- The same readings, kept for good: a user inserts and reads them, and
-- nobody changes them (no policy of update), so a merge is refused.
create table public.archived_readings (
  id text primary key,
  sensor text not null,
  value double precision not null,
  unit text not null default 'celsius',
  taken_at timestamptz not null,
  user_id uuid not null default auth.uid()
);

alter table public.archived_readings enable row level security;

create policy stack_read_own_archived on public.archived_readings
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy stack_insert_own_archived on public.archived_readings
  for insert to authenticated
  with check (user_id = (select auth.uid()));

revoke all on public.archived_readings from anon;
grant select, insert, update, delete on public.archived_readings
  to authenticated, service_role;
