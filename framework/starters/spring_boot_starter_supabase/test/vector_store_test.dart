@Tags(['supabase'])
library;

// SupabaseVectorStore: the filters of Spring AI's grammar as PostgREST's
// logic trees (each operator, the keys and values that need quoting, and
// the same documents found as the in-memory store finds), the calls of a
// search, an upsert and the deletes (as the service role), the length of
// the vectors checked at the start, the store an application with
// spring.ai.vectorstore.supabase.enabled gets, and its build switch.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_supabase/ai.dart';
import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart'
    show springBootStarterSupabaseVectorStoreAutoConfiguration;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';
import 'fake_postgrest.dart';
import 'stores_support.dart';

/// Vectors of three words: how often each appears, plus a little so no
/// vector is zero.
final class _Words extends BatchingEmbeddingModel {
  _Words({this.size = 3});

  final int size;

  static const _words = ['sand', 'sea', 'ship', 'spice', 'whale'];

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts)
      Float32List.fromList([
        for (final word in _words.take(size))
          RegExp(word).allMatches(text.toLowerCase()).length.toDouble() + 0.01,
      ]),
  ];
}

const _filters = FilterExpressionTextParser();
const _converter = PostgrestFilterExpressionConverter();

String _tree(String filter) => _converter.convert(_filters.parse(filter));

