// LocalChatModel and MockChatModel are observed as the providers' models
// are (`gen_ai.client.operation`, provider `local` / `mock`): in the
// registry the constructor is given; else, as a bean, in the context's
// ObservationRegistry, found through BeanFactoryAware at the first call;
// else in none. A call and a stream are each observed once; the usage on
// the last response is counted; a stream cancelled before its end counts
// nothing; without a registry nothing is made. In code and in an
// application: a LocalChatModel bean beside an AiMeterRegistry bean, a
// MockChatModel replacing the ChatModel bean (springBootTest's override, a
// bean of ApplicationContextRunner, again in a new context), and a
// singleton registered by hand, which gets no callback.
import 'dart:async';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _usage = Usage(promptTokens: 12, completionTokens: 3);
const _tokens = 'gen_ai.client.token.usage';

/// An engine that answers `Dune.` in two pieces and reports its tokens on
/// a last response; with [hang], it stops after the first piece.
final class _Desk extends LocalChatModel {
  _Desk({super.observationRegistry, this.hang = false})
    : super(readiness: const ModelAvailable());

  final bool hang;

  @override
  ModelCapabilities get capabilities =>
      const ModelCapabilities(contextWindow: 2048);

  @override
  Future<void> prepare([ProgressSink? progress]) async {}

  @override
  Stream<ChatResponse> generate(Prompt prompt) {
    if (hang) {
      // The first piece, and then nothing: the engine still writes.
      final engine = StreamController<ChatResponse>()
        ..add(ChatResponse([Generation(AssistantMessage.text('Du'))]));
      return engine.stream;
    }
    return Stream.fromIterable([
      ChatResponse([Generation(AssistantMessage.text('Du'))]),
      ChatResponse([Generation(AssistantMessage.text('ne.'))]),
      ChatResponse(
        const [],
        metadata: const ChatResponseMetadata(usage: _usage),
      ),
    ]);
  }
}

/// The chat model observations that stopped.
final class _Recorder extends ObservationHandler {
  final List<ChatModelObservationContext> stopped = [];

  @override
  void onStop(ObservationContext context) {
    if (ChatModelObservationContext.of(context) case final chat?) {
      stopped.add(chat);
    }
  }
}

num _total(
  SimpleAiMeterRegistry meters, [
  Map<String, String> tags = const {},
]) => meters.count(_tokens, {'gen_ai.token.type': 'total', ...tags});

/// The application of a LocalChatModel `@Component` and a
/// `SimpleAiMeterRegistry` `@Bean`, as the generator writes their
/// definitions, on the starter's auto-configuration.
final _application = SpringApplication(
  [
    BeanModule('application', [
      BeanDefinition<_Desk>(
        name: 'desk',
        types: const [_Desk, LocalChatModel, ChatModel],
        create: (_) => _Desk(),
      ),
      BeanDefinition<SimpleAiMeterRegistry>(
        name: 'aiMeters',
        types: const [SimpleAiMeterRegistry, AiMeterRegistry],
        create: (_) => SimpleAiMeterRegistry(),
      ),
    ]),
  ],
  autoConfigurations: [
    springBootAutoConfiguration,
    springBootStarterAiAutoConfiguration,
  ],
);

ApplicationContextRunner get _runner => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration);

