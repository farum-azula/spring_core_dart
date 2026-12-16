-- Written by `dart run spring_boot_starter_supabase:migrations`
-- from the application's configuration: ai_sessions.
-- It writes a new file when the configuration asks for other SQL. Every
-- statement runs again without harm (if not exists, or replace, revoke
-- then grant), so the newest file is the whole state.
--
-- Security: every table has row-level security on and no policy, and only
-- service_role is granted it; anon, authenticated and public get nothing
-- (Supabase's default privileges grant new tables and functions to them,
-- so they are revoked by name). The application reaches these tables as
-- service_role through the REST API. The functions run as their caller
-- (security invoker), never as their owner, and touch only their own
-- table. The running application creates nothing here: no table, role,
-- grant, job or secret. No table has an identity column, so there is no
-- sequence to grant.

-- Spring AI's sessions (spring.ai.session.repository.supabase.enabled): a
-- row per session. attributes holds the metadata's values as text, for
-- findByMetadata through its GIN index.
create table if not exists public.ai_sessions (
  id text primary key,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone,
  metadata jsonb not null default '{}'::jsonb,
  attributes jsonb not null default '{}'::jsonb
);

create index if not exists ai_sessions_attributes_idx
  on public.ai_sessions using gin (attributes jsonb_path_ops);

create index if not exists ai_sessions_expires_at_idx
  on public.ai_sessions (expires_at)
  where expires_at is not null;

-- Row-level security on and no policy: through the REST API only
-- service_role (which bypasses it) reads and writes public.ai_sessions.
alter table public.ai_sessions enable row level security;
revoke all on table public.ai_sessions from public, anon, authenticated;
grant select, insert, update, delete on table public.ai_sessions to service_role;

-- The log of each session. The events of one append share a version, in
-- their order (position); the primary key lets one writer have a
-- version, so two appends never interleave. An event id is unique in all
-- logs. The events go with their session.
create table if not exists public.ai_session_events (
  session_id text not null,
  version integer not null,
  position integer not null,
  event_id text not null,
  event_type text not null,
  message_type text,
  message_content text,
  payload text not null,
  synthetic boolean not null default false,
  metadata jsonb not null default '{}'::jsonb,
  occurred_at timestamp with time zone not null,
  created_at timestamp with time zone not null default now(),
  constraint ai_session_events_version_key
    primary key (session_id, version, position),
  constraint ai_session_events_event_id_key unique (event_id),
  constraint ai_session_events_session_id_fkey foreign key (session_id)
    references public.ai_sessions (id) on delete cascade
);

-- Row-level security on and no policy: through the REST API only
-- service_role (which bypasses it) reads and writes public.ai_session_events.
alter table public.ai_session_events enable row level security;
revoke all on table public.ai_session_events from public, anon, authenticated;
grant select, insert, update, delete on table public.ai_session_events to service_role;

-- Deletes the expired sessions, their logs with them, on the schedule
-- 17 * * * * (spring.ai.session.repository.supabase.cleanup-cron): a job of
-- pg_cron in the database, made by this migration at deploy time, never
-- by the application. pg_cron is an extension of the project (Database,
-- Extensions); cron.schedule replaces the job of the same name.
create extension if not exists pg_cron;
select cron.schedule(
  'spring_ai_sessions_expired',
  '17 * * * *',
  $$delete from public.ai_sessions where expires_at < now()$$
);
