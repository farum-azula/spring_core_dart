@Tags(['supabase'])
library;

// The running application never writes the security of its database:
// no Vault, no pg_cron job, no pg_net call, no role, user, policy,
// function, extension, schema or table made or changed, no role taken,
// nothing granted or revoked, no security definer function, no call of
// the Management API. What changes the database's security is the
// migration, written by a command and applied by the deploy.
//
// Checked on the code the application's libraries reach (the import and
// export closure of the starter's three libraries, which holds neither
// command), on every request the stores and pg_cron's endpoint make
// through their whole work, and on the SQL the deploy applies (row-level
// security on every table, the service role alone granted, no function
// that runs as its owner). stack_security_test.dart checks the same on a
// real project.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_supabase/ai.dart';
import 'package:spring_boot_starter_supabase/migrations.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show MockServerHttpRequest, MockServerHttpResponse;
import 'package:test/test.dart';

import 'fake_postgrest.dart';
import 'stores_support.dart';

/// What no runtime code and no request of it does: each an action on the
/// database's security, not a word that may name one.
final _forbidden = <String, RegExp>{
  'a secret of the Vault': RegExp(r'\bvault\.[a-z_]+', caseSensitive: false),
  'a pg_cron job': RegExp(
    r'\bcron\.(schedule|unschedule|alter_job|schedule_in_database|job)\b',
    caseSensitive: false,
  ),
  'a call of pg_net': RegExp(
    r'\bnet\.http_(get|post|delete)\b',
    caseSensitive: false,
  ),
  'a change of a role, user, policy, function, extension, schema or table':
      RegExp(
        r'\b(create|alter|drop)\s+'
        r'(role|user|policy|function|extension|schema|table)\b',
        caseSensitive: false,
      ),
  'a role taken': RegExp(r'\bset\s+(local\s+)?role\b', caseSensitive: false),
  'a grant or a revoke': RegExp(
    r'\b(grant|revoke)\s+((all|select|insert|update|delete|truncate|'
    'references|trigger|usage|execute|create|connect|temporary|temp|'
    r'maintain)\b|[a-z_]+\s+(to|from)\s)',
    caseSensitive: false,
  ),
  'a security definer function': RegExp(
    r'security\s+definer',
    caseSensitive: false,
  ),
  'the Management API': RegExp(r'api\.supabase\.com', caseSensitive: false),
};

/// The libraries an application of the starter can import.
const _entryLibraries = [
  'lib/spring_boot_starter_supabase.dart',
  'lib/spring_auto_configuration.dart',
  'lib/ai.dart',
];

/// The package's files the entry libraries reach through their imports,
/// exports and parts, theirs included: the runtime code.
List<File> _runtimeSources() {
  final lib = shippedFile('lib/').uri;
  final directive = RegExp(
    r'''^\s*(?:import|export|part)\s+((?:'[^']*'|"[^"]*"|[^;'"])*);''',
    multiLine: true,
  );
  final quoted = RegExp('''['"]([^'"]+)['"]''');
  const own = 'package:spring_boot_starter_supabase/';
  final reached = <Uri>{};
  final pending = [for (final path in _entryLibraries) shippedFile(path).uri];
  while (pending.isNotEmpty) {
    final file = pending.removeLast();
    if (!reached.add(file)) {
      continue;
    }
    final source = File.fromUri(file).readAsStringSync();
    for (final match in directive.allMatches(source)) {
      for (final target in quoted.allMatches(match[1]!)) {
        final uri = target[1]!;
        if (uri.startsWith(own)) {
          pending.add(lib.resolve(uri.substring(own.length)));
        } else if (!uri.contains(':')) {
          pending.add(file.resolve(uri));
        }
      }
    }
  }
  return [for (final uri in reached) File.fromUri(uri)];
}

/// [source] without its comments: the documentation may say what the
/// deploy does; the code may not do it.
String _code(String source) => [
  for (final line in source.split('\n'))
    if (!line.trimLeft().startsWith('//')) line,
].join('\n');

/// The actions of [_forbidden] [text] holds, by what each is.
List<String> _actions(String text, {String? except}) => [
  for (final MapEntry(key: what, value: pattern) in _forbidden.entries)
    if (what != except)
      if (pattern.firstMatch(text) case final match?) '$what (${match[0]})',
];

/// The one file that takes a role: the SQL path's row-level security
/// (`spring.supabase.db.rls: user`), which steps down from the address's
/// user to the caller's role, as the REST API does. Which roles it takes
/// is a test of its own.
const _rlsHook = '/lib/src/data/supabase_rls.dart';
const _roleTaken = 'a role taken';

/// SQL without its comments, in lower case.
String _sql(String text) => [
  for (final line in text.split('\n'))
    if (!line.trimLeft().startsWith('--')) line.toLowerCase(),
].join('\n');

