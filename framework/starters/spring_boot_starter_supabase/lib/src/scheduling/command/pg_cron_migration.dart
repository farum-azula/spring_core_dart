import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_schedule.dart';

/// One `@Scheduled` of the application as a pg_cron job.
final class PgCronJob {
  /// The job of the task [id] of [method], written as [annotation].
  const PgCronJob({
    required this.id,
    required this.method,
    required this.annotation,
    required this.schedule,
  });

  /// The task's id (`reportJobs.nightly`, `#2` after it for the second
  /// `@Scheduled` of a method).
  final String id;

  /// The method, `Class.method`.
  final String method;

  /// The attributes of its `@Scheduled`, as written.
  final String annotation;

  /// Its pg_cron schedule.
  final PgCronSchedule schedule;
}

/// The migration that has pg_cron call the `@Scheduled` methods of one
/// function or server [name]: the extensions, the names of the secrets in
/// Vault (their values never), a `cron.schedule` per job and the
/// `cron.unschedule` of the jobs of [name] that are gone. Running it again
/// changes nothing.
final class PgCronMigration {
  /// The migration of [jobs] for [name], an Edge Function when [function].
  PgCronMigration({
    required this.name,
    required this.function,
    required this.path,
    required List<PgCronJob> jobs,
    required this.command,
  }) : jobs = List<PgCronJob>.unmodifiable(
         <PgCronJob>[...jobs]..sort((a, b) => a.id.compareTo(b.id)),
       );

  /// The function's or the server's name; the jobs are `<name>.<task>`.
  final String name;

  /// Whether [name] is an Edge Function (its calls carry the anon key).
  final bool function;

  /// `spring.supabase.scheduling.path`.
  final String path;

  /// The jobs, by id.
  final List<PgCronJob> jobs;

  /// The command line that writes it, for its first line.
  final String command;

  /// The name in Vault of the secret [kind] (`url`, `secret`, `anon_key`).
  String vaultName(String kind) => 'spring_schedule_${name}_$kind';

  /// The name of the job of [job] in pg_cron.
  String jobName(PgCronJob job) => '$name.${job.id}';

  String get _kind => function ? 'function' : 'server';

  /// The text of the migration.
  String get sql {
    final text = StringBuffer()
      ..writeln('-- Written by `${_comment(command)}`:')
      ..writeln(
        '-- the @Scheduled methods of the '
        '${function ? 'Edge Function' : 'server'} "${_comment(name)}", run '
        'by pg_cron',
      )
      ..write(_header)
      ..writeln()
      ..write(_vault)
      ..writeln('--')
      ..write(_calls);
    for (final job in jobs) {
      text
        ..writeln()
        ..write(_job(job));
    }
    text
      ..writeln()
      ..writeln(
        '-- The jobs of this $_kind whose methods are gone or switched off.',
      )
      ..writeln('select cron.unschedule(jobid)')
      ..writeln('  from cron.job');
    if (jobs.isEmpty) {
      text.writeln(" where starts_with(jobname, ${_literal('$name.')});");
    } else {
      text
        ..writeln(" where starts_with(jobname, ${_literal('$name.')})")
        ..writeln(
          '   and jobname not in '
          '(${jobs.map((job) => _literal(jobName(job))).join(', ')});',
        );
    }
    return text.toString();
  }

  static const _header = '''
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
''';

