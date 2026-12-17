-- Written by `dart run spring_boot_starter_supabase:migrations`
-- from the application's configuration: lock_registry, ai_sessions, vector_store.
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

-- The locks of @Scheduled (spring.task.scheduling.lock.registry:
-- supabase): a row per lock, its holder and the end of its lease on the
-- clock of the database.
create table if not exists public.spring_lock (
  lock_key text primary key,
  holder text not null,
  expires_at timestamp with time zone not null
);

-- Row-level security on and no policy: through the REST API only
-- service_role (which bypasses it) reads and writes public.spring_lock.
alter table public.spring_lock enable row level security;
revoke all on table public.spring_lock from public, anon, authenticated;
grant select, insert, update, delete on table public.spring_lock to service_role;

-- Takes the lock of p_key for p_holder for p_lease seconds when it is
-- free, when its lease ran out or when p_holder has it already: one
-- statement, atomic however many servers call it at once. It runs as its
-- caller, with an empty search_path.
create or replace function public.spring_lock_acquire(
  p_key text,
  p_holder text,
  p_lease double precision
)
returns boolean
language sql
volatile
security invoker
set search_path = ''
as $$
  with taken as (
    insert into public.spring_lock as l (lock_key, holder, expires_at)
    values (p_key, p_holder, clock_timestamp() + make_interval(secs => p_lease))
    on conflict (lock_key) do update set
      holder = excluded.holder,
      expires_at = excluded.expires_at
    where l.holder = excluded.holder or l.expires_at <= clock_timestamp()
    returning 1
  )
  select exists (select 1 from taken)
$$;

revoke all on function public.spring_lock_acquire(text, text, double precision) from public, anon, authenticated;
grant execute on function public.spring_lock_acquire(text, text, double precision) to service_role;

-- Gives the lease of p_holder's lock on p_key p_lease seconds from now;
-- false when the lock is no longer p_holder's.
create or replace function public.spring_lock_renew(
  p_key text,
  p_holder text,
  p_lease double precision
)
returns boolean
language sql
volatile
security invoker
set search_path = ''
as $$
  with renewed as (
    update public.spring_lock
    set expires_at = clock_timestamp() + make_interval(secs => p_lease)
    where lock_key = p_key and holder = p_holder
    returning 1
  )
  select exists (select 1 from renewed)
$$;

revoke all on function public.spring_lock_renew(text, text, double precision) from public, anon, authenticated;
grant execute on function public.spring_lock_renew(text, text, double precision) to service_role;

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

-- The vector store (spring.ai.vectorstore.supabase.*): pgvector, in the
-- schema extensions.
create extension if not exists vector with schema extensions;

-- A row per document, its embedding of 3 values
-- (spring.ai.vectorstore.supabase.dimensions). Other dimensions need a
-- migration of their own (the column's type changes and the documents
-- are embedded again): this one leaves a table that is there as it is.
create table if not exists public.vector_store (
  id text primary key,
  content text not null,
  metadata jsonb not null default '{}'::jsonb,
  embedding extensions.vector(3) not null
);

-- The index of the cosine distance the search orders by.
create index if not exists vector_store_embedding_idx
  on public.vector_store using hnsw (embedding extensions.vector_cosine_ops);

-- Row-level security on and no policy: through the REST API only
-- service_role (which bypasses it) reads and writes public.vector_store.
alter table public.vector_store enable row level security;
revoke all on table public.vector_store from public, anon, authenticated;
grant select, insert, update, delete on table public.vector_store to service_role;

-- The search: the documents closest to the vector of the body
-- ({"embedding": "[...]"}), their score 1 - the cosine distance, the
-- closest first. One select in SQL, stable, run as its caller, every name
-- and operator qualified and no settings of its own: PostgreSQL inlines it
-- into the query of the REST API, whose limit and filters reach the index
-- scan.
create or replace function public.match_vector_store(jsonb)
returns table (id text, content text, metadata jsonb, score double precision)
language sql
stable
security invoker
as $$
  select d.id, d.content, d.metadata, 1 operator(pg_catalog.-) (d.embedding operator(extensions.<=>) (($1 operator(pg_catalog.->>) 'embedding')::extensions.vector(3)))
  from public.vector_store d
  order by d.embedding operator(extensions.<=>) (($1 operator(pg_catalog.->>) 'embedding')::extensions.vector(3))
$$;

revoke all on function public.match_vector_store(jsonb) from public, anon, authenticated;
grant execute on function public.match_vector_store(jsonb) to service_role;
