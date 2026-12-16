// The Supabase Edge Runtime's embedding model (Supabase.ai's gte-small) on
// a session of the test: a run per text, in order, with mean_pool and
// normalize; its 384 dimensions known without a call; one warning a call,
// never with the text, for the texts over the 510 tokens gte-small reads;
// and the start failing, naming spring.ai.model.embedding, on another
// platform or where Supabase.ai is missing (the Dart VM). The session of
// the Edge Runtime itself is tested on node
// (supabase_embedding_node_test.dart).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/build_switch.dart';
import 'support/package_files.dart';

const _module = 'springBootStarterAiSupabaseEmbeddingAutoConfiguration';

/// A session of gte-small: each text's vector starts with its length.
final class _Session implements SupabaseAiSession {
  final runs = <({String text, bool meanPool, bool normalize})>[];

  @override
  Future<List<double>> run(
    String text, {
    required bool meanPool,
    required bool normalize,
  }) async {
    runs.add((text: text, meanPool: meanPool, normalize: normalize));
    return [text.length.toDouble(), for (var i = 1; i < 384; i++) i / 1000];
  }
}

/// [count] words of one token each.
String _words(int count, [String word = 'lighthouse']) =>
    List.filled(count, word).join(' ');

ApplicationContextRunner _runner([List<String> properties = const []]) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiSupabaseEmbeddingAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.model.embedding=supabase',
          ...properties,
        ]);