final class _Words extends BatchingEmbeddingModel {
  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts)
      Float32List.fromList([text.length.toDouble(), 1, 0.5]),
  ];
}

/// Keeps the work handed to it, as a function's `waitUntil` does.
final class _KeptWork implements BackgroundWorkTracker {
  final _work = <Future<void>>[];

  @override
  void track(Future<void> work) => _work.add(work);

  Future<void> settle() async {
    while (_work.isNotEmpty) {
      final pending = List.of(_work);
      _work.clear();
      await Future.wait(pending);
    }
  }
}

/// Checks that each of [requests] goes to the project's REST API, as the
/// service role, to one of [allowed], and does none of [_forbidden].
void _expectOnly(List<FakeRequest> requests, Set<String> allowed) {
  expect(requests, isNotEmpty);
  for (final request in requests) {
    expect(request.url.path, startsWith('/rest/v1/'), reason: '$request');
    expect(allowed, contains(request.resource), reason: '$request');
    for (final header in ['Accept-Profile', 'Content-Profile']) {
      expect(request.headers[header] ?? 'public', 'public', reason: '$request');
    }
    expect(request.headers['apikey'], 'service-key', reason: '$request');
    expect(
      request.headers['Authorization'] ?? 'Bearer service-key',
      'Bearer service-key',
      reason: '$request',
    );
    expect(
      _actions('${request.url} ${request.body ?? ''}'),
      isEmpty,
      reason: '$request',
    );
  }
}

