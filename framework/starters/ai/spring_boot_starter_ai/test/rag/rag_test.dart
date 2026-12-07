// Retrieval: metadata filters (text, builder, in memory, SQL with
// parameters), the in-memory vector store, and the two RAG advisors on a
// scripted model.
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

/// Vectors of how often each of a few words appears: close texts share
/// words.
final class _WordEmbeddings extends BatchingEmbeddingModel {
  static const _words = ['sand', 'desert', 'spice', 'sea', 'whale', 'ship'];

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts)
      Float32List.fromList([
        for (final word in _words)
          RegExp(word).allMatches(text.toLowerCase()).length.toDouble() + 0.01,
      ]),
  ];
}

/// Records the texts of each request.
final class _Recording extends BatchingEmbeddingModel {
  final requests = <List<String>>[];

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async {
    requests.add(texts);
    return [
      for (final _ in texts) Float32List.fromList([1, 0]),
    ];
  }

  @override
  String embeddingContent(Document document) =>
      document.formattedContent(MetadataMode.embed);
}

/// One token a character.
final class _Characters implements Tokenizer {
  const _Characters();

  @override
  List<int> encode(String text) => text.codeUnits;

  @override
  String decode(List<int> tokens) => String.fromCharCodes(tokens);
}

final class _PostgresStyle extends SqlFilterExpressionConverter {
  const _PostgresStyle();

  @override
  String keyReference(String key) => "metadata->>'$key'";

  @override
  String placeholder(int index) => '\$${index + 1}';
}

Future<SimpleVectorStore> _books() async {
  final store = SimpleVectorStore(_WordEmbeddings());
  await store.add([
    Document(
      'Dune: sand, spice and the desert.',
      id: 'dune',
      metadata: {'year': 1965, 'genre': 'sf'},
    ),
    Document(
      'Moby-Dick: the whale and the sea, a ship.',
      id: 'moby',
      metadata: {'year': 1851, 'genre': 'classic'},
    ),
    Document(
      'Ship of the sea, a sea story.',
      id: 'sea',
      metadata: {'year': 2001, 'genre': 'sea'},
    ),
  ]);
  return store;
}

