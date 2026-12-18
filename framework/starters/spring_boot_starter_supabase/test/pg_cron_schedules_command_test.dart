@Tags(['supabase'])
library;

// `dart run spring_boot_starter_supabase:schedules`: the migration that has
// pg_cron call the @Scheduled methods of a function, written from the
// application's metadata and its configuration with the profiles given;
// a new file only when the schedules changed; no secret in it, nothing
// granted, no function that runs as its owner. `--check` reads the last
// runs through the Management API, read only, and never prints a token.
import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_supabase/src/scheduling/command/pg_cron_schedules_command.dart';
import 'package:test/test.dart';

const _secretValue = 'a-secret-value-that-must-never-be-in-a-file-0123';

Map<String, Object?> _task(
  String method, {
  String? cron,
  String? fixedRate,
  String? fixedRateString,
  String? fixedDelay,
  String? zone,
  String bean = 'jobs',
  String id = '',
}) => {
  'id': id.isEmpty ? '$bean.$method' : id,
  'name': 'Jobs.$method',
  'bean': bean,
  'method': method,
  'cron': cron,
  'zone': zone,
  'fixedRate': fixedRate,
  'fixedRateString': fixedRateString,
  'fixedDelay': fixedDelay,
  'fixedDelayString': null,
  'initialDelay': null,
  'initialDelayString': null,
  'scheduler': null,
  'source': 'package:app/src/jobs.dart',
  'line': 12,
};

