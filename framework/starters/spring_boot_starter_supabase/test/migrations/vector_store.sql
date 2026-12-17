-- Written by `dart run spring_boot_starter_supabase:migrations`
-- from the application's configuration: vector_store.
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

-- The vector store (spring.ai.vectorstore.supabase.*): pgvector, in the
-- schema extensions.
create extension if not exists vector with schema extensions;

-- A row per document, its embedding of 1536 values
-- (spring.ai.vectorstore.supabase.dimensions). Other dimensions need a
-- migration of their own (the column's type changes and the documents
-- are embedded again): this one leaves a table that is there as it is.
create table if not exists public.vector_store (
  id text primary key,
  content text not null,
  metadata jsonb not null default '{}'::jsonb,
  embedding extensions.vector(1536) not null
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
  select d.id, d.content, d.metadata, 1 operator(pg_catalog.-) (d.embedding operator(extensions.<=>) (($1 operator(pg_catalog.->>) 'embedding')::extensions.vector(1536)))
  from public.vector_store d
  order by d.embedding operator(extensions.<=>) (($1 operator(pg_catalog.->>) 'embedding')::extensions.vector(1536))
$$;

revoke all on function public.match_vector_store(jsonb) from public, anon, authenticated;
grant execute on function public.match_vector_store(jsonb) to service_role;