void main() {
  const parser = FilterExpressionTextParser();

  group('filters', () {
    test('the text grammar, in memory', () {
      final filter = parser.parse(
        "genre in ['sf', 'classic'] && (year >= 1900 || year < 1860) && "
        'NOT author IS NOT NULL',
      );
      expect(filterMatches(filter, {'genre': 'sf', 'year': 1965}), isTrue);
      expect(filterMatches(filter, {'genre': 'classic', 'year': 1851}), isTrue);
      expect(filterMatches(filter, {'genre': 'sea', 'year': 2001}), isFalse);
      expect(
        filterMatches(filter, {'genre': 'sf', 'year': 1965, 'author': 'x'}),
        isFalse,
      );
      expect(filterMatches(parser.parse('a.b == "x"'), {'a.b': 'x'}), isTrue);
      expect(
        filterMatches(parser.parse('a.b == "x"'), {
          'a': {'b': 'x'},
        }),
        isFalse,
      );
      expect(() => parser.parse('year >='), throwsFormatException);
      expect(() => parser.parse("name == 'open"), throwsFormatException);
      expect(() => parser.parse('  '), throwsFormatException);
    });

    test("Spring AI's grammar: WHERE, small letters, NOT IN, quoted keys, "
        'signs, longs and decimals; NOT takes the rest of its group', () {
      final filter = parser.parse(
        "where 'the genre' not in ['sea'] and year >= +1900 and "
        'pages < 1000L or rating == .5',
      );
      expect(
        '$filter',
        'the genre notIn [sea] and year gte 1900 and pages lt 1000 or '
            'rating eq 0.5',
      );
      expect(
        '${parser.parse('NOT a == 1 AND b == 2')}',
        'NOT(a eq 1 and b eq 2)',
      );
      expect(
        '${parser.parse('a == 1 AND NOT b == 2 OR c == 3')}',
        'a eq 1 and NOT(b eq 2 or c eq 3)',
      );
      expect(
        '${parser.parse('NOT (a == 1) AND b == 2')}',
        'NOT((a eq 1) and b eq 2)',
      );
      expect('${parser.parse('t == -15.6')}', 't eq -15.6');
      expect(
        parser.parse(r"s == 'it\'s \\ \n'").right.toString(),
        r"'it's \ \n'",
      );
      expect(() => parser.parse('in == 1'), throwsFormatException);
      expect(() => parser.parse('x IN []'), throwsFormatException);
    });

    test('an expression deeper than 100 is refused, a long IN list is not', () {
      expect(
        () => parser.parse('${'NOT ' * 101}a == 1'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('too complex'),
          ),
        ),
      );
      expect(
        () => parser.parse('${'(' * 101}a == 1${')' * 101}'),
        throwsFormatException,
      );
      expect(
        () => parser.parse(
          [for (var i = 0; i < 102; i++) 'k$i == 1'].join(' AND '),
        ),
        throwsFormatException,
      );
      expect(parser.parse('${'(' * 50}a == 1${')' * 50}'), isNotNull);
      expect(
        parser.parse(
          [for (var i = 0; i < 50; i++) 'k$i NOT IN [1] AND k$i IS NOT NULL']
              .join(' AND '),
        ),
        isNotNull,
      );
      final many = [for (var i = 0; i < 10000; i++) '$i'].join(', ');
      expect(parser.parse('x IN [$many]'), isNotNull);
    });

    test("in memory as Spring AI's evaluator: a missing key is less than "
        'any value; other kinds throw; dates as UTC text', () {
      const b = FilterExpressionBuilder();
      expect(filterMatches(b.lt('year', 2000), {}), isTrue);
      expect(filterMatches(b.lte('year', 2000), {}), isTrue);
      expect(filterMatches(b.gt('year', 2000), {}), isFalse);
      expect(filterMatches(b.ne('year', 2000), {}), isTrue);
      expect(filterMatches(b.notIn('year', [1]), {}), isTrue);
      expect(filterMatches(b.eq('year', 2000), {'year': 2000.0}), isTrue);
      expect(filterMatches(b.isIn('year', [1, 2000]), {'year': 2000}), isTrue);
      expect(filterMatches(b.gt('open', false), {'open': true}), isTrue);
      expect(
        () => filterMatches(b.lt('year', 2000), {'year': '1999'}),
        throwsArgumentError,
      );
      expect(
        filterMatches(
          b.eq('at', DateTime.utc(2026, 11, 29, 12)),
          {'at': '2026-11-29T12:00:00Z'},
        ),
        isTrue,
      );
      expect(
        filterMatches(parser.parse('"a b" == 1'), {'a b': 1}),
        isTrue,
      );
    });

    test('the builder makes the same expressions', () {
      const b = FilterExpressionBuilder();
      final filter = b.and(b.eq('country', 'UK'), b.gte('year', 2020));
      expect(filterMatches(filter, {'country': 'UK', 'year': 2021}), isTrue);
      expect(filterMatches(b.not(b.isIn('x', [1, 2])), {'x': 3}), isTrue);
    });

    test('SQL with parameters, never the values in the text', () {
      final (sql, parameters) = const _PostgresStyle().convert(
        parser.parse(r"title == 'x\' OR 1=1 --' && year in [1, 2]"),
      );
      expect(
        sql,
        r"metadata->>'title' = $1 AND metadata->>'year' IN ($2, $3)",
      );
      expect(parameters, ["x' OR 1=1 --", 1, 2]);
      expect(
        () => const _PostgresStyle().convert(
          const FilterExpression(
            FilterOperator.eq,
            FilterKey("a'; DROP"),
            FilterValue(1),
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('SimpleVectorStore', () {
    test('the closest first, scored; topK, threshold and filter', () async {
      final store = await _books();
      final found = await store.similaritySearch(
        const SearchRequest(query: 'a desert of sand', topK: 2),
      );
      expect(found.first.id, 'dune');
      expect(found.first.score, greaterThan(found.last.score!));
      final filtered = await store.similaritySearch(
        SearchRequest(
          query: 'sea',
          filterExpression: parser.parse('year > 1900'),
        ),
      );
      expect(filtered.map((d) => d.id), ['sea', 'dune']);
      final strict = await store.similaritySearch(
        const SearchRequest(
          query: 'the whale, the sea and a ship',
          similarityThreshold: 0.9,
        ),
      );
      expect(strict.map((d) => d.id), ['moby']);
      await store.delete(['moby']);
      await store.deleteWhere(parser.parse("genre == 'sea'"));
      expect(store.length, 1);
    });
  });

  group('SimpleVectorStore as Spring AI', () {
    test('the threshold before topK; the distance in the metadata', () async {
      final store = SimpleVectorStore(_WordEmbeddings());
      await store.upsert([
        EmbeddedDocument(
          Document('far', id: 'far'),
          Float32List.fromList([0, 1]),
        ),
        EmbeddedDocument(
          Document('near', id: 'near'),
          Float32List.fromList([1, 0.1]),
        ),
        EmbeddedDocument(
          Document('mid', id: 'mid'),
          Float32List.fromList([1, 1]),
        ),
      ]);
      final found = await store.similaritySearchByVector(
        Float32List.fromList([1, 0]),
        const SearchRequest(topK: 1, similarityThreshold: 0.5),
      );
      expect(found.map((d) => d.id), ['near']);
      final all = await store.similaritySearchByVector(
        Float32List.fromList([1, 0]),
        const SearchRequest(topK: 10, similarityThreshold: 0.5),
      );
      expect(all.map((d) => d.id), ['near', 'mid']);
      expect(
        all.last.metadata[DocumentMetadata.distance],
        closeTo(1 - all.last.score!, 1e-9),
      );
    });

    test('a vector that is empty, NaN or infinite, a negative topK and a '
        'threshold out of 0 to 1 are refused; no documents, no call', () async {
      final store = SimpleVectorStore(_WordEmbeddings());
      expect(
        () =>
            EmbeddedDocument(Document('x'), Float32List.fromList([double.nan])),
        throwsArgumentError,
      );
      expect(
        () => EmbeddedDocument(Document('x'), Float32List(0)),
        throwsArgumentError,
      );
      expect(
        () => store.similaritySearchByVector(
          Float32List.fromList([double.infinity]),
          const SearchRequest(),
        ),
        throwsArgumentError,
      );
      expect(
        () => store.similaritySearch(const SearchRequest(topK: -1)),
        throwsArgumentError,
      );
      expect(
        () => store.similaritySearch(
          const SearchRequest(similarityThreshold: 1.5),
        ),
        throwsArgumentError,
      );
      await store.upsert(const []);
      expect(store.length, 0);
    });

    test('a store is a DocumentWriter: write adds', () async {
      final store = SimpleVectorStore(_WordEmbeddings());
      final DocumentWriter writer = store;
      await writer.write([Document('sand')]);
      expect(store.length, 1);
    });
  });

  group('document ids', () {
    test('a random UUID by default; the same for the same contents with '
        'Sha256DocumentIdGenerator', () {
      final uuid = RegExp(
        '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}'
        r'-[0-9a-f]{12}$',
      );
      expect(Document('a').id, matches(uuid));
      expect(Document('a').id, isNot(Document('a').id));
      const sha = Sha256DocumentIdGenerator();
      final one = Document('a', metadata: {'x': 1, 'y': 2}, idGenerator: sha);
      final two = Document('a', metadata: {'y': 2, 'x': 1}, idGenerator: sha);
      expect(one.id, two.id);
      expect(one.id, isNot(Document('b', idGenerator: sha).id));
      expect(one.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
    });
  });

  group('RAG modules as Spring AI', () {
    test('a blank answer leaves the query; an answer is not trimmed; the '
        'history as USER and ASSISTANT, asked even when empty', () async {
      final model = MockChatModel()
        ..respond('  ')
        ..respond(' sand ')
        ..respond('standalone');
      final chat = ChatClient.builder(model).build();
      final query = RagQuery('dune?');
      expect(
        (await RewriteQueryTransformer(chat).transform(query)).text,
        'dune?',
      );
      expect(
        (await RewriteQueryTransformer(chat).transform(query)).text,
        ' sand ',
      );
      final compressed = await CompressionQueryTransformer(chat).transform(
        RagQuery(
          'and its author?',
          history: [UserMessage('dune?'), AssistantMessage.text('A novel.')],
        ),
      );
      expect(compressed.text, 'standalone');
      expect(
        model.prompts.last.messages.last.text,
        contains('USER: dune?\nASSISTANT: A novel.'),
      );
    });

    test('the expander counts the blank lines too', () async {
      final model = MockChatModel()
        ..respond('a\n\nb')
        ..respond('a\nb\nc');
      final chat = ChatClient.builder(model).build();
      final query = RagQuery('q');
      expect(await MultiQueryExpander(chat).expand(query), hasLength(3));
      final three = await MultiQueryExpander(
        chat,
        includeOriginal: false,
      ).expand(query);
      expect([for (final q in three) q.text], ['a', 'b', 'c']);
    });

    test('the joiner: each document once, the highest score first', () {
      final a = Document('a', id: 'a', score: 0.2);
      final b = Document('b', id: 'b', score: 0.9);
      final c = Document('c', id: 'c');
      final joined = const ConcatenationDocumentJoiner().join({
        RagQuery('x'): [
          [a, c],
        ],
        RagQuery('y'): [
          [b, Document('a again', id: 'a', score: 1)],
        ],
      });
      expect([for (final d in joined) d.text], ['b', 'a', 'c']);
    });

    test('the augmenter: a new query of no history; its template must '
        'hold {query} and {context}', () {
      final query = RagQuery(
        'dune?',
        history: [UserMessage('dune?')],
        context: {'k': 1},
      );
      final augmented = const ContextualQueryAugmenter().augment(query, [
        Document('Dune is a novel.'),
      ]);
      expect(augmented.text, contains('Dune is a novel.'));
      expect(augmented.history, isEmpty);
      expect(augmented.context, isEmpty);
      expect(
        () => const ContextualQueryAugmenter(
          template: '{query}',
        ).augment(query, [Document('x')]),
        throwsArgumentError,
      );
    });
  });

  group('batches', () {
    test('64 documents a request unless a strategy is given', () async {
      final model = _Recording();
      await SimpleVectorStore(
        model,
      ).add([for (var i = 0; i < 130; i++) Document('$i')]);
      expect(model.requests.map((r) => r.length), [64, 64, 2]);
    });

    test('by tokens: the documents as the store embeds them', () async {
      // Each counted as Spring's formatter writes it without metadata:
      // an empty line, then the text (12 tokens for 10 characters).
      final strategy = TokenCountBatchingStrategy(
        const TokenizerTokenCountEstimator(_Characters()),
        maxInputTokenCount: 30,
        reservePercentage: 0,
      );
      final batches = strategy.batch([
        Document('a' * 10, metadata: {'not': 'counted'}),
        Document('b' * 10),
        Document('c' * 10),
      ]);
      expect(batches.map((b) => b.length), [2, 1]);
      expect(() => strategy.batch([Document('x' * 29)]), throwsArgumentError);

      final model = _Recording();
      final vectors = await model.embedDocuments([
        Document('sand', metadata: {'year': 1965}),
        Document('sea'),
      ], batchingStrategy: strategy);
      expect(vectors, hasLength(2));
      expect(model.requests, [
        ['year: 1965\n\nsand', '\n\nsea'],
      ]);
      expect(
        TokenCountBatchingStrategy(
          const TokenizerTokenCountEstimator(_Characters()),
        ).maxInputTokenCount,
        7372,
      );
    });
  });

  group('advisors', () {
    test(
      'QuestionAnswerAdvisor puts the documents into the user message',
      () async {
        final store = await _books();
        final model = MockChatModel()..respond('Dune.');
        final response = await ChatClient.create(model)
            .prompt('Which book has sand?')
            .advisors(
              [
                QuestionAnswerAdvisor(
                  store,
                  searchRequest: const SearchRequest(topK: 1),
                ),
              ],
            )
            .call()
            .chatResponse();
        final user = model.lastPrompt.userMessage!.text;
        expect(user, startsWith('Which book has sand?'));
        expect(user, contains('Dune: sand, spice and the desert.'));
        expect(user, isNot(contains('Moby-Dick')));
        final documents =
            response!.metadata.values[QuestionAnswerAdvisor
                    .retrievedDocumentsKey]!
                as List<Document>;
        expect(documents.single.id, 'dune');
      },
    );

    test('a request filter of QuestionAnswerAdvisor, as text', () async {
      final store = await _books();
      final model = MockChatModel()..respond('ok');
      await ChatClient.create(model)
          .prompt('sand')
          .advisors(
            [QuestionAnswerAdvisor(store)],
            params: {
              QuestionAnswerAdvisor.filterExpressionKey: "genre == 'classic'",
            },
          )
          .call()
          .content();
      expect(model.lastPrompt.userMessage!.text, contains('Moby-Dick'));
      expect(model.lastPrompt.userMessage!.text, isNot(contains('Dune:')));
    });

    test(
      'RetrievalAugmentationAdvisor: transformed, expanded, joined, augmented',
      () async {
        final store = await _books();
        final helper = MockChatModel()
          ..respond('sand desert') // the rewritten query
          ..respond('spice\nwhale'); // two variants
        final model = MockChatModel()..respond('Dune and Moby-Dick.');
        final helperClient = ChatClient.create(helper);
        final response = await ChatClient.create(model)
            .prompt('books about dunes')
            .advisors([
              RetrievalAugmentationAdvisor(
                queryTransformers: [RewriteQueryTransformer(helperClient)],
                queryExpander: MultiQueryExpander(
                  helperClient,
                  numberOfQueries: 2,
                ),
                documentRetriever: VectorStoreDocumentRetriever(store, topK: 1),
              ),
            ])
            .call()
            .chatResponse();
        expect(
          helper.prompts.first.userMessage!.text,
          contains('books about dunes'),
        );
        // The expander's prompt, Spring AI's text.
        expect(
          helper.lastPrompt.userMessage!.text,
          endsWith('Original query: sand desert\n\nQuery variants:\n'),
        );
        final documents =
            response!.metadata.values[RetrievalAugmentationAdvisor
                    .documentContextKey]!
                as List<Document>;
        expect(documents.map((d) => d.id), ['dune', 'moby']);
        final user = model.lastPrompt.userMessage!.text;
        expect(user, contains('Query: books about dunes'));
        expect(user, isNot(contains('RagQuery')));
        expect(user, contains('Context information is below.'));
      },
    );

    test(
      'no documents: the model is told it cannot answer, unless allowed',
      () async {
        final empty = SimpleVectorStore(_WordEmbeddings());
        final model = MockChatModel()..respond('I cannot.');
        await ChatClient.create(model)
            .prompt('anything')
            .advisors([
              RetrievalAugmentationAdvisor(
                documentRetriever: VectorStoreDocumentRetriever(empty),
              ),
            ])
            .call()
            .content();
        expect(
          model.lastPrompt.userMessage!.text,
          contains('outside your knowledge base'),
        );
        await ChatClient.create(model)
            .prompt('anything')
            .advisors([
              RetrievalAugmentationAdvisor(
                documentRetriever: VectorStoreDocumentRetriever(empty),
                queryAugmenter: const ContextualQueryAugmenter(
                  allowEmptyContext: true,
                ),
              ),
            ])
            .call()
            .content();
        expect(model.lastPrompt.userMessage!.text, 'anything');
      },
    );
  });
}