void main() {
  group('in code, with a registry', () {
    late SimpleAiMeterRegistry meters;
    late _Recorder recorder;
    late ObservationRegistry registry;

    setUp(() {
      meters = SimpleAiMeterRegistry();
      recorder = _Recorder();
      registry = ObservationRegistry(
        handlers: [ChatModelMeterObservationHandler(meters), recorder],
      );
    });

    test('a LocalChatModel: a call and a stream observed once each, '
        'provider local, the usage of the last response counted', () async {
      final model = _Desk(observationRegistry: registry);

      final whole = await model.call(Prompt.text('A book?'));
      expect(whole.text, 'Dune.');
      expect(whole.metadata.usage.totalTokens, 15);
      expect(recorder.stopped, hasLength(1));
      expect(recorder.stopped.single.streaming, isFalse);
      expect(recorder.stopped.single.operationMetadata.provider, 'local');
      expect(_total(meters, {'gen_ai.system': 'local'}), 15);

      final pieces = await model.stream(Prompt.text('Another?')).toList();
      expect(pieces.map((p) => p.text).join(), 'Dune.');
      expect(recorder.stopped, hasLength(2));
      expect(recorder.stopped.last.streaming, isTrue);
      expect(recorder.stopped.last.response!.metadata.usage.totalTokens, 15);
      expect(_total(meters), 30);
      expect(meters.count(_tokens, {'gen_ai.token.type': 'input'}), 24);
    });

    test('a MockChatModel: the usage of respond and of respondStream, on '
        'the last streamed response, provider mock', () async {
      final model = MockChatModel(observationRegistry: registry)
        ..respond('Dune.', usage: _usage)
        ..respondStream(['Du', 'ne.'], usage: _usage);

      await model.call(Prompt.text('A book?'));
      expect(_total(meters, {'gen_ai.system': 'mock'}), 15);

      final pieces = await model.stream(Prompt.text('Another?')).toList();
      expect(pieces.first.metadata.usage.totalTokens, 0);
      expect(pieces.last.metadata.usage.totalTokens, 15);
      expect(pieces.last.result!.metadata.finishReason, 'completed');
      expect(_total(meters), 30);
      expect(recorder.stopped.map((c) => c.streaming), [false, true]);
      expect(model.prompts, hasLength(2));
    });

    test(
      'through a ChatClient, a stream is counted once, at its end',
      () async {
        final model = MockChatModel(observationRegistry: registry)
          ..respondStream(['Du', 'ne.'], usage: _usage);
        final chat = ChatClient.create(model);

        final responses = await chat
            .prompt('A book?')
            .stream()
            .chatResponse()
            .toList();

        expect(responses.last.metadata.usage.totalTokens, 15);
        expect(_total(meters), 15);
        expect(recorder.stopped, hasLength(1));
      },
    );

    test('a stream cancelled before its end counts nothing', () async {
      final local = _Desk(observationRegistry: registry, hang: true);
      final mock = MockChatModel(observationRegistry: registry)
        ..respondStream(['Du', 'ne.'], usage: _usage);

      expect((await local.stream(Prompt.text('x')).first).text, 'Du');
      expect((await mock.stream(Prompt.text('x')).first).text, 'Du');

      expect(meters.counters, isEmpty);
      expect(recorder.stopped, hasLength(2));
      expect(recorder.stopped.map((c) => c.response), [null, null]);
    });
  });

  test('without a registry: the models answer, nothing is made', () async {
    final local = _Desk();
    final mock = MockChatModel()
      ..respond('Dune.', usage: _usage)
      ..respondStream(['Du', 'ne.'], usage: _usage);

    expect((await local.call(Prompt.text('x'))).text, 'Dune.');
    expect(
      await local.stream(Prompt.text('x')).map((r) => r.text).join(),
      'Dune.',
    );
    expect((await mock.call(Prompt.text('x'))).metadata.usage.totalTokens, 15);
    expect(
      (await mock.stream(Prompt.text('x')).last).metadata.usage.totalTokens,
      15,
    );

    // A registry without handlers makes no observation either.
    final silent = MockChatModel(observationRegistry: ObservationRegistry())
      ..respond('Dune.');
    expect((await silent.call(Prompt.text('x'))).text, 'Dune.');
  });

  group('a LocalChatModel bean beside an AiMeterRegistry bean', () {
    final app = springBootTest(_application);

    test(
      'finds the context registry by itself: its tokens are counted',
      () async {
        final meters = app.getBean<SimpleAiMeterRegistry>();
        final model = app.getBean<ChatModel>();
        expect(model, isA<_Desk>());

        await model.call(Prompt.text('A book?'));
        await ChatClient.create(model)
            .prompt('Another?')
            .stream()
            .content()
            .drain<void>();

        expect(_total(meters, {'gen_ai.system': 'local'}), 30);
        expect(app.context, hasBean<ChatModelMeterObservationHandler>());
      },
    );
  });

  group('a MockChatModel replacing the ChatModel bean', () {
    final model = MockChatModel();
    final app = springBootTest(
      _application,
      overrides: [BeanOverride<ChatModel>(model)],
    );

    setUp(model.reset);

    test("is observed in the application's registry", () async {
      model.respondStream(['Du', 'ne.'], usage: _usage);

      expect(app.getBean<ChatModel>(), same(model));
      await ChatClient.create(app.getBean<ChatModel>())
          .prompt('A book?')
          .stream()
          .content()
          .drain<void>();

      expect(
        _total(app.getBean<SimpleAiMeterRegistry>(), {'gen_ai.system': 'mock'}),
        15,
      );
      app.markDirty();
    });

    test('in the next context, in that context registry', () async {
      model.respond('Dune.', usage: _usage);

      await app.getBean<ChatModel>().call(Prompt.text('A book?'));

      expect(_total(app.getBean<SimpleAiMeterRegistry>()), 15);
    });
  });

  test('a MockChatModel bean of ApplicationContextRunner is observed in its '
      'context', () async {
    final meters = SimpleAiMeterRegistry();
    final model = MockChatModel()..respond('Dune.', usage: _usage);
    await _runner
        .withBean<AiMeterRegistry>(() => meters)
        .withBean<ChatModel>(() => model)
        .runAsync((context) async {
          await context.getBean<ChatModel>().call(Prompt.text('A book?'));
          expect(_total(meters), 15);
        });
  });

  test('a singleton registered by hand gets no callback: the registry is '
      'given to the constructor then', () async {
    final meters = SimpleAiMeterRegistry();
    await _runner.withBean<AiMeterRegistry>(() => meters).runAsync((
      context,
    ) async {
      final unwired = MockChatModel()..respond('Dune.', usage: _usage);
      context.context.beanFactory.registerSingleton(
        'unwired',
        unwired,
        types: [MockChatModel],
      );
      await context.getBean<MockChatModel>().call(Prompt.text('x'));
      expect(meters.counters, isEmpty);

      final given = MockChatModel(
        observationRegistry: context.getBean<ObservationRegistry>(),
      )..respond('Dune.', usage: _usage);
      await given.call(Prompt.text('x'));
      expect(_total(meters), 15);
    });
  });
}