void main() {
  group('the filters as logic trees of the REST API', () {
    test('a comparison with text reads the value as text, and a key without '
        'a value never passes', () {
      expect(
        _tree("country == 'NL'"),
        'and(metadata->>country.not.is.null,metadata->>country.eq."NL")',
      );
      expect(
        _tree("country != 'NL'"),
        'or(metadata->>country.is.null,metadata->>country.neq."NL")',
      );
      expect(
        _tree("country > 'NL'"),
        'and(metadata->>country.not.is.null,metadata->>country.gt."NL")',
      );
      expect(
        _tree("country <= 'NL'"),
        'or(metadata->>country.is.null,metadata->>country.lte."NL")',
      );
    });

    test('numbers and bools compare as JSON, by their kind', () {
      expect(
        _tree('year >= 2020'),
        'and(metadata->>year.not.is.null,metadata->year.gte."2020")',
      );
      expect(
        _tree('year < 1900.5'),
        'or(metadata->>year.is.null,metadata->year.lt."1900.5")',
      );
      expect(
        _tree('draft == true'),
        'and(metadata->>draft.not.is.null,metadata->draft.eq."true")',
      );
    });

    test('IN is any of its values, NIN none of them', () {
      expect(
        _tree("genre IN ['drama', 'poetry']"),
        'or(and(metadata->>genre.not.is.null,metadata->>genre.eq."drama"),'
        'and(metadata->>genre.not.is.null,metadata->>genre.eq."poetry"))',
      );
      expect(
        _tree('year NIN [2020, 2021]'),
        'and(or(metadata->>year.is.null,metadata->year.neq."2020"),'
        'or(metadata->>year.is.null,metadata->year.neq."2021"))',
      );
    });

    test('IS NULL and IS NOT NULL ask whether the key has a value', () {
      expect(_tree('author IS NULL'), 'metadata->>author.is.null');
      expect(_tree('author IS NOT NULL'), 'metadata->>author.not.is.null');
    });

    test('AND, OR and NOT nest as the expression does', () {
      expect(
        _tree("year >= 2020 AND (country == 'NL' OR NOT draft == true)"),
        'and(and(metadata->>year.not.is.null,metadata->year.gte."2020"),'
        'or(and(metadata->>country.not.is.null,metadata->>country.eq."NL"),'
        'not.and(and(metadata->>draft.not.is.null,'
        'metadata->draft.eq."true"))))',
      );
    });

    test('a key that is not a plain name is quoted; quotes and backslashes '
        'in values are escaped', () {
      expect(
        _tree("'author name' == 'O\\'Neil \"Jr\" \\\\'"),
        [
          'and(metadata->>"author name".not.is.null,',
          'metadata->>"author name".eq."O\'Neil \\"Jr\\" \\\\")',
        ].join(),
      );
      expect(
        _tree("book.title == 'Dune'"),
        'and(metadata->>"book.title".not.is.null,'
        'metadata->>"book.title".eq."Dune")',
      );
    });

    test('a key with a double quote or a backslash is refused', () {
      for (final key in ['a"b', r'a\b']) {
        expect(
          () => _converter.convert(const FilterExpressionBuilder().eq(key, 1)),
          throwsArgumentError,
          reason: key,
        );
      }
    });

    test('a date compares as its text in UTC, as Spring AI writes it', () {
      final at = DateTime.utc(2026, 11, 29, 12);
      expect(
        _converter.convert(
          const FilterExpressionBuilder().gte('published', at),
        ),
        'and(metadata->>published.not.is.null,'
        'metadata->>published.gte."2026-11-29T12:00:00Z")',
      );
    });

    test('a number that is no number (NaN, infinity) is refused', () {
      expect(
        () => _converter.convert(
          const FilterExpressionBuilder().gt('score', double.nan),
        ),
        throwsArgumentError,
      );
    });

    group('the documents found are those the in-memory store finds', () {
      final documents = [
        Document('sand', id: 'a', metadata: {'country': 'NL', 'year': 2020}),
        Document('sea', id: 'b', metadata: {'country': 'BE', 'year': 2021}),
        Document('ship', id: 'c', metadata: {'country': 'NL', 'draft': true}),
        Document('spice', id: 'd', metadata: {'year': 1999, 'draft': false}),
        Document('whale', id: 'e', metadata: {'author name': 'Ann'}),
        Document('sand sea', id: 'f', metadata: {'country': null}),
      ];
      const filters = [
        "country == 'NL'",
        "country != 'NL'",
        "country > 'BE'",
        "country <= 'NL'",
        'year >= 2020',
        'year < 2021',
        'year != 2020',
        "country IN ['NL', 'BE']",
        "country NIN ['NL']",
        'year NIN [2020, 1999]',
        'draft == true',
        'draft != true',
        'country IS NULL',
        'country IS NOT NULL',
        "NOT country == 'NL'",
        "NOT (year >= 2020 OR country == 'BE')",
        "year >= 2000 AND country == 'NL' OR draft == false",
        "'author name' == 'Ann'",
        "NOT 'author name' != 'Ann'",
      ];

      late SimpleVectorStore memory;
      late SupabaseVectorStore supabase;

      setUpAll(() async {
        final model = _Words();
        memory = SimpleVectorStore(model);
        await memory.add(documents);
        final credentials = serviceCredentials();
        supabase = SupabaseVectorStore(
          model,
          http: storeHttp(vectorDatabase(), credentials),
          credentials: credentials,
          dimensions: 3,
        );
        await supabase.add(documents);
      });

      for (final filter in filters) {
        test(filter, () async {
          final request = SearchRequest(
            query: 'sand',
            topK: 10,
            filterExpression: _filters.parse(filter),
          );
          final expected = [
            for (final d in await memory.similaritySearch(request)) d.id,
          ];
          final found = [
            for (final d in await supabase.similaritySearch(request)) d.id,
          ];
          expect(found, unorderedEquals(expected));
        });
      }
    });
  });

  group('the calls', () {
    late FakePostgrest db;
    late SupabaseVectorStore store;

    SupabaseVectorStore over(
      FakePostgrest database, {
      String table = 'vector_store',
      int? dimensions = 3,
      EmbeddingModel? model,
    }) {
      final credentials = serviceCredentials();
      return SupabaseVectorStore(
        model ?? _Words(),
        http: storeHttp(database, credentials),
        credentials: credentials,
        table: table,
        dimensions: dimensions,
      );
    }

    setUp(() {
      db = vectorDatabase();
      store = over(db);
    });

    test('add is one upsert of the documents with their vectors as '
        'text', () async {
      await store.add([
        Document('sand', id: 'a', metadata: {'country': 'NL'}),
        Document('sea', id: 'b'),
      ]);
      expect(db.requests, hasLength(1));
      final upsert = db.requests.single;
      expect(upsert.method, HttpMethod.post);
      expect(upsert.resource, 'vector_store');
      expect(upsert.parameters, contains('on_conflict=id'));
      expect(upsert.prefers('resolution=merge-duplicates'), isTrue);
      expect(upsert.prefers('return=minimal'), isTrue);
      final rows = (jsonDecode(upsert.body!) as List<Object?>)
          .cast<Map<String, Object?>>();
      expect(rows.first, {
        'id': 'a',
        'content': 'sand',
        'metadata': {'country': 'NL'},
        'embedding':
            '[1.0099999904632568,0.009999999776482582,'
            '0.009999999776482582]',
      });
      await store.add([Document('sand sand', id: 'a')]);
      expect(db.table('vector_store').rows, hasLength(2));
      expect(db.table('vector_store').rows.first['content'], 'sand sand');
    });

    test('a search is one call of match_vector_store: the vector in the '
        'body, top k as the limit, the threshold and the filter on its '
        'rows', () async {
      await store.add([
        Document('sand', id: 'a', metadata: {'country': 'NL'}),
        Document('sand sea', id: 'b', metadata: {'country': 'NL'}),
        Document('sea', id: 'c', metadata: {'country': 'NL'}),
        Document('sand', id: 'd', metadata: {'country': 'BE'}),
      ]);
      final before = db.requests.length;
      final found = await store.similaritySearch(
        SearchRequest(
          query: 'sand',
          topK: 2,
          similarityThreshold: 0.5,
          filterExpression: _filters.parse("country == 'NL'"),
        ),
      );
      final call = db.requests.sublist(before).single;
      expect(call.method, HttpMethod.post);
      expect(call.resource, 'rpc/match_vector_store');
      expect(jsonDecode(call.body!), {
        'embedding':
            '[1.0099999904632568,0.009999999776482582,'
            '0.009999999776482582]',
      });
      expect(call.parameters, [
        'score=gte.0.5',
        'and=(and(metadata->>country.not.is.null,metadata->>country.eq."NL"))',
        'limit=2',
      ]);
      expect([for (final d in found) d.id], ['a', 'b']);
      expect(found.first.score, closeTo(1, 1e-6));
      expect(
        found.first.metadata[DocumentMetadata.distance],
        closeTo(0, 1e-6),
      );
      expect(found.first.metadata['country'], 'NL');
      expect(found[1].score, lessThan(found.first.score!));
    });

    test('a search for no documents asks nothing', () async {
      expect(
        await store.similaritySearch(const SearchRequest(query: 'x', topK: 0)),
        isEmpty,
      );
      expect(db.requests, isEmpty);
    });

    test('delete removes the documents of the ids in calls of at most '
        '${SupabaseVectorStore.maxIdsPerDelete} ids', () async {
      final ids = [for (var i = 0; i < 250; i++) 'id-$i'];
      await store.add([for (final id in ids) Document('sand', id: id)]);
      final before = db.requests.length;
      await store.delete(ids.sublist(0, 201));
      final calls = db.requests.sublist(before);
      expect(calls, hasLength(3));
      expect(calls.every((c) => c.method == HttpMethod.delete), isTrue);
      final first = calls.first.query.single;
      expect(first.key, 'id');
      expect(first.value, startsWith('in.("id-0","id-1",'));
      expect(db.table('vector_store').rows, hasLength(49));
    });

    test('deleteWhere removes the documents the filter keeps, in one '
        'call', () async {
      await store.add([
        Document('sand', id: 'a', metadata: {'year': 2020}),
        Document('sea', id: 'b', metadata: {'year': 1999}),
        Document('ship', id: 'c'),
      ]);
      final before = db.requests.length;
      await store.deleteWhere(_filters.parse('year < 2000'));
      final call = db.requests.sublist(before).single;
      expect(call.method, HttpMethod.delete);
      expect(call.parameters, [
        'and=(or(metadata->>year.is.null,metadata->year.lt."2000"))',
      ]);
      expect(
        [for (final row in db.table('vector_store').rows) row['id']],
        [
          'a',
        ],
      );
    });

    test('every call is made as the service role, whoever asks', () async {
      await asUser('alice', () async {
        await store.add([Document('sand', id: 'a')]);
        await store.similaritySearch(const SearchRequest(query: 'sand'));
        await store.delete(['a']);
        await store.deleteWhere(_filters.parse("country == 'NL'"));
      });
      expect(db.requests, hasLength(4));
      for (final request in db.requests) {
        expect(request.headers['apikey'], 'service-key', reason: '$request');
      }
    });

    test('another table: its search function is named after it', () async {
      db = vectorDatabase(table: 'articles');
      store = over(db, table: 'articles');
      expect(store.searchFunction, 'match_articles');
      await store.add([Document('sand', id: 'a')]);
      expect(
        await store.similaritySearch(const SearchRequest(query: 'sand')),
        hasLength(1),
      );
      expect(db.requests.last.resource, 'rpc/match_articles');
    });

    test('a table name that is no name is refused', () {
      for (final table in ['', 'a b', 'x;drop', '1st', 'a"b']) {
        expect(
          () => over(db, table: table),
          throwsArgumentError,
          reason: table,
        );
      }
    });

    test('a vector of another length than the dimensions is refused before '
        'any call, naming spring.ai.vectorstore.supabase.dimensions', () async {
      store = over(db, model: _Words(size: 2));
      await expectLater(
        store.add([Document('sand', id: 'a')]),
        throwsA(
          isA<ArgumentError>().having(
            (e) => '${e.message}',
            'message',
            contains('spring.ai.vectorstore.supabase.dimensions'),
          ),
        ),
      );
      expect(db.requests, isEmpty);
    });

    test('a project without the migration: the error names the function and '
        'the command that writes it', () async {
      store = over(FakePostgrest());
      await expectLater(
        store.similaritySearch(const SearchRequest(query: 'sand')),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('match_vector_store'),
              contains('dart run spring_boot_starter_supabase:migrations'),
              contains('spring.ai.vectorstore.supabase.enabled'),
            ),
          ),
        ),
      );
    });

    test('the observations name pgvector, the table and the cosine', () {
      final context = store.observationContext(
        VectorStoreObservationOperation.query,
      );
      expect(context.databaseSystem, VectorStoreProvider.pgVector.value);
      expect(context.collectionName, 'vector_store');
      expect(
        context.similarityMetric,
        VectorStoreSimilarityMetric.cosine.value,
      );
      expect(context.dimensions, 3);
    });

    group('the dimensions at the start', () {
      test("without dimensions, the model's", () async {
        store = over(db, dimensions: null);
        await store.afterPropertiesSet();
        expect(store.dimensions, 3);
      });

      test("dimensions other than the model's: the start fails naming "
          'both', () async {
        store = over(db, dimensions: 4);
        await expectLater(
          Future.sync(store.afterPropertiesSet),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('spring.ai.vectorstore.supabase.dimensions'),
                contains('4'),
                contains('3'),
              ),
            ),
          ),
        );
      });

      test('more than ${SupabaseVectorStore.maxDimensions} dimensions, or '
          'none: refused, the index cannot hold them', () async {
        for (final dimensions in [2001, 0, -1]) {
          expect(
            () => over(db, dimensions: dimensions),
            throwsA(
              isA<ArgumentError>().having(
                (e) => '${e.message}',
                'message',
                contains('spring.ai.vectorstore.supabase.dimensions'),
              ),
            ),
            reason: '$dimensions',
          );
        }
      });
    });
  });

  group('auto-configuration', () {
    late FakePostgrest db;

    setUp(() => db = vectorDatabase());

    ApplicationContextRunner application(
      List<String> properties, {
      bool model = true,
    }) {
      var runner = baseRunner()
          .withAutoConfiguration(
            springBootStarterSupabaseVectorStoreAutoConfiguration,
            const AutoConfigurationModule(
              after: ['springBootStarterSupabaseAutoConfiguration'],
            ),
          )
          .withPropertyValues([
            'spring.ai.vectorstore.supabase.enabled=true',
            ...properties,
          ])
          .withBean<HttpTransport>(() => db);
      if (model) {
        runner = runner.withBean<EmbeddingModel>(_Words.new);
      }
      return runner;
    }

    const project = [
      'spring.supabase.url=https://abcd.supabase.co',
      'spring.supabase.anon-key=anon-key',
      'spring.supabase.service-role-key=service-key',
    ];

    test("the store on the project's table, as the service role", () async {
      await application([
        ...project,
        'spring.ai.vectorstore.supabase.dimensions=3',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final store = context.getBean<VectorStore>();
        expect(store, isA<SupabaseVectorStore>());
        expect((store as SupabaseVectorStore).table, 'vector_store');
        expect(store.dimensions, 3);
        await store.add([Document('sand', id: 'a')]);
        expect(
          await store.similaritySearch(const SearchRequest(query: 'sand')),
          hasLength(1),
        );
        expect(db.requests.first.headers['apikey'], 'service-key');
      });
    });

    test('spring.ai.vectorstore.supabase.table names the table', () async {
      db = vectorDatabase(table: 'articles');
      await application([
        ...project,
        'spring.ai.vectorstore.supabase.table=articles',
        'spring.ai.vectorstore.supabase.dimensions=3',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<SupabaseVectorStore>().table, 'articles');
      });
    });

    test("dimensions other than the model's: the start fails", () async {
      await application([
        ...project,
        'spring.ai.vectorstore.supabase.dimensions=1536',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('spring.ai.vectorstore.supabase.dimensions'),
        );
      });
    });

    test('more than 2000 dimensions: the start fails', () async {
      await application([
        ...project,
        'spring.ai.vectorstore.supabase.dimensions=3072',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('spring.ai.vectorstore.supabase.dimensions'),
            contains('2000'),
          ),
        );
      });
    });

    test('without an EmbeddingModel the start fails naming '
        'spring.ai.model.embedding', () async {
      await application([
        ...project,
        'spring.ai.vectorstore.supabase.dimensions=3',
      ], model: false).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('EmbeddingModel'),
            contains('spring.ai.vectorstore.supabase.enabled'),
          ),
        );
      });
    });

    test('without the service role key the start fails naming '
        'spring.supabase.service-role-key', () async {
      await application([
        'spring.supabase.url=https://abcd.supabase.co',
        'spring.supabase.anon-key=anon-key',
        'spring.ai.vectorstore.supabase.dimensions=3',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('spring.supabase.service-role-key'),
            contains('spring.ai.vectorstore.supabase.enabled'),
          ),
        );
      });
    });

    test("the application's own SupabaseVectorStore: no other", () async {
      final credentials = serviceCredentials();
      final own = SupabaseVectorStore(
        _Words(),
        http: storeHttp(db, credentials),
        credentials: credentials,
        table: 'mine',
        dimensions: 3,
      );
      await application(
        project,
      ).withBean<SupabaseVectorStore>(() => own).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<SupabaseVectorStore>(), same(own));
      });
    });

    test('the switch off: no store', () async {
      await application([
        ...project,
        'spring.ai.vectorstore.supabase.enabled=false',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<VectorStore>(), isEmpty);
      });
    });
  });

  group('the build switch', () {
    test('the module is in the build only when '
        'spring.ai.vectorstore.supabase.enabled is true', () {
      expect(
        moduleAnnotation(
          'springBootStarterSupabaseVectorStoreAutoConfiguration',
        ),
        contains(
          "AutoConfigurationBuild( 'spring.ai.vectorstore.supabase.enabled', "
          'whenMissing: BuildInclusion.never',
        ),
      );
    });

    test("the example's application, without the switch, has none of it", () {
      final generated = shipped('example/spring_gen/example.spring.dart');
      expect(generated, contains('springBootStarterSupabaseAutoConfiguration'));
      expect(generated, isNot(contains('SupabaseVectorStore')));
    });
  });
}
