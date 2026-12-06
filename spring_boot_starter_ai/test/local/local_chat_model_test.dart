// An application's adapter over an on-device engine: readiness, one
// generation at a time, a prompt it cannot take refused at once, an
// engine's snapshots made deltas, and the contracts of ChatModel and
// EmbeddingModel.
import 'dart:async';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

/// An engine that writes its answer as growing snapshots.
final class _Engine extends LocalChatModel {
  final log = <String>[];

  @override
  ModelCapabilities get capabilities =>
      const ModelCapabilities(contextWindow: 2048);

  @override
  Future<void> prepare([ProgressSink? progress]) async {
    progress?.call(0.5);
    progress?.call(1);
    readiness = const ModelAvailable();
  }

  @override
  Stream<ChatResponse> generate(Prompt prompt) async* {
    log.add('start ${prompt.userMessage!.text}');
    yield* Stream.fromIterable([
      'He',
      'Hello',
      'Hello wor',
      'Hello world',
    ]).transform(const SnapshotsToDeltas()).asyncMap((delta) async {
      await Future<void>.delayed(Duration.zero);
      return ChatResponse([Generation(AssistantMessage.text(delta))]);
    });
    log.add('end ${prompt.userMessage!.text}');
  }
}

final class _Vectors extends BatchingEmbeddingModel {
  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts) Float32List.fromList([text.length.toDouble(), 1]),
  ];
}

void main() {
  test('not ready until prepared; readiness told as it changes', () async {
    final engine = _Engine();
    expect(() => engine.stream(Prompt.text('x')), throwsStateError);
    final changes = <ModelReadiness>[];
    final progress = <double>[];
    engine.readinessChanges.listen(changes.add);
    await engine.prepare(progress.add);
    await Future<void>.delayed(Duration.zero);
    expect(progress, [0.5, 1]);
    expect(changes.single, isA<ModelAvailable>());
    engine.readiness = const ModelUnavailable('no such OS model');
    expect(() => engine.stream(Prompt.text('x')), throwsStateError);
  });

  test('snapshots become deltas; one generation at a time', () async {
    final engine = _Engine();
    await engine.prepare();
    final answers = await Future.wait([
      engine.call(Prompt.text('a')),
      engine.call(Prompt.text('b')),
    ]);
    expect(answers.map((a) => a.text), ['Hello world', 'Hello world']);
    expect(engine.log, ['start a', 'end a', 'start b', 'end b']);
    expect(
      await Stream.fromIterable([
        'abc',
        'abX',
        'abXY',
      ]).transform(const SnapshotsToDeltas()).toList(),
      ['abc', 'X', 'Y'],
    );
  });

  test('a stream nobody listens to holds no turn: the generations after '
      'it run; one listened to later waits for its turn', () async {
    final engine = _Engine();
    await engine.prepare();
    final unheard = engine.stream(Prompt.text('unheard'));
    final answer = await engine
        .call(Prompt.text('b'))
        .timeout(const Duration(seconds: 2));
    expect(answer.text, 'Hello world');
    expect(engine.log, ['start b', 'end b']);
    final later = await unheard.toList();
    expect(later, isNotEmpty);
    expect(engine.log, ['start b', 'end b', 'start unheard', 'end unheard']);
  });

  test('a prompt it cannot take fails before the engine runs', () async {
    final engine = _Engine();
    await engine.prepare();
    expect(
      () => engine.stream(
        Prompt([
          UserMessage(
            'What is it?',
            media: [
              Media.png(const [1]),
            ],
          ),
        ]),
      ),
      throwsArgumentError,
    );
    expect(engine.log, isEmpty);
  });

  test('the contracts', () async {
    final engine = _Engine();
    await engine.prepare();
    // Its fixed answer reads no conversation: every other rule holds.
    expect(await ChatModelContract.violations(engine), [
      contains('the earlier turns of a prompt did not reach the model'),
      contains('the system text of a prompt did not reach the model'),
    ]);
    await ChatModelContract.verify(MockChatModel()..respond('Hi'));
    await EmbeddingModelContract.verify(_Vectors());
    await expectLater(
      ChatModelContract.verify(
        MockChatModel()..respondWith(ChatResponse(const [])),
      ),
      throwsStateError,
    );
  });
}
