-- The rate limiter's table and function: a copy of
-- framework/starters/spring_boot_starter_supabase/lib/sql/rate_limit.sql (the Dart function
-- `api` counts its limits here, so every instance shares one count).

-- The rate limiter's buckets in a Supabase project, for the store that
-- calls a database function through the REST API (SupabaseRateLimitStore,
-- spring.web.rate-limit.store: procedure). Copy it into the project's
-- migrations (supabase/migrations/<timestamp>_rate_limit.sql). To use
-- other names, rename the table and the function here and set
-- spring.supabase.rate-limit.function.
--
-- One row is one bucket; the times are seconds since 1970. Unlogged: a
-- bucket lost in a crash is a full bucket, and counting writes no WAL.
create unlogged table if not exists public.rate_limit (
  key text primary key,
  tokens double precision not null,
  allowed boolean not null,
  updated_at double precision not null,
  expires_at double precision not null
);
create index if not exists rate_limit_expires_at
  on public.rate_limit (expires_at);

-- Closed to the roles of the REST API's users: row-level security with no
-- policy, and no privilege. The service role, which passes row-level
-- security, has the privileges the function needs: the function runs as
-- its caller, so only the service role counts, and nobody else reads or
-- resets a counter.
alter table public.rate_limit enable row level security;
revoke all on table public.rate_limit from public, anon, authenticated;
grant select, insert, update, delete on table public.rate_limit to service_role;

-- Takes p_permits from the bucket of p_key (capacity p_capacity, filled
-- with p_refill_per_second) when they are there, in one statement: the
-- row is locked from the read to the write, so two calls never both get
-- the last permit. The clock is the database's. It runs as its caller
-- (security invoker) on an empty search path.
create or replace function public.rate_limit_acquire(
  p_key text,
  p_capacity double precision,
  p_refill_per_second double precision,
  p_permits double precision default 1
)
returns table (allowed boolean, remaining double precision, retry_after_ms bigint)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_now double precision := extract(epoch from clock_timestamp());
  v_allowed boolean;
  v_tokens double precision;
begin
  if p_key is null
    or coalesce(p_capacity, 0) <= 0
    or coalesce(p_refill_per_second, 0) <= 0
    or coalesce(p_permits, 0) <= 0
  then
    raise exception 'rate_limit_acquire needs a key and a positive capacity, refill and permits'
      using errcode = '22023';
  end if;

  insert into public.rate_limit as b (key, tokens, allowed, updated_at, expires_at)
  values (
    p_key,
    case when p_permits <= p_capacity then p_capacity - p_permits else p_capacity end,
    p_permits <= p_capacity,
    v_now,
    v_now + p_capacity / p_refill_per_second
  )
  on conflict (key) do update set
    tokens = case
      when least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second) >= p_permits
      then least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second) - p_permits
      else least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second)
    end,
    allowed = least(p_capacity, b.tokens + greatest(0, v_now - b.updated_at) * p_refill_per_second) >= p_permits,
    updated_at = greatest(b.updated_at, v_now),
    expires_at = greatest(b.updated_at, v_now) + p_capacity / p_refill_per_second
  returning b.allowed, b.tokens into v_allowed, v_tokens;

  -- Now and then, the buckets that are full again go (a key without a
  -- row has a full bucket).
  if random() < 0.001 then
    delete from public.rate_limit as b where b.expires_at < v_now;
  end if;

  return query select
    v_allowed,
    floor(v_tokens),
    case when v_allowed then 0::bigint
      else ceil((p_permits - v_tokens) / p_refill_per_second * 1000)::bigint
    end;
end;
$$;

revoke all on function public.rate_limit_acquire(text, double precision, double precision, double precision)
  from public, anon, authenticated;
grant execute on function public.rate_limit_acquire(text, double precision, double precision, double precision)
  to service_role;
