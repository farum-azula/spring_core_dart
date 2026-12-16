@Tags(['supabase'])
library;

// The running application never writes the security of its database:
// no Vault, no pg_cron, no roles or grants, no security definer function
// it could call for that. What changes the database's security is the
// migration, written by the command and applied by the deploy. Checked on
// the sources of the runtime code, on every request the stores make
// through their whole work, and on the SQL of the migration (row-level
// security on every table, the service role alone granted).
// stack_security_test.dart checks the same on a real project.
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_supabase/ai.dart';
import 'package:spring_boot_starter_supabase/migrations.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'stores_support.dart';

/// What no runtime code names: the Vault, pg_cron, roles, grants, and
/// functions that run as their owner.
final _forbidden = <String, RegExp>{
  'the Vault': RegExp(r'\bvault\b', caseSensitive: false),
  'pg_cron': RegExp(r'\bcron\.|\bpg_cron\b', caseSensitive: false),
  'a role': RegExp(r'\b(create|alter|drop)\s+role\b', caseSensitive: false),
  'a grant': RegExp(
    r'\b(grant|revoke)\s+(select|insert|update|delete|all|execute|usage|'
    r'references|trigger|truncate)\b',
    caseSensitive: false,
  ),
  'a security definer function': RegExp(
    r'security\s+definer',
    caseSensitive: false,
  ),
  'the catalog': RegExp(r'\bpg_catalog\b|\bpg_authid\b', caseSensitive: false),
};

/// The runtime code: the package's Dart libraries but the migrations'
/// (the command and the SQL it writes are deploy time) and the generated
/// ones.
List<File> _runtimeSources() {
  final lib = Directory.fromUri(shippedFile('lib/').uri);
  return [
    for (final entity in lib.listSync(recursive: true))
      if (entity is File &&
          entity.path.endsWith('.dart') &&
          !entity.path.contains(
            '${Platform.pathSeparator}spring_gen'
            '${Platform.pathSeparator}',
          ) &&
          !entity.path.contains(
            '${Platform.pathSeparator}migrations'
            '${Platform.pathSeparator}',
          ) &&
          !entity.path.endsWith('${Platform.pathSeparator}migrations.dart'))
        entity,
  ];
}

/// [source] without its comments: the documentation may say what the
/// deploy does; the code may not do it.
String _code(String source) => [
  for (final line in source.split('\n'))
    if (!line.trimLeft().startsWith('//')) line,
].join('\n');

final class _Words extends BatchingEmbeddingModel {
  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts)
      Float32List.fromList([text.length.toDouble(), 1, 0.5]),
  ];
}

void main() {
  group('the runtime code', () {
    test('names neither the Vault nor pg_cron, roles, grants, the catalog '
        'or security definer functions outside its comments', () {
      final sources = _runtimeSources();
      expect(sources.length, greaterThan(20));
      expect(
        sources.map((f) => f.path),
        contains(endsWith('supabase_session_repository.dart')),
      );
      for (final file in sources) {
        final text = _code(file.readAsStringSync());
        for (final MapEntry(key: what, value: pattern) in _forbidden.entries) {
          expect(
            pattern.hasMatch(text),
            isFalse,
            reason: '${file.path} names $what',
          );
        }
      }
    });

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

      final allowed = {
        'spring_lock',
        'rpc/spring_lock_acquire',
        'rpc/spring_lock_renew',
        'ai_sessions',
        'ai_session_events',
        'vector_store',
        'rpc/match_vector_store',
      };
      final requests = [
        ...locks.requests,
        ...sessions.requests,
        ...vectors.requests,
      ];
      expect(requests.length, greaterThan(15));
      for (final request in requests) {
        expect(request.url.path, startsWith('/rest/v1/'), reason: '$request');
        expect(allowed, contains(request.resource), reason: '$request');
        for (final header in ['Accept-Profile', 'Content-Profile']) {
          expect(
            request.headers[header] ?? 'public',
            'public',
            reason: '$request',
          );
        }
        final text = '${request.url} ${request.body ?? ''}';
        for (final MapEntry(key: what, value: pattern) in _forbidden.entries) {
          expect(
            pattern.hasMatch(text),
            isFalse,
            reason: '$request names $what',
          );
        }
        expect(request.headers['apikey'], 'service-key', reason: '$request');
      }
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
    final code = [
      for (final line in migration.sql.split('\n'))
        if (!line.trimLeft().startsWith('--')) line.toLowerCase(),
    ].join('\n');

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
}