void main() {
  group('the runtime code', () {
    final sources = _runtimeSources();

    test('is what the libraries reach: neither command, nor what only they '
        'use', () {
      final paths = [
        for (final file in sources) file.uri.path,
      ];
      expect(paths.length, greaterThan(20));
      expect(paths, contains(endsWith('/supabase_session_repository.dart')));
      expect(
        paths,
        contains(endsWith('/pg_cron_scheduled_task_endpoint.dart')),
      );
      expect(paths, contains(endsWith('/supabase_lock_registry.dart')));
      for (final path in paths) {
        expect(path, isNot(contains('/lib/src/migrations/')));
        expect(path, isNot(contains('/lib/src/scheduling/command/')));
        expect(path, isNot(endsWith('/lib/migrations.dart')));
      }
    });

    test('does nothing to the security of the database outside its '
        'comments', () {
      for (final file in sources) {
        expect(
          _actions(
            _code(file.readAsStringSync()),
            except: file.uri.path.endsWith(_rlsHook) ? _roleTaken : null,
          ),
          isEmpty,
          reason: file.path,
        );
      }
    });

    test("takes no role but the REST API's anon and authenticated, on the "
        'SQL path with spring.supabase.db.rls: user, and gives it back', () {
      final code = _code(
        sources
            .singleWhere((file) => file.uri.path.endsWith(_rlsHook))
            .readAsStringSync(),
      );
      expect(
        _forbidden[_roleTaken]!.allMatches(code).map((m) => m[0]),
        ['set local role', 'set role'],
      );
      expect(code, contains("local ? 'set local role' : 'set role'"));
      expect(
        RegExp(r"'\$scope (\w+)'").allMatches(code).map((m) => m[1]),
        ['anon', 'authenticated'],
      );
      expect(code, contains("execute('reset role')"));
    });

    test('the checks find each action they look for', () {
      for (final action in [
        "select vault.create_secret('x', 'y')",
        "select cron.schedule('a', '* * * * *', 'select 1')",
        'select cron.unschedule(1)',
        'select * from cron.job',
        "select net.http_post(url := 'https://example.org')",
        'create role reporter',
        'drop policy p on t',
        'alter function f() owner to postgres',
        'create extension pg_net',
        'create schema s',
        'drop table t',
        'set local role postgres',
        'set role service_role',
        'grant select on t to anon',
        'grant service_role to authenticator',
        'revoke all on t from public',
        'create function f() returns void security definer as',
        'https://api.supabase.com/v1/projects/x/database/query',
      ]) {
        expect(_actions(action), isNotEmpty, reason: action);
      }
      for (final words in [
        'the vault keeps the secret',
        'pg_cron calls the function',
        'the deploy grants it',
        'the caller needs the grant of update on the table',
        'a role of the user',
      ]) {
        expect(_actions(words), isEmpty, reason: words);
      }
    });
  });

  group('the requests of the runtime code', () {
    test('the stores, through all of their work, call their own tables and '
        'functions and nothing else', () async {
      final credentials = serviceCredentials();
      final locks = lockDatabase();
      final sessions = sessionDatabase();
      final vectors = vectorDatabase();

      final registry = SupabaseLockRegistry(
        http: storeHttp(locks, credentials),
        credentials: credentials,
      );
      final lock = registry.obtain('job');
      await lock.tryLock(lease: const Duration(minutes: 1));
      await lock.renew(const Duration(minutes: 2));
      await lock.unlock();

      final repository = SupabaseSessionRepository(
        http: storeHttp(sessions, credentials),
        credentials: credentials,
      );
      final session = await repository.save(
        Session(
          id: 's',
          expiresAt: DateTime.utc(2000),
          metadata: {'principalName': 'ada'},
        ),
      );
      await repository.saveIfAbsent(Session(id: 't'));
      await repository.appendEvent(
        SessionEvent(sessionId: session.id, message: UserMessage('hi')),
      );
      await repository.appendEvents(session.id, [
        SessionEvent(sessionId: session.id, message: UserMessage('there')),
      ], 1);
      await repository.findEvents(session.id, EventFilter.all());
      await repository.findByMetadata('principalName', 'ada');
      await repository.getEventVersion(session.id);
      await repository.findById(session.id);
      await repository.deleteExpiredSessions(DateTime.utc(2001));
      await repository.delete('t');

      final store = SupabaseVectorStore(
        _Words(),
        http: storeHttp(vectors, credentials),
        credentials: credentials,
        dimensions: 3,
      );
      await store.add([
        Document('sand', id: 'a', metadata: {'year': 1}),
      ]);
      await store.similaritySearch(
        SearchRequest(
          query: 'sand',
          filterExpression: const FilterExpressionTextParser().parse(
            'year == 1',
          ),
        ),
      );
      await store.delete(['a']);
      await store.deleteWhere(
        const FilterExpressionTextParser().parse('year == 1'),
      );

      final requests = [
        ...locks.requests,
        ...sessions.requests,
        ...vectors.requests,
      ];
      expect(requests.length, greaterThan(15));
      _expectOnly(requests, {
        'spring_lock',
        'rpc/spring_lock_acquire',
        'rpc/spring_lock_renew',
        'ai_sessions',
        'ai_session_events',
        'vector_store',
        'rpc/match_vector_store',
      });
    });

    test("pg_cron's endpoint, through a signed call, the same call again "
        "and a bad signature, asks the lock table's functions alone, as the "
        'service role', () async {
      const secret = '0123456789abcdef0123456789abcdef';
      final credentials = serviceCredentials();
      final database = lockDatabase();
      final runs = <String>[];
      final tasks = PgCronTaskScheduler();
      tasks.register(
        () => runs.add('report'),
        ScheduledTaskDefinition(
          id: 'jobs.report',
          name: 'Jobs.report',
          beanName: 'jobs',
          methodName: 'report',
          trigger: CronTrigger(CronExpression.parse('0 * * * * *'), utc: true),
          scheduler: tasks,
        ),
      );
      final work = _KeptWork();
      final endpoint = PgCronScheduledTaskEndpoint(
        tasks: tasks,
        secret: secret,
        locks: SupabaseLockRegistry(
          http: storeHttp(database, credentials),
          credentials: credentials,
        ),
        work: work,
      );
      final slot = ScheduledTaskSignature.slotText(
        DateTime.now().toUtc().copyWith(
          second: 0,
          millisecond: 0,
          microsecond: 0,
        ),
      );
      Future<int> call(String signature) async {
        final request =
            MockServerHttpRequest(
                HttpMethod.post,
                '/_spring/scheduled/jobs.report',
              )
              ..headers.set(PgCronScheduledTaskEndpoint.slotHeader, slot)
              ..headers.set(
                PgCronScheduledTaskEndpoint.signatureHeader,
                signature,
              );
        final handler = await endpoint.getHandler(request);
        if (handler == null) {
          return 404;
        }
        final response = MockServerHttpResponse();
        await handler.handle(request, response);
        await work.settle();
        return response.statusCode;
      }

      final signature = ScheduledTaskSignature(
        secret,
      ).sign('jobs.report', slot);
      final signed = await call(signature);
      final again = await call(signature);
      final forged = await call('0' * 64);
      expect([signed, again, forged], [202, 202, 404]);
      expect(runs, ['report']);
      expect(
        database.requests.map((request) => request.resource),
        contains('rpc/spring_lock_acquire'),
      );
      _expectOnly(database.requests, {
        'spring_lock',
        'rpc/spring_lock_acquire',
        'rpc/spring_lock_renew',
      });
    });
  });

  group('the SQL of the migration', () {
    final migration = SupabaseMigration.of(
      StandardEnvironment(systemEnvironment: const {})
        ..propertySources.addFirst(
          const MapPropertySource('all', {
            'spring.task.scheduling.lock.enabled': 'true',
            'spring.task.scheduling.lock.registry': 'supabase',
            'spring.ai.session.enabled': 'true',
            'spring.ai.session.repository.supabase.enabled': 'true',
            'spring.ai.vectorstore.supabase.enabled': 'true',
            'spring.ai.vectorstore.supabase.dimensions': '3',
          }),
        ),
    )!;
    final code = _sql(migration.sql);

    test('has no security definer function and makes no role', () {
      expect(code, isNot(contains('security definer')));
      expect(code, isNot(matches(RegExp(r'\b(create|alter)\s+role\b'))));
      expect(code, isNot(contains('vault')));
      final functions = RegExp(
        r'create or replace function ([\w.]+)\(',
      ).allMatches(code).map((m) => m[1]!).toList();
      expect(functions, [
        'public.spring_lock_acquire',
        'public.spring_lock_renew',
        'public.match_vector_store',
      ]);
      expect(
        RegExp('security invoker').allMatches(code),
        hasLength(functions.length),
      );
    });

    test('grants nothing to anon, authenticated or public', () {
      for (final grant in RegExp(
        'grant [^;]+;',
      ).allMatches(code).map((m) => m[0]!)) {
        expect(grant, endsWith(' to service_role;'), reason: grant);
      }
      expect(
        code,
        isNot(matches(RegExp(r'grant [^;]* to (anon|authenticated|public)\b'))),
      );
    });

    test('turns row-level security on for every table it makes, and grants '
        'it to the service role alone', () {
      final tables = RegExp(
        r'create table if not exists ([\w.]+)',
      ).allMatches(code).map((m) => m[1]!).toList();
      expect(tables, [
        'public.spring_lock',
        'public.ai_sessions',
        'public.ai_session_events',
        'public.vector_store',
      ]);
      for (final table in tables) {
        expect(
          code,
          contains('alter table $table enable row level security;'),
          reason: table,
        );
        expect(
          code,
          contains(
            'revoke all on table $table from public, anon, '
            'authenticated;',
          ),
          reason: table,
        );
        expect(code, contains(' on table $table to service_role;'));
      }
    });

    test('takes the functions from public, anon and authenticated, and gives '
        'them to the service role', () {
      for (final function in [
        'public.spring_lock_acquire(text, text, double precision)',
        'public.spring_lock_renew(text, text, double precision)',
        'public.match_vector_store(jsonb)',
      ]) {
        expect(
          code,
          contains(
            'revoke all on function $function from public, anon, '
            'authenticated;',
          ),
          reason: function,
        );
        expect(
          code,
          contains('grant execute on function $function to service_role;'),
          reason: function,
        );
      }
    });

    test('schedules one job of its own, the deletion of the expired '
        'sessions, at deploy time', () {
      final schedules = RegExp(
        r'cron\.schedule\(([^;]+)\);',
      ).allMatches(code).map((m) => m[1]!).toList();
      expect(schedules, hasLength(1));
      expect(schedules.single, contains("'spring_ai_sessions_expired'"));
      expect(
        schedules.single,
        contains('delete from public.ai_sessions where expires_at < now()'),
      );
    });
  });

  group('the SQL of lib/sql/rate_limit.sql', () {
    final code = _sql(shipped('lib/sql/rate_limit.sql'));
    const function =
        'public.rate_limit_acquire(text, double precision, double precision, '
        'double precision)';

    test('its function runs as its caller, on an empty search path, and '
        'makes no role', () {
      expect(code, isNot(contains('security definer')));
      expect(
        RegExp('create or replace function').allMatches(code),
        hasLength(1),
      );
      expect(code, contains('security invoker'));
      expect(code, contains("set search_path = ''"));
      expect(code, isNot(matches(RegExp(r'\b(create|alter)\s+role\b'))));
    });

    test('turns row-level security on for its table, takes the table and '
        'the function from public, anon and authenticated, and grants them '
        'to the service role alone', () {
      expect(
        code,
        contains('alter table public.rate_limit enable row level security;'),
      );
      expect(
        code,
        contains(
          'revoke all on table public.rate_limit from public, anon, '
          'authenticated;',
        ),
      );
      expect(
        code,
        contains(
          'grant select, insert, update, delete on table public.rate_limit '
          'to service_role;',
        ),
      );
      expect(
        code.replaceAll(RegExp(r'\s+'), ' '),
        allOf(
          contains(
            'revoke all on function $function from public, anon, '
            'authenticated;',
          ),
          contains('grant execute on function $function to service_role;'),
        ),
      );
      for (final grant in RegExp(
        'grant [^;]+;',
      ).allMatches(code).map((m) => m[0]!)) {
        expect(grant, endsWith(' to service_role;'), reason: grant);
      }
    });
  });
}