  String get _vault {
    final secrets = <(String, List<String>)>[
      (
        vaultName('url'),
        function
            ? [
                "the function's address:",
                'https://<project-ref>.supabase.co/functions/v1/$name',
              ]
            : [
                "the server's address, such as",
                'https://$name.example.com',
              ],
      ),
      (
        vaultName('secret'),
        [
          'spring.supabase.scheduling.secret',
          'of the $_kind, which signs each call',
        ],
      ),
      if (function)
        (
          vaultName('anon_key'),
          [
            "the project's anon key: the gateway",
            'lets the call through to the function',
            '(a legacy key, a JWT, passes',
            'verify_jwt = true; a publishable key',
            'sb_publishable_... needs',
            'verify_jwt = false), and the function',
            'takes the call as anonymous',
          ],
        ),
    ];
    final width = secrets.map((secret) => secret.$1.length).reduce(_max) + 2;
    final text = StringBuffer()
      ..writeln(
        '-- When a job runs it reads these secrets of Supabase Vault by '
        'name; no',
      )
      ..writeln(
        '-- value is in this file. The deploy sets each of them (again when '
        'its',
      )
      ..writeln('-- value changes) from its own environment:')
      ..writeln('--');
    for (final (secretName, lines) in secrets) {
      text.writeln('--   ${secretName.padRight(width)}${lines.first}');
      for (final line in lines.skip(1)) {
        text.writeln('--${' ' * (3 + width)}$line');
      }
    }
    final secret = vaultName('secret');
    text
      ..writeln('--')
      ..writeln('-- For example with psql, once per name:')
      ..writeln('--')
      ..writeln(r'--   psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 \')
      ..writeln(
        '--     -v name=$secret -v value="\$SPRING_SCHEDULE_SECRET" '
        "<<'SQL'",
      )
      ..writeln("--   select vault.create_secret(:'value', :'name')")
      ..writeln(
        '--    where not exists (select 1 from vault.secrets where name = '
        ":'name');",
      )
      ..writeln(
        "--   select vault.update_secret(id, :'value') from vault.secrets "
        "where name = :'name';",
      )
      ..writeln('--   SQL');
    return text.toString();
  }

  static int _max(int a, int b) => a > b ? a : b;

  String get _calls {
    final verb = function ? 'The function' : 'The server';
    return '''
-- Each call is a POST to <url>${_comment(path)}/<task> with two headers:
-- X-Spring-Scheduled-Slot, the time the job stands for (its minute, or its
-- second for a schedule in seconds, in UTC), and
-- X-Spring-Scheduled-Signature, the HMAC-SHA256 of the task, a line feed
-- and the slot under the secret, in hex. The secret itself never travels.
-- $verb answers 202 and runs the task once per slot; to a call
-- without a valid signature, for an unknown task or for a slot more than
-- spring.supabase.scheduling.window old, it answers 404.
''';
  }

  String _job(PgCronJob job) {
    final unit = job.schedule.slot < const Duration(minutes: 1)
        ? 'second'
        : 'minute';
    final address = '$path/${Uri.encodeComponent(job.id)}';
    final text = StringBuffer()
      ..writeln('select net.http_post(')
      ..writeln('  url := ${_secretOf('url')}')
      ..writeln('    || ${_literal(address)},')
      ..writeln('  headers := jsonb_strip_nulls(jsonb_build_object(')
      ..writeln("    'Content-Type', 'application/json',");
    if (function) {
      text.writeln(
        "    'Authorization', 'Bearer ' || ${_secretOf('anon_key')},",
      );
    }
    text
      ..writeln("    'X-Spring-Scheduled-Slot', call.slot,")
      ..writeln("    'X-Spring-Scheduled-Signature', encode(extensions.hmac(")
      ..writeln('      ${_literal(job.id)} || chr(10) || call.slot,')
      ..writeln('      ${_secretOf('secret')},')
      ..writeln("      'sha256'")
      ..writeln("    ), 'hex')")
      ..writeln('  )),')
      ..writeln("  body := '{}'::jsonb")
      ..writeln(')')
      ..writeln(
        "from (select to_char(date_trunc('$unit', now() at time zone 'utc'), "
        '\'YYYY-MM-DD"T"HH24:MI:SS"Z"\') as slot) as call',
      );
    final body = text.toString();
    // A tag the body does not hold, so that nothing in it ends the quote.
    var tag = r'$job$';
    for (var n = 1; body.contains(tag); n++) {
      tag = '\$job$n\$';
    }
    return (StringBuffer()
          ..writeln(
            '-- ${_comment(job.method)}: @Scheduled('
            '${_comment(job.annotation)}), task ${_comment(job.id)}.',
          )
          ..writeln('select cron.schedule(')
          ..writeln('  ${_literal(jobName(job))},')
          ..writeln('  ${_literal(job.schedule.expression)},')
          ..writeln('  $tag')
          ..write(body)
          ..writeln(tag)
          ..writeln(');'))
        .toString();
  }

  // [text] on one line of a `--` comment: a line break would end it.
  static String _comment(String text) =>
      text.replaceAll(RegExp(r'[\r\n]+'), ' ');

  String _secretOf(String kind) =>
      '(select decrypted_secret from vault.decrypted_secrets where name = '
      '${_literal(vaultName(kind))})';

  static String _literal(String text) => "'${text.replaceAll("'", "''")}'";

  /// The query of `--check` over the jobs of [name] and their last runs.
  String get jobsQuery =>
      '''
select j.jobname, j.schedule, j.active, d.status, d.return_message, d.start_time
  from cron.job j
  left join lateral (
    select r.status, r.return_message, r.start_time
      from cron.job_run_details r
     where r.jobid = j.jobid
     order by r.start_time desc
     limit 1
  ) d on true
 where starts_with(j.jobname, ${_literal('$name.')})
 order by j.jobname''';

  /// The query of `--check` over pg_net's last answers: their status
  /// only, never their content. pg_net keeps no address with an answer,
  /// so they are of every call of the project.
  static const String responsesQuery = '''
select status_code, timed_out, error_msg
  from net._http_response
 order by created desc
 limit 10''';
}
