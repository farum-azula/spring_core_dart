-- Written by `dart run spring_boot_starter_supabase:schedules --function reports --profiles prod`:
-- the @Scheduled methods of the Edge Function "reports", run by pg_cron
-- (spring.supabase.scheduling.mode: pg-cron). Do not edit it: change the
-- methods or their properties and run the command again; it writes a new
-- migration only when the schedules changed. Running this file again
-- changes nothing.
--
-- pg_cron starts each job at the times of its schedule, in UTC
-- (cron.timezone); pg_net sends the job's HTTP call from the database and
-- does not wait for the answer; pgcrypto signs the call. A Supabase
-- project has all three; this enables those that are not enabled yet.
create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;
create extension if not exists pgcrypto with schema extensions;

-- When a job runs it reads these secrets of Supabase Vault by name; no
-- value is in this file. The deploy sets each of them (again when its
-- value changes) from its own environment:
--
--   spring_schedule_reports_url       the function's address:
--                                     https://<project-ref>.supabase.co/functions/v1/reports
--   spring_schedule_reports_secret    spring.supabase.scheduling.secret
--                                     of the function, which signs each call
--   spring_schedule_reports_anon_key  the project's anon key: the gateway
--                                     lets the call through to the function
--                                     (a legacy key, a JWT, passes
--                                     verify_jwt = true; a publishable key
--                                     sb_publishable_... needs
--                                     verify_jwt = false), and the function
--                                     takes the call as anonymous
--
-- For example with psql, once per name:
--
--   psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 \
--     -v name=spring_schedule_reports_secret -v value="$SPRING_SCHEDULE_SECRET" <<'SQL'
--   select vault.create_secret(:'value', :'name')
--    where not exists (select 1 from vault.secrets where name = :'name');
--   select vault.update_secret(id, :'value') from vault.secrets where name = :'name';
--   SQL
--
-- Each call is a POST to <url>/_spring/scheduled/<task> with two headers:
-- X-Spring-Scheduled-Slot, the time the job stands for (its minute, or its
-- second for a schedule in seconds, in UTC), and
-- X-Spring-Scheduled-Signature, the HMAC-SHA256 of the task, a line feed
-- and the slot under the secret, in hex. The secret itself never travels.
-- The function answers 202 and runs the task once per slot; to a call
-- without a valid signature, for an unknown task or for a slot more than
-- spring.supabase.scheduling.window old, it answers 404.

-- Jobs.refresh: @Scheduled(fixedRate: 30s), task jobs.refresh.
select cron.schedule(
  'reports.jobs.refresh',
  '30 seconds',
  $job$
select net.http_post(
  url := (select decrypted_secret from vault.decrypted_secrets where name = 'spring_schedule_reports_url')
    || '/_spring/scheduled/jobs.refresh',
  headers := jsonb_strip_nulls(jsonb_build_object(
    'Content-Type', 'application/json',
    'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'spring_schedule_reports_anon_key'),
    'X-Spring-Scheduled-Slot', call.slot,
    'X-Spring-Scheduled-Signature', encode(extensions.hmac(
      'jobs.refresh' || chr(10) || call.slot,
      (select decrypted_secret from vault.decrypted_secrets where name = 'spring_schedule_reports_secret'),
      'sha256'
    ), 'hex')
  )),
  body := '{}'::jsonb
)
from (select to_char(date_trunc('second', now() at time zone 'utc'), 'YYYY-MM-DD"T"HH24:MI:SS"Z"') as slot) as call
$job$
);

-- Jobs.report: @Scheduled(cron: '0 */5 * * * *'), task jobs.report.
select cron.schedule(
  'reports.jobs.report',
  '*/5 * * * *',
  $job$
select net.http_post(
  url := (select decrypted_secret from vault.decrypted_secrets where name = 'spring_schedule_reports_url')
    || '/_spring/scheduled/jobs.report',
  headers := jsonb_strip_nulls(jsonb_build_object(
    'Content-Type', 'application/json',
    'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'spring_schedule_reports_anon_key'),
    'X-Spring-Scheduled-Slot', call.slot,
    'X-Spring-Scheduled-Signature', encode(extensions.hmac(
      'jobs.report' || chr(10) || call.slot,
      (select decrypted_secret from vault.decrypted_secrets where name = 'spring_schedule_reports_secret'),
      'sha256'
    ), 'hex')
  )),
  body := '{}'::jsonb
)
from (select to_char(date_trunc('minute', now() at time zone 'utc'), 'YYYY-MM-DD"T"HH24:MI:SS"Z"') as slot) as call
$job$
);

-- The jobs of this function whose methods are gone or switched off.
select cron.unschedule(jobid)
  from cron.job
 where starts_with(jobname, 'reports.')
   and jobname not in ('reports.jobs.refresh', 'reports.jobs.report');
