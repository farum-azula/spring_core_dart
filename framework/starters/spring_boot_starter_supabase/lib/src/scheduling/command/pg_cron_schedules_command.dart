import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/command/pg_cron_migration.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_schedule.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_scheduled_task_endpoint.dart';

/// Posts [body] to [uri] of the Management API with [headers]; the
/// command's own `HttpClient` unless a test gives another.
typedef ManagementApiPost = Future<ManagementApiResponse> Function(
  Uri uri,
  Map<String, String> headers,
  String body,
);

/// An answer of the Management API: its [status] and its [body].
final class ManagementApiResponse {
  /// The answer.
  const ManagementApiResponse(this.status, this.body);

  /// The HTTP status.
  final int status;

  /// The body, JSON.
  final String body;
}

/// `dart run spring_boot_starter_supabase:schedules`: writes the migration
/// that has pg_cron call the `@Scheduled` methods of an application
/// (`spring.supabase.scheduling.mode: pg-cron`), or, with `--check`, reads
/// how the jobs ran.
///
/// It reads the methods from `lib/spring_gen/spring_metadata.json` (the
/// build writes it) of the application and of the dependencies whose
/// auto-configuration modules its build keeps (`autoConfigurations`, found
/// through `.dart_tool/package_config.json`), so a library's `@Scheduled`
/// gets its job too, and resolves their `${...}` with the configuration of
/// `lib/resources` and the profiles given, and with the environment, as
/// the application would. A new file
/// (`<yyyyMMddHHmmss>_spring_schedules_<name>.sql`) is written only when
/// the schedules differ from the last one it wrote for that name. Nothing
/// of it is a secret: the jobs read the address, the secret and the key
/// from Vault by name, and the deploy puts them there.
///
/// `--check` asks the Management API (`SUPABASE_ACCESS_TOKEN`, the
/// project `--project-ref` or `SUPABASE_PROJECT_REF`) for the jobs of the
/// application, their last runs and pg_net's last answers, with queries
/// that only read; it never prints the token.
///
/// The exit code is 0 when it went well, 1 when a schedule cannot run on
/// pg_cron or a check found a problem, 64 for a wrong command line.
final class PgCronSchedulesCommand {
  /// The command for the application in [packageDirectory].
  PgCronSchedulesCommand({
    required this.packageDirectory,
    Map<String, String>? environment,
    DateTime Function()? now,
    StringSink? out,
    StringSink? err,
    ManagementApiPost? post,
  }) : environment = environment ?? Platform.environment,
       _now = now ?? DateTime.now,
       _out = out ?? stdout,
       _err = err ?? stderr,
       _post = post ?? _httpPost;

  /// The application's package: `lib/spring_gen` and `lib/resources`.
  final Directory packageDirectory;

  /// The environment `${...}` reads, and the token of `--check`.
  final Map<String, String> environment;

  final DateTime Function() _now;
  final StringSink _out;
  final StringSink _err;
  final ManagementApiPost _post;

  static final RegExp _name = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$');

  /// How the command is called.
  static const String usage = '''
Usage: dart run spring_boot_starter_supabase:schedules
         (--function <name> | --server <name>) --output <migrations>
         [--profiles <a,b>]
       dart run spring_boot_starter_supabase:schedules
         (--function <name> | --server <name>) --check
         [--project-ref <ref>] [--profiles <a,b>]

Writes the migration that has pg_cron call the @Scheduled methods of the
application in this directory (spring.supabase.scheduling.mode: pg-cron),
when they changed; --check reads the jobs' last runs through the
Management API (SUPABASE_ACCESS_TOKEN, SUPABASE_PROJECT_REF).

  --function <name>    an Edge Function: its name, as deployed
  --server <name>      a server of the application: a name for its jobs
  --output <dir>       where the migrations are (supabase/migrations)
  --profiles <a,b>     the profiles of the configuration, as deployed
  --check              read the last runs instead of writing
  --project-ref <ref>  the project of --check''';

