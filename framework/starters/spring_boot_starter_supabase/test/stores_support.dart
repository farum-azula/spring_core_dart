// The databases of the fake PostgREST for the starter's stores (the
// locks, the sessions, the vector store): the tables and functions of the
// migration `dart run spring_boot_starter_supabase:migrations` writes,
// played in Dart, and the clients of the stores as the service role.
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'fake_postgrest.dart';
import 'support.dart';

/// The credentials of a server with the service role key.
SupabaseCredentials serviceCredentials() => DefaultSupabaseCredentials(
  properties: properties(serviceRole: true),
  authentication: () => null,
);

/// A client of [projectUrl] over [db] with [credentials].
SupabaseHttp storeHttp(FakePostgrest db, SupabaseCredentials credentials) =>
    SupabaseHttp(
      properties: properties(serviceRole: true),
      transport: db,
      credentials: credentials,
    );

/// The lock table [table] and its two functions, on the fake's clock.
List<FakeTable> lockTables({String table = 'spring_lock'}) => [
  FakeTable(
    table,
    const [
      FakeColumn('lock_key', FakeType.text),
      FakeColumn('holder', FakeType.text),
      FakeColumn('expires_at', FakeType.timestamptz),
    ],
    primaryKey: const ['lock_key'],
  ),
];

/// The functions of the lock table [table]: `<table>_acquire` and
/// `<table>_renew`, each one statement on the database's clock.
Map<String, FakeFunction> lockFunctions({String table = 'spring_lock'}) => {
  '${table}_acquire': (body, db) {
    final (key, holder, expires) = _lockArguments(body, db);
    final locks = db.table(table);
    final row = locks.rows.where((r) => r['lock_key'] == key).firstOrNull;
    if (row == null) {
      locks.rows.add({
        'lock_key': key,
        'holder': holder,
        'expires_at': expires,
      });
      return true;
    }
    if (row['holder'] == holder ||
        !(row['expires_at']! as DateTime).isAfter(db.clock())) {
      row
        ..['holder'] = holder
        ..['expires_at'] = expires;
      return true;
    }
    return false;
  },
  '${table}_renew': (body, db) {
    final (key, holder, expires) = _lockArguments(body, db);
    final row = db
        .table(table)
        .rows
        .where((r) => r['lock_key'] == key && r['holder'] == holder)
        .firstOrNull;
    if (row == null) {
      return false;
    }
    row['expires_at'] = expires;
    return true;
  },
};

(String, String, DateTime) _lockArguments(Object? body, FakePostgrest db) {
  final arguments = body! as Map<String, Object?>;
  final seconds = arguments['p_lease']! as num;
  return (
    arguments['p_key']! as String,
    arguments['p_holder']! as String,
    db.clock().add(Duration(microseconds: (seconds * 1e6).round())),
  );
}

/// A database with the lock table and its functions.
FakePostgrest lockDatabase({String table = 'spring_lock'}) => FakePostgrest(
  tables: lockTables(table: table),
  functions: lockFunctions(table: table),
);

/// The tables of the sessions: `ai_sessions` and `ai_session_events`.
List<FakeTable> sessionTables() => [
  FakeTable(
    'ai_sessions',
    const [
      FakeColumn('id', FakeType.text),
      FakeColumn('created_at', FakeType.timestamptz),
      FakeColumn('expires_at', FakeType.timestamptz, nullable: true),
      FakeColumn('metadata', FakeType.jsonb, defaultValue: _emptyObject),
      FakeColumn('attributes', FakeType.jsonb, defaultValue: _emptyObject),
    ],
    primaryKey: const ['id'],
  ),
  FakeTable(
    'ai_session_events',
    const [
      FakeColumn('session_id', FakeType.text),
      FakeColumn('version', FakeType.integer),
      FakeColumn('position', FakeType.integer),
      FakeColumn('event_id', FakeType.text),
      FakeColumn('event_type', FakeType.text),
      FakeColumn('message_type', FakeType.text, nullable: true),
      FakeColumn('message_content', FakeType.text, nullable: true),
      FakeColumn('payload', FakeType.text),
      FakeColumn('synthetic', FakeType.boolean, defaultValue: _false),
      FakeColumn('metadata', FakeType.jsonb, defaultValue: _emptyObject),
      FakeColumn('occurred_at', FakeType.timestamptz),
      FakeColumn('created_at', FakeType.timestamptz, defaultValue: _now),
    ],
    primaryKey: const ['session_id', 'version', 'position'],
    primaryKeyName: 'ai_session_events_version_key',
    unique: const {
      'ai_session_events_event_id_key': ['event_id'],
    },
    foreignKeys: const [
      FakeForeignKey(
        'ai_session_events_session_id_fkey',
        ['session_id'],
        'ai_sessions',
        ['id'],
      ),
    ],
  ),
];

Object? _emptyObject() => <String, Object?>{};
Object? _false() => false;
Object? _now() => DateTime.now().toUtc();

/// A database with the tables of the sessions.
FakePostgrest sessionDatabase({int maxRows = 1000}) =>
    FakePostgrest(tables: sessionTables(), maxRows: maxRows);

/// The vector table [table] and its search function `match_<table>`:
/// the rows with their score (1 - the cosine distance), the closest first.
FakePostgrest vectorDatabase({String table = 'vector_store'}) => FakePostgrest(
  tables: [
    FakeTable(
      table,
      const [
        FakeColumn('id', FakeType.text),
        FakeColumn('content', FakeType.text),
        FakeColumn('metadata', FakeType.jsonb, defaultValue: _emptyObject),
        FakeColumn('embedding', FakeType.vector),
      ],
      primaryKey: const ['id'],
    ),
  ],
  functions: {
    'match_$table': (body, db) {
      final text = (body! as Map<String, Object?>)['embedding']! as String;
      final query = Float32List.fromList([
        for (final part in text.substring(1, text.length - 1).split(','))
          double.parse(part),
      ]);
      final rows = [
        for (final row in db.table(table).rows)
          {
            'id': row['id'],
            'content': row['content'],
            'metadata': row['metadata'],
            'score':
                1 - _cosineDistance(query, row['embedding']! as Float32List),
          },
      ]..sort((a, b) => (b['score']! as num).compareTo(a['score']! as num));
      return rows;
    },
  },
  functionColumns: {
    'match_$table': {
      'id': FakeType.text,
      'content': FakeType.text,
      'metadata': FakeType.jsonb,
      'score': FakeType.float,
    },
  },
);

double _cosineDistance(Float32List a, Float32List b) {
  if (a.length != b.length) {
    throw StateError('different vector dimensions ${a.length} and ${b.length}');
  }
  var dot = 0.0;
  var na = 0.0;
  var nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  return 1 - dot / (math.sqrt(na) * math.sqrt(nb));
}

/// The `@AutoConfigurationModule(...)` of [module] in the starter's
/// auto-configuration library, its spaces squeezed.
String moduleAnnotation(String module) {
  final source = shipped(
    'lib/spring_auto_configuration.dart',
  ).replaceAll(RegExp(r'\s+'), ' ');
  final declaration = source.indexOf('final BeanModule $module');
  expect(declaration, greaterThan(0), reason: module);
  return source.substring(
    source.lastIndexOf('@AutoConfigurationModule(', declaration),
    declaration,
  );
}

/// The text of the file [path] of this package.
String shipped(String path) => shippedFile(path).readAsStringSync();

/// The file [path] of this package, wherever the tests are run from.
File shippedFile(String path) => File.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse(
      'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart',
    ),
  )!.resolve('../$path'),
);