void main() {
  final logs = captureLogs();

  List<String> warnings() => [
    for (final record in logs.atLevel(SpringLogLevel.warning)) record.message,
  ];

  test('the texts are run one at a time, in order, with mean_pool and '
      'normalize; a vector of 384 numbers each', () async {
    final session = _Session();
    final model = SupabaseEmbeddingModel(session: session);
    final vectors = await model.embedAll(['Dune', 'Solaris', 'Ubik']);

    expect(
      [for (final run in session.runs) run.text],
      [
        'Dune',
        'Solaris',
        'Ubik',
      ],
    );
    expect(session.runs.every((run) => run.meanPool && run.normalize), isTrue);
    expect([for (final vector in vectors) vector.length], [384, 384, 384]);
    expect(vectors.first, isA<Float32List>());
    expect([for (final vector in vectors) vector.first], [4, 7, 4]);
    expect(model.defaultOptions.model, 'gte-small');
  });

  test('the dimensions are 384 without a call', () async {
    final session = _Session();
    expect(await SupabaseEmbeddingModel(session: session).dimensions(), 384);
    expect(session.runs, isEmpty);
  });

  test("a request's mean_pool and normalize go over the model's; the usage "
      'is the tokens gte-small read', () async {
    final session = _Session();
    final model = SupabaseEmbeddingModel(
      session: session,
      defaultOptions: const SupabaseEmbeddingOptions(
        model: 'gte-small',
        meanPool: true,
      ),
    );
    final response = await model.call(
      EmbeddingRequest([
        'Hello, my dog is cute',
        _words(600),
      ], options: const SupabaseEmbeddingOptions(normalize: false)),
    );
    expect(session.runs.map((run) => (run.meanPool, run.normalize)), [
      (true, false),
      (true, false),
    ]);
    expect([for (final result in response.results) result.index], [0, 1]);
    expect(response.model, 'gte-small');
    // [CLS], 6 tokens, [SEP]; [CLS], 510 of the 600 tokens, [SEP].
    expect(response.usage.promptTokens, 8 + 512);

    await expectLater(
      model.call(
        EmbeddingRequest([
          'Dune',
        ], options: const EmbeddingOptions(model: 'text-embedding-3-small')),
      ),
      throwsA(
        isA<ArgumentError>().having(
          (e) => '${e.message}',
          'message',
          allOf(contains('gte-small'), contains('text-embedding-3-small')),
        ),
      ),
    );
  });

  test('the model keeps the EmbeddingModel contract', () async {
    await EmbeddingModelContract.verify(
      SupabaseEmbeddingModel(session: _Session()),
    );
  });

  test('no warning at 510 tokens of text, one at 511', () async {
    final model = SupabaseEmbeddingModel(session: _Session());
    expect(TokenEncoding.bertBaseUncased.encode(_words(510)), hasLength(510));

    await model.embed(_words(510));
    expect(warnings(), isEmpty);

    await model.embed(_words(511));
    expect(warnings(), [
      allOf(contains('text 0 (511 tokens)'), contains('510')),
    ]);
  });

  test('one warning a call: how many texts were cut, the index and the '
      'tokens of each, the way to split them; never their text; the vectors '
      'still returned', () async {
    final session = _Session();
    final model = SupabaseEmbeddingModel(session: session);
    final vectors = await model.embedAll([
      'short',
      _words(600, 'meadow'),
      'short too',
      _words(700, 'lantern'),
    ]);

    expect(vectors, hasLength(4));
    expect(session.runs, hasLength(4));
    final [warning] = warnings();
    expect(
      warning,
      allOf(
        contains('2 of 4 texts'),
        contains('text 1 (600 tokens)'),
        contains('text 3 (700 tokens)'),
        contains('510'),
        contains('gte-small'),
        contains('TokenTextSplitter'),
        contains('TokenEncoding.bertBaseUncased'),
      ),
    );
    expect(warning, isNot(contains('meadow')));
    expect(warning, isNot(contains('lantern')));
    expect(warning, isNot(contains('short')));
  });

  test("a document's warning names its id, in every batch of the call, and "
      'through a vector store', () async {
    final model = SupabaseEmbeddingModel(session: _Session());
    final vectors = await model.embedDocuments(
      [
        Document(_words(600), id: 'chapter-1'),
        Document('A short page', id: 'chapter-2'),
        Document(_words(520), id: 'chapter-3'),
      ],
      batchingStrategy: TokenCountBatchingStrategy(
        TokenizerTokenCountEstimator(TokenEncoding.bertBaseUncased),
        maxInputTokenCount: 700,
        reservePercentage: 0,
      ),
    );
    expect(vectors, hasLength(3));
    final [warning] = warnings();
    expect(
      warning,
      allOf(
        contains('2 of 3 texts'),
        contains('document chapter-1 (600 tokens)'),
        contains('document chapter-3 (520 tokens)'),
      ),
    );
    expect(warning, isNot(contains('chapter-2')));

    logs.clear();
    await model.embedDocument(Document(_words(512), id: 'preface'));
    expect(warnings(), [contains('document preface (512 tokens)')]);

    logs.clear();
    await SimpleVectorStore(
      model,
    ).add([Document(_words(530), id: 'appendix'), Document('Index')]);
    expect(warnings(), [
      allOf(contains('1 of 2 texts'), contains('document appendix')),
    ]);
  });

  group('as a bean', () {
    test(
      'spring.ai.model.embedding: supabase on Supabase gives the '
      'supabaseEmbeddingModel bean of spring.ai.supabase.embedding.*',
      () async {
        final session = _Session();
        await _runner([
          'spring.main.cloud-platform=supabase',
          'spring.ai.supabase.embedding.normalize=false',
        ]).withBean<SupabaseAiSession>(() => session).runAsync((context) async {
          expect(context.startupFailure, isNull);
          final model = context.getBean<EmbeddingModel>();
          expect(model, isA<SupabaseEmbeddingModel>());
          expect(context.containsBean('supabaseEmbeddingModel'), isTrue);
          final options = (model as SupabaseEmbeddingModel).defaultOptions;
          expect(options.model, 'gte-small');
          expect(options.meanPool, isTrue);
          expect(options.normalize, isFalse);
          await model.embed('Dune');
          expect(session.runs.single.normalize, isFalse);
        });
      },
    );

    test('on another platform the start fails before any bean is made, '
        'naming the bean, supabase and spring.ai.model.embedding', () async {
      await _runner([
        'spring.main.cloud-platform=cloudflare',
      ]).withBean<SupabaseAiSession>(_Session.new).runAsync((context) async {
        final failure = context.startupFailure;
        expect(failure, isA<CloudPlatformRequirementException>());
        expect(
          '$failure',
          allOf(
            contains("'supabaseEmbeddingModel'"),
            contains('runs only on supabase'),
            contains('runs on cloudflare'),
            contains('spring.ai.model.embedding=supabase'),
          ),
        );
      });
    });

    test('in the Dart VM the start fails at the bean: Supabase.ai is only in '
        'the Edge Runtime; the error names the property, supabase functions '
        'serve and the other providers', () async {
      await _runner(['spring.main.cloud-platform=supabase']).runAsync((
        context,
      ) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('Supabase.ai'),
            contains('spring.ai.model.embedding'),
            contains('supabase functions serve'),
            contains('openai'),
            contains('ollama'),
            contains('mistral'),
            contains('google-genai'),
          ),
        );
      });
      expect(
        SupabaseEmbeddingModel.new,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('Dart VM'), contains('spring.ai.model.embedding')),
          ),
        ),
      );
    });

    test('the module is in the build only when spring.ai.model.embedding '
        'names supabase', () {
      expectBuildSwitch(_module, 'spring.ai.model.embedding', 'supabase');
    });

    test("the starter's metadata says the bean needs Supabase and what brings "
        'it in, for the build of a function, and has the properties', () {
      final metadata = jsonDecode(
        File(
          inPackage('lib/spring_gen/spring_metadata.json'),
        ).readAsStringSync(),
      ) as Map<String, Object?>;
      final beans = (metadata['beans']! as List).cast<Map<String, Object?>>();
      final bean = beans.singleWhere(
        (bean) => bean['name'] == 'supabaseEmbeddingModel',
      );
      expect(bean['requiredCloudPlatforms'], ['supabase']);
      expect(
        bean['conditions'],
        contains(
          "@ConditionalOnProperty('spring.ai.model.embedding', havingValue: "
          "'supabase')",
        ),
      );
      expect(bean['modules'], [_module]);
      final properties = {
        for (final property
            in (metadata['properties']! as List).cast<Map<String, Object?>>())
          property['name']: property['default'],
      };
      expect(
        properties,
        containsPair('spring.ai.supabase.embedding.model', 'gte-small'),
      );
      expect(
        properties,
        containsPair('spring.ai.supabase.embedding.mean-pool', true),
      );
      expect(
        properties,
        containsPair('spring.ai.supabase.embedding.normalize', true),
      );
    });
  });
}