  /// Runs with [arguments]; the exit code.
  Future<int> run(List<String> arguments) async {
    final _Options options;
    try {
      options = _Options.parse(arguments);
    } on FormatException catch (error) {
      _err
        ..writeln(error.message)
        ..writeln()
        ..writeln(usage);
      return 64;
    }
    if (options.help) {
      _out.writeln(usage);
      return 0;
    }
    final String? token;
    final String? projectRef;
    if (options.check) {
      token = environment['SUPABASE_ACCESS_TOKEN']?.trim();
      projectRef = options.projectRef ?? environment['SUPABASE_PROJECT_REF'];
      if (token == null || token.isEmpty) {
        _err.writeln(
          '--check needs SUPABASE_ACCESS_TOKEN in the environment: a '
          'personal access token of the Management API '
          '(supabase.com/dashboard/account/tokens)',
        );
        return 64;
      }
      if (projectRef == null || projectRef.trim().isEmpty) {
        _err.writeln(
          '--check needs the project: --project-ref <ref> or '
          'SUPABASE_PROJECT_REF',
        );
        return 64;
      }
    } else {
      token = null;
      projectRef = null;
    }
    final PgCronMigration migration;
    try {
      migration = _migration(options);
    } on _Failure catch (failure) {
      _err.writeln(failure.message);
      return 1;
    }
    if (options.check) {
      return await _check(migration, token!, projectRef!.trim());
    }
    return await _write(migration, Directory(options.output!));
  }

  PgCronMigration _migration(_Options options) {
    final metadata = File(
      '${packageDirectory.path}/lib/spring_gen/spring_metadata.json',
    );
    if (!metadata.existsSync()) {
      throw _Failure(
        'No lib/spring_gen/spring_metadata.json in ${packageDirectory.path}: '
        'run `dart run build_runner build` in the application first; the '
        'command reads its @Scheduled methods from there',
      );
    }
    final own = _read(metadata);
    final environment = _environment(options.profiles);
    final mode = environment.getProperty('spring.supabase.scheduling.mode');
    if (_canonical(mode ?? '') != 'pgcron') {
      final profiles = options.profiles.isEmpty
          ? 'without a profile'
          : 'with the profiles ${options.profiles.join(', ')}';
      throw _Failure(
        'spring.supabase.scheduling.mode is ${mode ?? 'not set'} in '
        'lib/resources $profiles: the application runs its @Scheduled '
        'methods on timers and has no endpoint for pg_cron. Set '
        'spring.supabase.scheduling.mode: pg-cron in application.yml (no '
        'profile: the build reads it)',
      );
    }
    final enabled = environment
        .getProperty('spring.task.scheduling.enabled')
        ?.trim()
        .toLowerCase();
    final path =
        environment.getProperty('spring.supabase.scheduling.path')?.trim() ??
        PgCronScheduledTaskEndpoint.defaultPath;
    if (!PgCronScheduledTaskEndpoint.pathPattern.hasMatch(path)) {
      throw _Failure(
        'spring.supabase.scheduling.path is "$path": '
        '${PgCronScheduledTaskEndpoint.pathRule}',
      );
    }
    final jobs = <PgCronJob>[];
    final problems = <String>[];
    if (enabled != 'false') {
      final scheduled = [
        ..._scheduledOf(own),
        ..._dependencyScheduled(metadata, own),
      ];
      for (final entry in scheduled) {
        try {
          if (_job(entry, environment) case final job?) {
            jobs.add(job);
          }
        } on _Failure catch (failure) {
          problems.add(failure.message);
        }
      }
    }
    if (problems.isNotEmpty) {
      throw _Failure(problems.join('\n'));
    }
    return PgCronMigration(
      name: options.name!,
      function: options.function,
      path: path,
      jobs: jobs,
      command: [
        'dart run spring_boot_starter_supabase:schedules',
        if (options.function) '--function' else '--server',
        options.name!,
        if (options.profiles.isNotEmpty) ...[
          '--profiles',
          options.profiles.join(','),
        ],
      ].join(' '),
    );
  }