void main() {
  late Directory package;
  late Directory output;
  late StringBuffer out;
  late StringBuffer err;
  var clock = DateTime.utc(2026, 12, 16, 10, 5, 7);

  setUp(() {
    package = Directory.systemTemp.createTempSync('pg_cron_app_');
    output = Directory('${package.path}/supabase/migrations')
      ..createSync(recursive: true);
    out = StringBuffer();
    err = StringBuffer();
    clock = DateTime.utc(2026, 12, 16, 10, 5, 7);
  });

  tearDown(() => package.deleteSync(recursive: true));

  final libraries = <String>[];
  setUp(libraries.clear);

  // pub's package configuration: the application and its [libraries].
  void packageConfig() {
    Directory('${package.path}/.dart_tool').createSync(recursive: true);
    File('${package.path}/.dart_tool/package_config.json').writeAsStringSync(
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {'name': 'app', 'rootUri': '../', 'packageUri': 'lib/'},
          for (final name in libraries)
            {
              'name': name,
              'rootUri': '../packages/$name',
              'packageUri': 'lib/',
            },
        ],
      }),
    );
  }

  // A dependency [name] with the @Scheduled methods [scheduled], whose
  // beans the auto-configuration modules [modules] bring.
  void library(
    String name,
    List<Map<String, Object?>> scheduled, {
    required List<String> modules,
  }) {
    final directory = Directory('${package.path}/packages/$name/lib/spring_gen')
      ..createSync(recursive: true);
    File('${directory.path}/spring_metadata.json').writeAsStringSync(
      jsonEncode({
        'version': 1,
        'package': name,
        'beans': [
          for (final task in scheduled)
            {'name': task['bean'], 'modules': modules},
        ],
        'scheduled': scheduled,
      }),
    );
    libraries.add(name);
    packageConfig();
  }

  void application(
    List<Map<String, Object?>> scheduled, {
    String yml = 'spring:\n  supabase:\n    scheduling:\n      mode: pg-cron\n',
    Map<String, String> more = const {},
    List<String>? autoConfigurations = const [],
  }) {
    Directory('${package.path}/lib/spring_gen').createSync(recursive: true);
    Directory('${package.path}/lib/resources').createSync(recursive: true);
    File('${package.path}/lib/spring_gen/spring_metadata.json')
        .writeAsStringSync(
          jsonEncode({
            'version': 1,
            'package': 'app',
            'scheduled': scheduled,
            'autoConfigurations': ?autoConfigurations,
          }),
        );
    packageConfig();
    File('${package.path}/lib/resources/application.yml')
        .writeAsStringSync(yml);
    for (final MapEntry(key: name, value: text) in more.entries) {
      File('${package.path}/lib/resources/$name').writeAsStringSync(text);
    }
  }

  Future<int> run(
    List<String> arguments, {
    Map<String, String> environment = const {
      'SPRING_SCHEDULE_SECRET': _secretValue,
    },
    ManagementApiPost? post,
  }) => PgCronSchedulesCommand(
    packageDirectory: package,
    environment: environment,
    now: () => clock,
    out: out,
    err: err,
    post: post,
  ).run(arguments);

  List<File> written() =>
      output.listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final reportsTasks = [
    _task('report', cron: '0 */5 * * * *'),
    _task('refresh', fixedRate: '30s'),
  ];

  group('the migration', () {
    test('of a function: the extensions, the names in Vault, a job for each '
        'task and the unscheduling of the others', () async {
      application(
        reportsTasks,
        more: {
          'application-prod.yml': 'spring:\n  main:\n    banner-mode: off\n',
        },
      );
      final code = await run([
        '--function',
        'reports',
        '--output',
        output.path,
        '--profiles',
        'prod',
      ]);
      expect(err.toString(), isEmpty);
      expect(code, 0);
      final [file] = written();
      expect(
        file.uri.pathSegments.last,
        '20261216100507_spring_schedules_reports.sql',
      );
      expect(
        file.readAsStringSync(),
        File('test/pg_cron/reports.sql').readAsStringSync(),
      );
      expect(out.toString(), contains(file.uri.pathSegments.last));
    });

    test('run again with the same schedules: no new file', () async {
      application(reportsTasks);
      final args = ['--function', 'reports', '--output', output.path];
      expect(await run(args), 0);
      clock = clock.add(const Duration(hours: 1));
      expect(await run(args), 0);
      expect(written(), hasLength(1));
      expect(out.toString(), contains('unchanged'));
    });

    test('a changed schedule: a new file after the last one', () async {
      application(reportsTasks);
      final args = ['--function', 'reports', '--output', output.path];
      expect(await run(args), 0);
      application([_task('report', cron: '0 0 * * * *')]);
      clock = clock.add(const Duration(hours: 1));
      expect(await run(args), 0);
      final files = written();
      expect(files, hasLength(2));
      final last = files.last.readAsStringSync();
      expect(last, contains("'0 * * * *'"));
      // The refresh job is gone from the code: it is unscheduled.
      expect(last, isNot(contains("'reports.jobs.refresh',")));
      expect(last, contains("jobname not in ('reports.jobs.report')"));
    });

    test('no task left: every job of the function is unscheduled', () async {
      application(const []);
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        0,
      );
      final text = written().single.readAsStringSync();
      expect(text, isNot(contains('cron.schedule(')));
      expect(text, contains("where starts_with(jobname, 'reports.');"));
    });

    test(r'${...} is resolved with the profiles given and the environment, '
        'as the application would', () async {
      application(
        [
          _task('report', cron: r'${jobs.report.cron}'),
          _task('refresh', fixedRateString: r'${jobs.refresh:1m}'),
        ],
        yml:
            'spring:\n  supabase:\n    scheduling:\n      mode: pg-cron\n'
            'jobs:\n  report:\n    cron: 0 0 3 * * *\n',
        more: {
          'application-prod.yml':
              'jobs:\n  report:\n    cron: '
              r'${REPORT_CRON}'
              '\n',
        },
      );
      expect(
        await run(
          [
            '--function',
            'reports',
            '--output',
            output.path,
            '--profiles',
            'prod',
          ],
          environment: {'REPORT_CRON': '0 15 4 * * *'},
        ),
        0,
      );
      final text = written().single.readAsStringSync();
      expect(text, contains("'15 4 * * *'"));
      expect(text, contains("'* * * * *'"));
    });

    test('a server (--server): no anon key, its own names in Vault', () async {
      application(reportsTasks);
      expect(
        await run(['--server', 'worker', '--output', output.path]),
        0,
      );
      final file = written().single;
      expect(
        file.uri.pathSegments.last,
        '20261216100507_spring_schedules_worker.sql',
      );
      final text = file.readAsStringSync();
      expect(text, contains("'worker.jobs.report'"));
      expect(text, contains('spring_schedule_worker_url'));
      expect(text, contains('spring_schedule_worker_secret'));
      expect(text, isNot(contains('anon_key')));
      expect(text, isNot(contains("'Authorization'")));
    });

    test('a path of spring.supabase.scheduling.path', () async {
      application(
        [_task('report', cron: '0 */5 * * * *')],
        yml:
            'spring:\n  supabase:\n    scheduling:\n      mode: pg-cron\n'
            '      path: /internal/cron\n',
      );
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        0,
      );
      expect(
        written().single.readAsStringSync(),
        contains("|| '/internal/cron/jobs.report'"),
      );
    });

    test('a task id with # is escaped in the address, not in the '
        'signature', () async {
      application([
        _task('twice', cron: '0 0 * * * *', id: 'jobs.twice#2'),
      ]);
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        0,
      );
      final text = written().single.readAsStringSync();
      expect(text, contains("|| '/_spring/scheduled/jobs.twice%232'"));
      expect(text, contains("'jobs.twice#2' || chr(10) || call.slot"));
    });
  });

  group("the dependencies' methods", () {
    test(
      'a library whose module the build keeps gets jobs for its '
      '@Scheduled methods, one whose module it leaves out gets none',
      () async {
        library(
          'jobs_kit',
          [_task('sweep', cron: '0 0 * * * *', bean: 'kitJobs')],
          modules: ['jobsKitAutoConfiguration'],
        );
        library(
          'other_kit',
          [_task('poll', fixedRate: '30s', bean: 'otherJobs')],
          modules: ['otherKitAutoConfiguration'],
        );
        application(
          reportsTasks,
          autoConfigurations: ['jobsKitAutoConfiguration'],
        );
        final code = await run([
          '--function',
          'reports',
          '--output',
          output.path,
        ]);
        expect(err.toString(), isEmpty);
        expect(code, 0);
        final text = written().single.readAsStringSync();
        expect(text, contains("'reports.jobs.report',"));
        expect(text, contains("'reports.kitJobs.sweep',"));
        expect(text, isNot(contains('otherJobs')));
      },
    );

    test('an application metadata without autoConfigurations stops the '
        'command: the methods of its dependencies cannot be told', () async {
      application(reportsTasks, autoConfigurations: null);
      final code = await run([
        '--function',
        'reports',
        '--output',
        output.path,
      ]);
      expect(code, 1);
      expect(
        err.toString(),
        allOf(contains('autoConfigurations'), contains('build_runner')),
      );
      expect(written(), isEmpty);
    });

    test('no package_config.json: dart pub get has not run', () async {
      application(reportsTasks);
      Directory('${package.path}/.dart_tool').deleteSync(recursive: true);
      final code = await run([
        '--function',
        'reports',
        '--output',
        output.path,
      ]);
      expect(code, 1);
      expect(
        err.toString(),
        allOf(contains('package_config.json'), contains('dart pub get')),
      );
      expect(written(), isEmpty);
    });
  });

  group('what reaches the SQL', () {
    test('a path of other characters than letters, digits and / _ . - fails, '
        'naming spring.supabase.scheduling.path; nothing written', () async {
      application(
        [_task('report', cron: '0 */5 * * * *')],
        yml:
            'spring:\n  supabase:\n    scheduling:\n      mode: pg-cron\n'
            "      path: \"/cron'; select 1; --\"\n",
      );
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        1,
      );
      expect(written(), isEmpty);
      expect(err.toString(), contains('spring.supabase.scheduling.path'));
    });

    test('a line break in what a comment quotes does not end the '
        'comment', () async {
      application([
        {
          ..._task('report', cron: '0 */5 * * * *'),
          'name': 'Jobs.report\nselect evil();\r\nselect evil();',
        },
      ]);
      expect(
        await run([
          '--function',
          'reports',
          '--output',
          output.path,
          '--profiles',
          'a\rselect evil();',
        ]),
        0,
        reason: '$err',
      );
      final lines = written().single.readAsLinesSync();
      expect(lines.where((line) => line.contains('evil')), isNotEmpty);
      for (final line in lines.where((line) => line.contains('evil'))) {
        expect(line, startsWith('--'));
      }
    });

    test("the job's dollar quote is a tag its body does not hold", () async {
      application([
        _task(r'report$job$', cron: '0 */5 * * * *'),
      ]);
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        0,
        reason: '$err',
      );
      final text = written().single.readAsStringSync();
      final tag = RegExp(
        r'^  (\$\w*\$)$',
        multiLine: true,
      ).firstMatch(text)![1]!;
      expect(tag.allMatches(text), hasLength(2));
      final body = text.substring(
        text.indexOf(tag) + tag.length,
        text.lastIndexOf(tag),
      );
      expect(body, contains(r"'jobs.report$job$' || chr(10) || call.slot"));
      expect(body, contains('net.http_post('));
    });
  });

  group('what the file never holds', () {
    test('no secret value, no function running as its owner, nothing '
        'granted', () async {
      application(reportsTasks);
      expect(
        await run(
          ['--function', 'reports', '--output', output.path],
          environment: {
            'SPRING_SCHEDULE_SECRET': _secretValue,
            'SUPABASE_ANON_KEY': 'anon-key-value-0123456789',
            'SUPABASE_ACCESS_TOKEN': 'sbp_token_value_0123456789',
          },
        ),
        0,
      );
      final text = written().single.readAsStringSync().toLowerCase();
      expect(text, isNot(contains(_secretValue)));
      expect(text, isNot(contains('anon-key-value')));
      expect(text, isNot(contains('sbp_token')));
      expect(text, isNot(contains('security definer')));
      final statements = text
          .split('\n')
          .where((line) => !line.startsWith('--'))
          .join('\n');
      expect(statements, isNot(contains('grant ')));
      expect(statements, isNot(contains('vault.create_secret')));
      expect(statements, isNot(contains('vault.update_secret')));
      expect(statements, isNot(contains('create role')));
      expect(statements, isNot(contains('create function')));
    });
  });

  group('errors', () {
    test('a schedule pg_cron cannot run: the method and the fix, nothing '
        'written', () async {
      application([
        _task('report', cron: '0 */5 * * * *'),
        _task('slow', fixedDelay: '5m'),
      ]);
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        1,
      );
      expect(written(), isEmpty);
      expect(
        err.toString(),
        allOf(contains('@Scheduled Jobs.slow'), contains('fixedDelay')),
      );
    });

    test('an expression whose value is not given', () async {
      application([_task('report', cron: r'${jobs.cron}')]);
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        1,
      );
      expect(
        err.toString(),
        allOf(contains('Jobs.report'), contains('jobs.cron')),
      );
    });

    test('pg-cron mode not set for the profiles given', () async {
      application(
        reportsTasks,
        yml: 'spring:\n  main:\n    banner-mode: off\n',
      );
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        1,
      );
      expect(err.toString(), contains('spring.supabase.scheduling.mode'));
      expect(written(), isEmpty);
    });

    test('no metadata: build_runner has not run', () async {
      expect(
        await run(['--function', 'reports', '--output', output.path]),
        1,
      );
      expect(
        err.toString(),
        allOf(contains('spring_metadata.json'), contains('build_runner')),
      );
    });

    test(
      'neither --function nor --server, or a name that is no name',
      () async {
        application(reportsTasks);
        expect(await run(['--output', output.path]), 64);
        expect(err.toString(), contains('--function'));
        expect(
          await run(['--function', "re'ports", '--output', output.path]),
          64,
        );
      },
    );
  });

  group('--check', () {
    final rows = <String, List<Map<String, Object?>>>{};
    late List<(Uri, Map<String, String>, String)> calls;

    Future<ManagementApiResponse> post(
      Uri uri,
      Map<String, String> headers,
      String body,
    ) async {
      calls.add((uri, headers, body));
      final query = (jsonDecode(body) as Map)['query'] as String;
      final key = query.contains('cron.job') ? 'jobs' : 'responses';
      final answer = rows[key];
      if (answer == null) {
        return const ManagementApiResponse(401, '{"message":"Unauthorized"}');
      }
      return ManagementApiResponse(200, jsonEncode(answer));
    }

    setUp(() {
      calls = [];
      rows
        ..clear()
        ..['jobs'] = [
          {
            'jobname': 'reports.jobs.report',
            'schedule': '*/5 * * * *',
            'active': true,
            'status': 'succeeded',
            'return_message': '1 row',
            'start_time': '2026-12-16 10:05:00.01+00',
          },
        ]
        ..['responses'] = [
          {
            'id': 7,
            'status_code': 202,
            'timed_out': false,
            'error_msg': null,
            'content': '{"task":"jobs.report","slot":"2026-12-16T10:05:00Z"}',
            'created': '2026-12-16 10:05:00.3+00',
          },
        ];
    });

    const token = 'sbp_test_token_for_the_command_tests_only';

    test('reads the jobs and the answers through the Management API, '
        'never printing the token', () async {
      application(reportsTasks);
      final code = await run(
        ['--function', 'reports', '--check', '--project-ref', 'abcd'],
        environment: {'SUPABASE_ACCESS_TOKEN': token},
        post: post,
      );
      expect(code, 0, reason: '$out$err');
      expect(calls, isNotEmpty);
      for (final (uri, headers, body) in calls) {
        expect(
          uri.toString(),
          'https://api.supabase.com/v1/projects/abcd/database/query',
        );
        expect(headers['Authorization'], 'Bearer $token');
        final query = (jsonDecode(body) as Map)['query'] as String;
        expect(query.trimLeft().toLowerCase(), startsWith('select'));
        expect(query.toLowerCase(), isNot(contains('cron.schedule(')));
      }
      expect('$out$err', isNot(contains(token)));
      expect(out.toString(), contains('reports.jobs.report'));
      expect(out.toString(), contains('202'));
      expect(written(), isEmpty);
    });

    test("reads the status of pg_net's answers, never their content, and "
        "says they are the project's, not the function's alone", () async {
      application(reportsTasks);
      final code = await run(
        ['--function', 'reports', '--check', '--project-ref', 'abcd'],
        environment: {'SUPABASE_ACCESS_TOKEN': token},
        post: post,
      );
      expect(code, 0, reason: '$out$err');
      final queries = [
        for (final (_, _, body) in calls)
          (jsonDecode(body) as Map)['query'] as String,
      ];
      final responses = queries.singleWhere(
        (query) => query.contains('net._http_response'),
      );
      expect(
        RegExp(
          r'^select (.*)$',
          multiLine: true,
        ).firstMatch(responses.trim())![1],
        'status_code, timed_out, error_msg',
      );
      expect(responses, isNot(contains('content')));
      expect(out.toString(), isNot(contains('"slot"')));
      expect(
        out.toString(),
        allOf(
          contains('of every call pg_net made in the project'),
          contains('not only those of reports'),
        ),
      );
    });

    test('a 401 of the gateway is explained: verify_jwt and the key', () async {
      application(reportsTasks);
      rows['responses'] = [
        {
          'id': 8,
          'status_code': 401,
          'timed_out': false,
          'error_msg': null,
          'content': '{"code":401,"message":"Invalid JWT"}',
          'created': '2026-12-16 10:10:00.3+00',
        },
      ];
      final code = await run(
        ['--function', 'reports', '--check', '--project-ref', 'abcd'],
        environment: {'SUPABASE_ACCESS_TOKEN': token},
        post: post,
      );
      expect(code, 1);
      expect(
        out.toString(),
        allOf(
          contains('401'),
          contains('verify_jwt'),
          contains('spring_schedule_reports_anon_key'),
        ),
      );
    });

    test('a job the code has that the database lacks is named', () async {
      application(reportsTasks);
      final code = await run(
        ['--function', 'reports', '--check', '--project-ref', 'abcd'],
        environment: {'SUPABASE_ACCESS_TOKEN': token},
        post: post,
      );
      expect(code, 0);
      expect(
        out.toString(),
        allOf(contains('reports.jobs.refresh'), contains('not scheduled')),
      );
    });

    test('without SUPABASE_ACCESS_TOKEN or a project: an error naming '
        'them', () async {
      application(reportsTasks);
      expect(
        await run(
          ['--function', 'reports', '--check', '--project-ref', 'abcd'],
          environment: const {},
          post: post,
        ),
        64,
      );
      expect(err.toString(), contains('SUPABASE_ACCESS_TOKEN'));
      expect(
        await run(
          ['--function', 'reports', '--check'],
          environment: {'SUPABASE_ACCESS_TOKEN': token},
          post: post,
        ),
        64,
      );
      expect(err.toString(), contains('SUPABASE_PROJECT_REF'));
      expect(err.toString(), isNot(contains(token)));
    });

    test("a refused token: the API's status, not the token", () async {
      application(reportsTasks);
      rows.remove('jobs');
      final code = await run(
        ['--function', 'reports', '--check', '--project-ref', 'abcd'],
        environment: {'SUPABASE_ACCESS_TOKEN': token},
        post: post,
      );
      expect(code, 1);
      expect(err.toString(), contains('401'));
      expect('$out$err', isNot(contains(token)));
    });
  });
}
