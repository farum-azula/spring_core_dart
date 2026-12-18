@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, @Scheduled on pg_cron: what the migration of
// `dart run spring_boot_starter_supabase:schedules` asks of the project's
// database. pgcrypto signs a call as the application checks it, pg_cron's
// slot is one the endpoint reads, and the migration applies (twice, to the
// same jobs), its job runs (reading Vault by name and handing the call to
// pg_net), and a later one without the methods unschedules them.
//
// The jobs and the secrets in Vault are made for this run, under a name
// of its own, through the database address of the project, as the deploy
// would, and removed after.
import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/command/pg_cron_schedules_command.dart';
import 'package:test/test.dart';

import 'spring_gen/sql_app/sql_app.spring.dart' as sql;
import 'stack_support.dart';

const _secret = '0123456789abcdef0123456789abcdef';

void main() {
  group('pg_cron of the stack', skip: Stack.skip ?? Stack.skipDb, () {
    final name = Stack.skip == null ? Stack.unique('pgcron_') : '';
    final sslMode = Stack.skip == null && Stack.isLocal ? 'disable' : 'require';

    // [action] with a connection as the owner of the project's database.
    Future<T> asOwner<T>(Future<T> Function(JdbcConnection) action) async {
      final database = await StackApp.start(
        runner: () => supabaseRunner(sql.$application),
        properties: [
          'spring.supabase.db.url=${Stack.dbUrl}',
          'spring.datasource.postgresql.sslmode=$sslMode',
          'spring.data.jdbc.schema=none',
        ],
      );
      try {
        final source = database.bean<DataSource>();
        final connection = await source.getConnection();
        try {
          return await action(connection);
        } finally {
          await source.releaseConnection(connection);
        }
      } finally {
        await database.close();
      }
    }

    Future<List<JdbcRow>> rows(String query) async {
      final result = await asOwner((connection) => connection.query(query));
      return result.rows;
    }

    // [text] as the owner, one statement at a time, as the framework's
    // migration runners run a script: the postgres package fails a query
    // of several statements when more than one of them returns rows.
    Future<int> script(String text, String description) => asOwner(
      (connection) => ScriptUtils.executeSqlScript(
        connection,
        text,
        description: description,
      ),
    );

    // The migration the command writes for [scheduled] (entries of
    // spring_metadata.json), into a directory of its own.
    Future<String> migration(List<Map<String, Object?>> scheduled) async {
      final package = Directory.systemTemp.createTempSync('pg_cron_stack_');
      addTearDown(() => package.deleteSync(recursive: true));
      final output = Directory('${package.path}/migrations')..createSync();
      Directory('${package.path}/lib/spring_gen').createSync(recursive: true);
      Directory('${package.path}/lib/resources').createSync(recursive: true);
      File(
        '${package.path}/lib/spring_gen/spring_metadata.json',
      ).writeAsStringSync(
        jsonEncode({'scheduled': scheduled, 'autoConfigurations': <String>[]}),
      );
      Directory('${package.path}/.dart_tool').createSync();
      File('${package.path}/.dart_tool/package_config.json').writeAsStringSync(
        jsonEncode({'configVersion': 2, 'packages': <Object?>[]}),
      );
      File('${package.path}/lib/resources/application.yml').writeAsStringSync(
        'spring:\n  supabase:\n    scheduling:\n      mode: pg-cron\n',
      );
      final err = StringBuffer();
      final code = await PgCronSchedulesCommand(
        packageDirectory: package,
        environment: const {},
        out: StringBuffer(),
        err: err,
      ).run(['--function', name, '--output', output.path]);
      expect(code, 0, reason: '$err');
      return output.listSync().whereType<File>().single.readAsStringSync();
    }

    Map<String, Object?> task(String method, {String? cron, String? rate}) => {
      'id': 'jobs.$method',
      'name': 'Jobs.$method',
      'bean': 'jobs',
      'method': method,
      'cron': cron,
      'fixedRate': rate,
    };

    setUpAll(Stack.require);

    tearDownAll(() async {
      if (Stack.skip != null) {
        return;
      }
      await script('''
select cron.unschedule(jobid) from cron.job where starts_with(jobname, '$name.');
delete from vault.secrets where name like 'spring_schedule_${name}_%';
''', 'the cleanup');
    });

    test('pgcrypto signs the task and the slot as the application checks '
        'it', () async {
      final [row] = await rows('''
select encode(extensions.hmac(
  'jobs.report' || chr(10) || '2026-12-16T10:05:00Z',
  '$_secret',
  'sha256'
), 'hex') as signature
''');
      final signature = row['signature']! as String;
      expect(
        signature,
        ScheduledTaskSignature(_secret)
            .sign('jobs.report', '2026-12-16T10:05:00Z'),
      );
      expect(
        ScheduledTaskSignature(
          _secret,
        ).verify('jobs.report', '2026-12-16T10:05:00Z', signature),
        isTrue,
      );
    });

    test("pg_cron's slot is a time the endpoint reads, this minute in "
        'UTC', () async {
      final [row] = await rows('''
select to_char(date_trunc('minute', now() at time zone 'utc'), 'YYYY-MM-DD"T"HH24:MI:SS"Z"') as slot
''');
      final slot = ScheduledTaskSignature.parseSlot(row['slot']! as String);
      expect(slot, isNotNull);
      expect(
        DateTime.now().toUtc().difference(slot!).abs(),
        lessThan(const Duration(minutes: 2)),
      );
    });

    test('the migration applies twice to the same jobs, a job runs, and a '
        'later migration without the methods unschedules them', () async {
      final text = await migration([
        task('report', cron: '0 */5 * * * *'),
        task('refresh', rate: '30s'),
      ]);
      await script(text, 'the migration');
      await script(text, 'the migration, again');
      final jobs = await rows(
        'select jobname, schedule from cron.job where starts_with(jobname, '
        "'$name.') order by jobname",
      );
      expect(
        [for (final job in jobs) '${job['jobname']} ${job['schedule']}'],
        ['$name.jobs.refresh 30 seconds', '$name.jobs.report */5 * * * *'],
      );

      // The deploy's secrets: an address nothing answers at, so pg_net
      // records a failure and nothing is called.
      await script('''
select vault.create_secret('http://127.0.0.1:9', 'spring_schedule_${name}_url');
select vault.create_secret('$_secret', 'spring_schedule_${name}_secret');
select vault.create_secret('${Stack.anonKey}', 'spring_schedule_${name}_anon_key');
''', "the deploy's secrets");
      final [command] = await rows(
        "select command from cron.job where jobname = '$name.jobs.report'",
      );
      final [request] = await rows(command['command']! as String);
      expect(request.values.single, isA<int>());

      final none = await migration(const []);
      await script(none, 'the migration without the methods');
      expect(
        await rows(
          "select jobname from cron.job where starts_with(jobname, '$name.')",
        ),
        isEmpty,
      );
    });
  });
}