  // The JSON object of [file]: a metadata file the build wrote, unless
  // [what] and [fix] say another.
  static Map<String, Object?> _read(
    File file, {
    String what = "the build's metadata",
    String fix = 'run `dart run build_runner build` again',
  }) {
    try {
      return switch (jsonDecode(file.readAsStringSync())) {
        final Map<String, Object?> json => json,
        _ => throw const FormatException('not an object'),
      };
    } on FormatException catch (error) {
      throw _Failure('${file.path} is not $what (${error.message}): $fix');
    }
  }

  static List<Map<String, Object?>> _scheduledOf(
    Map<String, Object?> metadata,
  ) => switch (metadata['scheduled']) {
    final List<Object?> list => list.whereType<Map<String, Object?>>().toList(),
    _ => const [],
  };

  // The @Scheduled methods of the dependencies whose auto-configuration
  // modules the application's build keeps (its `autoConfigurations`), as
  // the language server and the Edge build read their beans: a library's
  // bean is in the application only through such a module, and one the
  // build leaves out gets no job.
  List<Map<String, Object?>> _dependencyScheduled(
    File application,
    Map<String, Object?> metadata,
  ) {
    final kept = switch (metadata['autoConfigurations']) {
      final List<Object?> modules => modules.whereType<String>().toSet(),
      _ => throw _Failure(
        '${application.path} has no autoConfigurations, so the @Scheduled '
        "methods of the application's dependencies cannot be told: it is "
        "no application's (no @SpringBootApplication main in lib/ or "
        'bin/), or its build failed; run `dart run build_runner build` in '
        'the application',
      ),
    };
    final files = _dependencyMetadata(application);
    if (files == null) {
      throw _Failure(
        'No .dart_tool/package_config.json at or above '
        '${packageDirectory.path}: run `dart pub get`; the command finds '
        "the dependencies' @Scheduled methods through it",
      );
    }
    return [
      for (final file in files)
        for (final dependency in [_read(file)])
          for (final entry in _scheduledOf(dependency))
            if (_modulesOf(dependency, entry['bean']).any(kept.contains)) entry,
    ];
  }

  // The modules that bring the bean named [bean] (`beans[].modules`).
  static List<String> _modulesOf(
    Map<String, Object?> metadata,
    Object? bean,
  ) => [
    if (metadata['beans'] case final List<Object?> beans)
      for (final entry in beans)
        if (entry
            case {
              'name': final String name,
              'modules': final List<Object?> modules,
            }
            when name == bean)
          ...modules.whereType<String>(),
  ];

  // The metadata files of the packages of the nearest
  // .dart_tool/package_config.json at or above the application (its own
  // left out); `null` without that file.
  List<File>? _dependencyMetadata(File own) {
    var directory = packageDirectory.absolute;
    while (true) {
      final config = File('${directory.path}/.dart_tool/package_config.json');
      if (config.existsSync()) {
        final json = _read(
          config,
          what: "pub's package configuration",
          fix: 'run `dart pub get` again',
        );
        final packages = switch (json['packages']) {
          final List<Object?> list => list,
          _ => const <Object?>[],
        };
        final base = config.absolute.uri;
        final ownPath = own.absolute.uri.normalizePath().path;
        return [
          for (final package in packages)
            if (package case {
              'rootUri': final String root,
              'packageUri': final String lib,
            })
              if (_metadataOf(base, root, lib) case final file?
                  when file.uri.normalizePath().path != ownPath)
                file,
        ];
      }
      final parent = directory.parent;
      if (parent.path == directory.path) {
        return null;
      }
      directory = parent;
    }
  }

  static File? _metadataOf(Uri base, String root, String lib) {
    final rootUri = base.resolve(root.endsWith('/') ? root : '$root/');
    final file = File.fromUri(
      rootUri.resolve(lib).resolve('spring_gen/spring_metadata.json'),
    );
    return file.existsSync() ? file : null;
  }

