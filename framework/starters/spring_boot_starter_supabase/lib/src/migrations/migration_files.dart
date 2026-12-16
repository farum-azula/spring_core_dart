import 'dart:io';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/src/migrations/supabase_migration.dart';

/// Writes [migration] into [output] as `<time>_<name>.sql`, unless the
/// newest file the command wrote there already holds the same SQL: the
/// file written, or `null`.
///
/// The time is [now] (UTC, `yyyyMMddHHmmss`), or one second after the
/// newest migration of [output] when that one is later, so the new file
/// comes after every migration already there, whoever wrote it.
File? writeMigration(
  SupabaseMigration migration,
  Directory output, {
  DateTime? now,
}) {
  final files = [
    if (output.existsSync())
      for (final entity in output.listSync())
        if (entity is File && _migration.hasMatch(_name(entity))) entity,
  ]..sort((a, b) => _name(a).compareTo(_name(b)));
  final ours = files.where(_writtenByCommand).lastOrNull;
  if (ours != null && ours.readAsStringSync() == migration.sql) {
    return null;
  }
  var time = (now ?? DateTime.now()).toUtc();
  if (files.lastOrNull case final newest?) {
    final after = _timeOf(_name(newest)).add(const Duration(seconds: 1));
    if (after.isAfter(time)) {
      time = after;
    }
  }
  output.createSync(recursive: true);
  return File('${output.path}/${_stamp(time)}_${migration.name}.sql')
    ..writeAsStringSync(migration.sql);
}

/// Runs `dart run spring_boot_starter_supabase:migrations` with [args] in
/// the package [application] (the working directory unless given): reads
/// its `lib/resources/` with the profiles of `--profiles` and the
/// variables of [environment] (the process's unless given), as the
/// running application reads its configuration, and writes the migration
/// into `--output`. Returns the exit code: 0 when it wrote the file or
/// had nothing to write, 1 when a value cannot go into the SQL, 64 for
/// wrong arguments. What it did goes to [out].
Future<int> runMigrationsCommand(
  List<String> args, {
  Directory? application,
  Map<String, String>? environment,
  DateTime Function()? now,
  StringSink? out,
}) async {
  final sink = out ?? stdout;
  int usage(String problem) {
    sink
      ..writeln(problem)
      ..writeln(_usage);
    return 64;
  }

  final options = <String, String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--help' || arg == '-h') {
      sink.writeln(_usage);
      return 0;
    }
    if (!arg.startsWith('--')) {
      return usage('Unknown argument "$arg"');
    }
    final at = arg.indexOf('=');
    final key = at > 0 ? arg.substring(2, at) : arg.substring(2);
    if (!const {'output', 'profiles', 'resources'}.contains(key)) {
      return usage('Unknown option "--$key"');
    }
    if (at > 0) {
      options[key] = arg.substring(at + 1);
    } else if (i + 1 < args.length) {
      options[key] = args[++i];
    } else {
      return usage('"$arg" needs a value');
    }
  }
  final target = options['output'];
  if (target == null || target.trim().isEmpty) {
    return usage('--output names the directory of the migrations');
  }
  final root = (application ?? Directory.current).absolute;
  final profiles = [
    for (final profile in (options['profiles'] ?? '').split(','))
      if (profile.trim().isNotEmpty) profile.trim(),
  ];
  try {
    final configuration = readConfiguration(
      Directory(_resolve(root, options['resources'] ?? 'lib/resources')),
      profiles: profiles,
      environment: environment ?? Platform.environment,
    );
    final migration = SupabaseMigration.of(configuration);
    if (migration == null) {
      sink.writeln(
        'nothing to write: the configuration switches on none of the '
        "starter's tables (spring.task.scheduling.lock.registry: supabase, "
        'spring.ai.session.repository.supabase.enabled, '
        'spring.ai.vectorstore.supabase.enabled)',
      );
      return 0;
    }
    final output = Directory(_resolve(root, target));
    final file = writeMigration(migration, output, now: now?.call());
    if (file == null) {
      sink.writeln(
        'nothing to write: the newest migration of ${output.path} holds this '
        'SQL already',
      );
    } else {
      sink.writeln('Wrote ${file.path}');
    }
    return 0;
  } on ArgumentError catch (error) {
    sink.writeln('${error.message}');
    return 1;
  } on Exception catch (error) {
    sink.writeln('The configuration cannot be read: $error');
    return 1;
  }
}

/// The configuration of the files of [resources] (an application's
/// `lib/resources/`) with [profiles] and the variables of [environment]:
/// what the running application reads from its embedded resources, its
/// imports and placeholders included.
StandardEnvironment readConfiguration(
  Directory resources, {
  List<String> profiles = const [],
  Map<String, String> environment = const {},
}) {
  final files = <String, String>{
    if (resources.existsSync())
      for (final entity in resources.listSync(recursive: true))
        if (entity is File && _config.hasMatch(entity.path))
          entity.path
              .substring(resources.path.length + 1)
              .replaceAll(Platform.pathSeparator, '/'): entity
              .readAsStringSync(),
  };
  final configuration = StandardEnvironment(systemEnvironment: environment);
  ConfigDataEnvironment(
    configuration,
    resourceLoader: DefaultResourceLoader(
      protocolResolvers: [InMemoryProtocolResolver(Resources.prefix, files)],
    ),
    defaultLocations: const [
      'optional:${Resources.prefix}/;optional:${Resources.prefix}/config/',
    ],
    additionalProfiles: profiles,
  ).processAndApplySync();
  ConfigurationPropertySources.attach(configuration);
  return configuration;
}

const _usage = '''
Writes the SQL migration of the Supabase starter's tables that the
application's configuration switches on (the locks, the sessions, the
vector store), as the running application reads its configuration.

  dart run spring_boot_starter_supabase:migrations --output <dir> [options]

  --output      the directory of the migrations (supabase/migrations)
  --profiles    the profiles, comma-separated (prod)
  --resources   the configuration's directory (default: lib/resources)
''';

final _migration = RegExp(r'^\d{14}_.+\.sql$');
final _ours = RegExp(r'^\d{14}_spring_.+\.sql$');
final _config = RegExp(r'\.(ya?ml|properties)$');

String _name(File file) => file.uri.pathSegments.last;

bool _writtenByCommand(File file) =>
    _ours.hasMatch(_name(file)) &&
    file.readAsStringSync().startsWith(SupabaseMigration.header);

DateTime _timeOf(String name) => DateTime.utc(
  int.parse(name.substring(0, 4)),
  int.parse(name.substring(4, 6)),
  int.parse(name.substring(6, 8)),
  int.parse(name.substring(8, 10)),
  int.parse(name.substring(10, 12)),
  int.parse(name.substring(12, 14)),
);

String _stamp(DateTime time) => [
  time.year.toString().padLeft(4, '0'),
  for (final part in [
    time.month,
    time.day,
    time.hour,
    time.minute,
    time.second,
  ])
    part.toString().padLeft(2, '0'),
].join();

String _resolve(Directory root, String path) =>
    File(path).isAbsolute ? path : '${root.path}/$path';
