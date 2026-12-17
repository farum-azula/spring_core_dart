@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, the stores of the starter on a real project, through its
// gateway as the service role: the tables and functions of the migration
// the command wrote (stack/supabase/migrations/*_spring_*.sql: the locks,
// the sessions, the vector store of three dimensions). The locks and the
// sessions keep the same contracts as the other stores; the vector store
// finds by meaning in order, filtered, and its search uses the HNSW index.
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_supabase/ai.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import '../../spring_boot_starter_ai/test/session/session_repository_contract.dart';
import '../../spring_boot_starter_data/test/lock/lock_registry_contract.dart';
import 'stack_support.dart';

/// Vectors of three words.
final class _Words extends BatchingEmbeddingModel {
  static const _words = ['sand', 'sea', 'ship'];

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts)
      Float32List.fromList([
        for (final word in _words)
          RegExp(word).allMatches(text.toLowerCase()).length.toDouble() + 0.01,
      ]),
  ];
}

void main() {
  late StackApp server;

  setUpAll(() async {
    if (Stack.skip != null) {
      return;
    }
    Stack.require();
    server = await StackApp.start();
  });

  tearDownAll(() async {
    if (Stack.skip == null) {
      await server.close();
    }
  });

  group('the locks', skip: Stack.skip, () {
    // Each test of the contract on an empty table, as on the fake REST API
    // each one has a store of its own: the contract's keys are the same in
    // every test, and a test leaves its locks held.
    setUp(() async {
      final response = await server.credentials.asServiceRole(
        () => server.rest(
          HttpMethod.delete,
          '/spring_lock',
          query: {'lock_key': 'not.is.null'},
        ),
      );
      expect(response.statusCode, inInclusiveRange(200, 299));
    });

    lockRegistryContract(
      () async => SupabaseLockRegistry(
        http: server.http,
        credentials: server.credentials,
        idleBetweenTries: const Duration(milliseconds: 50),
      ),
    );
  });

  group('the sessions', skip: Stack.skip, () {
    sessionRepositoryContract(
      () => SupabaseSessionRepository(
        http: server.http,
        credentials: server.credentials,
      ),
    );

    test('a log longer than one answer of the REST API is read whole, in '
        'order', () async {
      final repository = SupabaseSessionRepository(
        http: server.http,
        credentials: server.credentials,
      );
      final session = await repository.save(
        Session(id: Stack.unique('long-')),
      );
      final events = [
        for (var i = 0; i < 1203; i++)
          SessionEvent(sessionId: session.id, message: UserMessage('m$i')),
      ];
      for (var from = 0; from < events.length; from += 400) {
        final version = await repository.getEventVersion(session.id);
        expect(
          await repository.appendEvents(
            session.id,
            events.sublist(from, (from + 400).clamp(0, events.length)),
            version,
          ),
          isTrue,
        );
      }
      final read = await repository.findEvents(session.id, EventFilter.all());
      expect(read, hasLength(1203));
      expect(read.last.message.text, 'm1202');
      expect([for (final e in read) e.id], [for (final e in events) e.id]);
      await repository.delete(session.id);
    });
  });

  group('the vector store', skip: Stack.skip, () {
    late SupabaseVectorStore store;
    final run = Stack.skip == null ? Stack.unique('run-') : '';
    const parse = FilterExpressionTextParser();

    setUpAll(() async {
      store = SupabaseVectorStore(
        _Words(),
        http: server.http,
        credentials: server.credentials,
        dimensions: 3,
      );
      await store.afterPropertiesSet();
      await store.add([
        Document('sand', id: '$run-a', metadata: {'run': run, 'year': 2020}),
        Document(
          'sand sea',
          id: '$run-b',
          metadata: {'run': run, 'year': 2021},
        ),
        Document('sea', id: '$run-c', metadata: {'run': run, 'year': 1999}),
        Document('ship', id: '$run-d', metadata: {'run': run}),
        Document('sand', id: '$run-e', metadata: {'run': run, 'lang': 'nl'}),
      ]);
    });

    tearDownAll(() async {
      await store.deleteWhere(parse.parse("run == '$run'"));
    });

    test('the closest first, at most top k, at least the threshold', () async {
      final found = await store.similaritySearch(
        SearchRequest(
          query: 'sand',
          topK: 3,
          similarityThreshold: 0.5,
          filterExpression: parse.parse("run == '$run'"),
        ),
      );
      expect([for (final d in found) d.id].take(2).toSet(), {
        '$run-a',
        '$run-e',
      });
      expect(found, hasLength(3));
      expect(found[2].id, '$run-b');
      final scores = [for (final d in found) d.score!];
      final descending = [...scores]..sort((a, b) => b.compareTo(a));
      expect(scores, orderedEquals(descending));
      expect(scores.last, greaterThanOrEqualTo(0.5));
      expect(found.first.metadata[DocumentMetadata.distance], closeTo(0, 1e-5));
    });

    test('the filters: comparisons, lists, missing keys and NOT', () async {
      Future<Set<String>> ids(String filter) async => {
        for (final d in await store.similaritySearch(
          SearchRequest(
            query: 'sand',
            topK: 10,
            filterExpression: parse.parse("run == '$run' AND ($filter)"),
          ),
        ))
          d.id.substring(run.length + 1),
      };
      expect(await ids('year >= 2020'), {'a', 'b'});
      expect(await ids('year < 2021'), {'a', 'c', 'd', 'e'});
      expect(await ids('year IN [1999, 2021]'), {'b', 'c'});
      expect(await ids('year NIN [1999, 2021]'), {'a', 'd', 'e'});
      expect(await ids("lang == 'nl'"), {'e'});
      expect(await ids("lang != 'nl'"), {'a', 'b', 'c', 'd'});
      expect(await ids('year IS NULL'), {'d', 'e'});
      expect(await ids('NOT (year >= 2020 OR lang IS NOT NULL)'), {'c', 'd'});
    });

    test('deleteWhere removes what the filter keeps', () async {
      final extra = '$run-x';
      await store.add([
        Document('sea', id: extra, metadata: {'run': run, 'gone': true}),
      ]);
      await store.deleteWhere(parse.parse("run == '$run' AND gone == true"));
      final left = await store.similaritySearch(
        SearchRequest(
          query: 'sea',
          topK: 10,
          filterExpression: parse.parse("run == '$run'"),
        ),
      );
      expect([for (final d in left) d.id], isNot(contains(extra)));
      expect(left, hasLength(5));
    });

    test(
      'the search function is inlined and its order uses the HNSW index',
      skip: Stack.skipDb,
      () async {
        final plan = await Stack.asDatabaseOwner((connection) async {
          await connection.begin();
          try {
            await connection.execute('set local enable_seqscan = off');
            final result = await connection.query(
              'explain (costs off) select * from '
              'public.match_vector_store(?::jsonb) limit 3',
              ['{"embedding":"[1,0,0]"}'],
            );
            return [for (final row in result.rows) '${row.values.first}'];
          } finally {
            await connection.rollback();
          }
        });
        expect(
          plan.join('\n'),
          allOf(
            contains('Index Scan using vector_store_embedding_idx'),
            isNot(contains('Function Scan')),
          ),
        );
      },
    );
  });
}