  StandardEnvironment _environment(List<String> profiles) {
    final resources = Directory('${packageDirectory.path}/lib/resources');
    final files = <String, String>{};
    if (resources.existsSync()) {
      for (final file
          in resources.listSync(recursive: true).whereType<File>()) {
        try {
          files[file.path
              .substring(resources.path.length + 1)
              .replaceAll(r'\', '/')] = file
              .readAsStringSync();
        } on FileSystemException {
          continue; // a binary resource, no configuration
        }
      }
    }
    final resolved = StandardEnvironment(systemEnvironment: environment);
    try {
      ConfigDataEnvironment(
        resolved,
        resourceLoader: DefaultResourceLoader(
          protocolResolvers: [InMemoryProtocolResolver('resources:', files)],
        ),
        defaultLocations: const [
          'optional:resources:/;optional:resources:/config/',
        ],
        additionalProfiles: profiles,
      ).processAndApplySync();
    } on Object catch (error) {
      throw _Failure('The configuration in lib/resources: $error');
    }
    ConfigurationPropertySources.attach(resolved);
    return resolved;
  }

  // The job of one entry of the metadata, or null when it is not one
  // (switched off with cron "-", or on a scheduler of its own).
  PgCronJob? _job(Map<String, Object?> entry, PropertyResolver resolver) {
    final id = entry['id'] as String? ?? '';
    final name = entry['name'] as String? ?? id;
    String text(String key) => entry[key] as String? ?? '';

    String resolve(String key) {
      final value = text(key);
      try {
        return resolver.resolveRequiredPlaceholders(value).trim();
      } on Object catch (error) {
        throw _Failure('@Scheduled $name: $key "$value": $error');
      }
    }

    Duration? duration(String key) {
      final literal = text(key);
      final string = resolve('${key}String');
      if (literal.isNotEmpty && string.isNotEmpty) {
        throw _Failure('@Scheduled $name: give $key or ${key}String, not both');
      }
      final value = literal.isNotEmpty ? literal : string;
      if (value.isEmpty) {
        return null;
      }
      try {
        return DurationStyle.parse(value);
      } on FormatException catch (error) {
        throw _Failure(
          '@Scheduled $name: ${key}String "${text('${key}String')}" is not '
          'a duration (${error.message})',
        );
      }
    }

    if (text('scheduler').isNotEmpty) {
      _out.writeln(
        "$name runs on its own scheduler ('${text('scheduler')}'), not on "
        'pg_cron: no job',
      );
      return null;
    }
    final cron = entry['cron'] == null ? null : resolve('cron');
    if (cron == '-') {
      return null;
    }
    final zone = entry['zone'] == null ? null : resolve('zone');
    final rate = duration('fixedRate');
    final delay = duration('fixedDelay');
    final initialDelay = duration('initialDelay');
    if ([cron != null, rate != null, delay != null].where((k) => k).length >
        1) {
      throw _Failure(
        '@Scheduled $name: give only one of cron, fixedRate or fixedDelay',
      );
    }
    try {
      return PgCronJob(
        id: id,
        method: name,
        annotation: _annotation(entry),
        schedule: PgCronSchedule.of(
          name,
          cron: cron,
          zone: zone,
          fixedRate: rate,
          fixedDelay: delay,
          initialDelay: initialDelay,
        ),
      );
    } on PgCronScheduleException catch (error) {
      throw _Failure(error.message);
    }
  }

  // The attributes as written: `cron: '0 */5 * * * *', zone: 'UTC'`.
  static String _annotation(Map<String, Object?> entry) => [
    for (final key in const [
      'cron',
      'zone',
      'fixedRate',
      'fixedRateString',
      'fixedDelay',
      'fixedDelayString',
      'initialDelay',
      'initialDelayString',
    ])
      if (entry[key] case final String value)
        if (const {'fixedRate', 'fixedDelay', 'initialDelay'}.contains(key))
          '$key: $value'
        else
          "$key: '$value'",
  ].join(', ');

  Future<int> _write(PgCronMigration migration, Directory output) async {
    if (!output.existsSync()) {
      _err.writeln(
        '${output.path} does not exist: give --output the directory of the '
        "project's migrations (supabase/migrations)",
      );
      return 64;
    }
    final text = migration.sql;
    final suffix = '_spring_schedules_${migration.name}.sql';
    final migrations =
        output
            .listSync()
            .whereType<File>()
            .where((file) => _migrationFile.hasMatch(_fileName(file)))
            .toList()
          ..sort((a, b) => _fileName(a).compareTo(_fileName(b)));
    final own = migrations.where((file) => _fileName(file).endsWith(suffix));
    if (own.isNotEmpty && own.last.readAsStringSync() == text) {
      _out.writeln(
        'The schedules of ${migration.name} are unchanged since '
        '${_fileName(own.last)}: no new migration',
      );
      return 0;
    }
    var time = _now().toUtc();
    if (migrations.isNotEmpty) {
      // After every migration there is, whatever this clock says.
      final last = _fileName(migrations.last).substring(0, 14);
      final after = DateTime.utc(
        int.parse(last.substring(0, 4)),
        int.parse(last.substring(4, 6)),
        int.parse(last.substring(6, 8)),
        int.parse(last.substring(8, 10)),
        int.parse(last.substring(10, 12)),
        int.parse(last.substring(12, 14)),
      ).add(const Duration(seconds: 1));
      if (time.isBefore(after)) {
        time = after;
      }
    }
    final file = File('${output.path}/${_timestamp(time)}$suffix')
      ..writeAsStringSync(text);
    _out
      ..writeln('Wrote ${file.path}')
      ..writeln(
        '${migration.jobs.length} job(s) of ${migration.name}; apply it with '
        'the other migrations (supabase db push), and set the secrets in '
        'Vault the file names',
      );
    return 0;
  }

  static final RegExp _migrationFile = RegExp(r'^\d{14}_.*\.sql$');

  static String _fileName(File file) => file.uri.pathSegments.last;

  static String _timestamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year.toString().padLeft(4, '0')}${two(time.month)}'
        '${two(time.day)}${two(time.hour)}${two(time.minute)}'
        '${two(time.second)}';
  }

  Future<int> _check(
    PgCronMigration migration,
    String token,
    String projectRef,
  ) async {
    final uri = Uri.https(
      'api.supabase.com',
      '/v1/projects/${Uri.encodeComponent(projectRef)}/database/query',
    );
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    Future<List<Map<String, Object?>>?> query(String sql) async {
      final ManagementApiResponse response;
      try {
        response = await _post(uri, headers, jsonEncode({'query': sql}));
      } on Object catch (error) {
        _err.writeln('The Management API could not be reached: $error');
        return null;
      }
      if (response.status != 200 && response.status != 201) {
        final refused = response.status == 401 || response.status == 403;
        final hint = refused
            ? ': check that SUPABASE_ACCESS_TOKEN is a personal access token '
                  'with access to the project $projectRef'
            : '';
        _err.writeln(
          'The Management API answered ${response.status} to the query$hint',
        );
        return null;
      }
      final rows = jsonDecode(response.body);
      return [
        if (rows is List)
          for (final row in rows.whereType<Map<String, Object?>>()) row,
      ];
    }

    final jobs = await query(migration.jobsQuery);
    if (jobs == null) {
      return 1;
    }
    final responses = await query(PgCronMigration.responsesQuery);
    if (responses == null) {
      return 1;
    }
    var problems = 0;
    _out.writeln('Jobs of ${migration.name} in pg_cron:');
    if (jobs.isEmpty) {
      _out.writeln('  none');
    }
    for (final job in jobs) {
      final status = job['status'];
      final last = status == null
          ? 'none yet'
          : '$status at ${job['start_time']} (${job['return_message']})';
      _out.writeln(
        '  ${job['jobname']}  ${job['schedule']}'
        '${job['active'] == false ? '  (inactive)' : ''}  last run: $last',
      );
      if (status == 'failed') {
        problems++;
      }
    }
    final scheduled = {for (final job in jobs) job['jobname']};
    for (final job in migration.jobs) {
      final name = migration.jobName(job);
      if (!scheduled.contains(name)) {
        _out.writeln(
          '  $name: in the code, not scheduled: apply the latest migration '
          'of the command',
        );
      }
    }
    _out
      ..writeln()
      ..writeln(
        "pg_net's last answers, of every call pg_net made in the project "
        '(pg_net keeps no address with an answer, so they are not only '
        'those of ${migration.name}):',
      );
    if (responses.isEmpty) {
      _out.writeln('  none');
    }
    for (final response in responses) {
      final status = response['status_code'];
      final error = response['error_msg'];
      _out.writeln(
        '  '
        '${response['timed_out'] == true ? 'timed out' : status ?? 'no answer'}'
        '${error == null ? '' : '  $error'}',
      );
      switch (status) {
        case 200 || 201 || 202 || 204:
          break;
        case 401:
          problems++;
          _out.writeln(
            '    401: the gateway of Edge Functions refused the call. Either '
            'put the legacy anon key (a JWT) into Vault as '
            '${migration.vaultName('anon_key')}, or deploy the function with '
            'verify_jwt = false ([functions.${migration.name}] in '
            'supabase/config.toml) when that key is a publishable key '
            '(sb_publishable_...)',
          );
        case 404:
          problems++;
          _out.writeln(
            '    404: the application refused the call: check that '
            '${migration.vaultName('secret')} in Vault equals its '
            'spring.supabase.scheduling.secret, that '
            '${migration.vaultName('url')} is its address, and that the '
            "database's clock is right",
          );
        case final int code when code >= 400:
          problems++;
        case null when error != null || response['timed_out'] == true:
          problems++;
      }
    }
    return problems == 0 ? 0 : 1;
  }

  static Future<ManagementApiResponse> _httpPost(
    Uri uri,
    Map<String, String> headers,
    String body,
  ) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(uri);
      headers.forEach(request.headers.set);
      request.write(body);
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      return ManagementApiResponse(response.statusCode, text);
    } finally {
      client.close();
    }
  }

  static String _canonical(String text) =>
      text.replaceAll(RegExp('[^A-Za-z0-9]'), '').toLowerCase();
}

final class _Failure implements Exception {
  const _Failure(this.message);

  final String message;
}

final class _Options {
  _Options({
    required this.name,
    required this.function,
    required this.output,
    required this.profiles,
    required this.check,
    required this.projectRef,
    required this.help,
  });

  factory _Options.parse(List<String> arguments) {
    String? function;
    String? server;
    String? output;
    String? profiles;
    String? projectRef;
    var check = false;
    var help = false;
    for (var i = 0; i < arguments.length; i++) {
      var argument = arguments[i];
      String? value;
      final equals = argument.indexOf('=');
      if (argument.startsWith('--') && equals > 0) {
        value = argument.substring(equals + 1);
        argument = argument.substring(0, equals);
      }
      String next() {
        if (value != null) {
          return value;
        }
        if (i + 1 >= arguments.length) {
          throw FormatException('$argument needs a value');
        }
        return arguments[++i];
      }

      switch (argument) {
        case '--function':
          function = next();
        case '--server':
          server = next();
        case '--output':
          output = next();
        case '--profiles':
          profiles = next();
        case '--project-ref':
          projectRef = next();
        case '--check':
          check = true;
        case '--help' || '-h':
          help = true;
        default:
          throw FormatException('Unknown argument: $argument');
      }
    }
    if (help) {
      return _Options(
        name: null,
        function: true,
        output: null,
        profiles: const [],
        check: false,
        projectRef: null,
        help: true,
      );
    }
    if ((function == null) == (server == null)) {
      throw const FormatException(
        'Give --function <name> (an Edge Function) or --server <name>',
      );
    }
    final name = function ?? server!;
    if (!PgCronSchedulesCommand._name.hasMatch(name)) {
      throw FormatException(
        "'$name' is not a name: letters, digits, _ and -, starting with a "
        'letter or a digit',
      );
    }
    if (!check && (output == null || output.trim().isEmpty)) {
      throw const FormatException(
        "Give --output <dir>: the project's migrations (supabase/migrations)",
      );
    }
    return _Options(
      name: name,
      function: function != null,
      output: output,
      profiles: [
        for (final profile in (profiles ?? '').split(','))
          if (profile.trim().isNotEmpty) profile.trim(),
      ],
      check: check,
      projectRef: projectRef,
      help: false,
    );
  }

  final String? name;
  final bool function;
  final String? output;
  final List<String> profiles;
  final bool check;
  final String? projectRef;
  final bool help;
}
