// A streamed answer the caller stops listening to: the cancel reaches the
// model's stream at once, through the tool loop every ChatClient has, the
// logger and session advisors, the aggregation of an observation and a
// provider's decoder of its HTTP body, instead of when the model sends its
// next chunk (which may be never, while the request keeps running). A
// cancel while the tool loop's doAfterStream runs runs no tool; a reader
// or a source that fails while the source's cancel fails leaves no
// uncaught error.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

/// A model that streams one chunk and then waits, telling whether its
/// stream was cancelled.
final class _WaitingModel implements ChatModel {
  final cancelled = Completer<void>();
  int streams = 0;

  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Future<ChatResponse> call(Prompt prompt) => throw UnimplementedError();

  @override
  Stream<ChatResponse> stream(Prompt prompt) {
    streams++;
    late final StreamController<ChatResponse> controller;
    controller = StreamController<ChatResponse>(
      onListen: () => controller.add(
        ChatResponse([Generation(AssistantMessage.text('Du'))]),
      ),
      onCancel: () {
        if (!cancelled.isCompleted) {
          cancelled.complete();
        }
      },
    );
    return controller.stream;
  }
}

/// Listens to [stream], cancels it a while after its first event (the
/// model is between two chunks), and waits a little for [cancelled]: it
/// completes at once when the cancel goes through.
Future<void> _cancelAtFirst<T>(
  Stream<T> stream,
  Completer<void> cancelled,
) async {
  final first = Completer<void>();
  final subscription = stream.listen((_) {
    if (!first.isCompleted) {
      first.complete();
    }
  });
  await first.future.timeout(const Duration(seconds: 2));
  await Future<void>.delayed(const Duration(milliseconds: 20));
  unawaited(subscription.cancel());
  await cancelled.future.timeout(const Duration(milliseconds: 500));
}

void main() {
  test('through the tool loop of a ChatClient', () async {
    final model = _WaitingModel();
    await _cancelAtFirst(
      ChatClient.create(model).prompt('A book?').stream().chatResponse(),
      model.cancelled,
    );
    expect(model.streams, 1);
  });

  test('through the logger and the session advisors', () async {
    final model = _WaitingModel();
    final sessions = DefaultSessionService(InMemorySessionRepository());
    await _cancelAtFirst(
      ChatClient.builder(model)
          .defaultAdvisors([
            const SimpleLoggerAdvisor(),
            SessionTurnAdvisor(sessions),
            SessionMemoryAdvisor(sessions),
          ])
          .build()
          .prompt('A book?')
          .advisors([], params: SessionAdvisors.session('reader'))
          .stream()
          .chatResponse(),
      model.cancelled,
    );
  });

  test('through the aggregation of an observation', () async {
    final model = _WaitingModel();
    await _cancelAtFirst(
      MessageAggregator.aggregating(model.stream(Prompt.text('x')), (_) {}),
      model.cancelled,
    );
  });

  test("through a provider's decoder of its HTTP body", () async {
    final body = StreamController<List<int>>();
    final cancelled = Completer<void>();
    body.onCancel = cancelled.complete;
    String event(Map<String, Object?> data) =>
        'event: ${data['type']}\ndata: ${jsonEncode(data)}\n\n';
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://api.anthropic.com/v1/messages',
      ).respondStream(
        200,
        () => body.stream,
        headers: {'content-type': 'text/event-stream'},
      );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
        .withPropertyValues([
          'spring.ai.anthropic.api-key=sk-test',
          'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
        ])
        .withBean<HttpTransport>(() => server)
        .runAsync((context) async {
          final stream = context
              .getBean<ChatClientBuilder>()
              .build()
              .prompt('A book?')
              .stream()
              .chatResponse();
          body
            ..add(
              utf8.encode(
                event({
                  'type': 'message_start',
                  'message': {
                    'id': 'msg_1',
                    'model': 'claude-sonnet-5-5',
                    'content': <Object?>[],
                    'usage': {'input_tokens': 3, 'output_tokens': 1},
                  },
                }),
              ),
            )
            ..add(
              utf8.encode(
                event({
                  'type': 'content_block_start',
                  'index': 0,
                  'content_block': {'type': 'text', 'text': ''},
                }),
              ),
            )
            ..add(
              utf8.encode(
                event({
                  'type': 'content_block_delta',
                  'index': 0,
                  'delta': {'type': 'text_delta', 'text': 'Du'},
                }),
              ),
            );
          await _cancelAtFirst(stream, cancelled);
        });
  });

  test(
    'a cancel while doAfterStream runs: no tool runs, no other round',
    () async {
      var runs = 0;
      final shelve = FunctionToolCallback<Map<String, Object?>, String>(
        name: 'shelve',
        description: 'Shelves a book',
        inputSchema: const {'type': 'object'},
        function: (input, context) {
          runs++;
          return 'shelved';
        },
      );
      final model = _ToolCallModel();
      final advisor = _SlowAfterStream();
      final subscription = ChatClient.builder(model)
          .toolCallingAdvisor(advisor)
          .build()
          .prompt('Shelve Dune')
          .tools([shelve])
          .stream()
          .chatResponse()
          .listen((_) {});
      await advisor.started.future.timeout(const Duration(seconds: 2));
      await subscription.cancel();
      advisor.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(runs, 0);
      expect(model.streams, 1);
    },
  );

  test('a reader that throws while its source fails to cancel: the error '
      'ends the stream, nothing is uncaught', () async {
    final uncaught = <Object>[];
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final source = StreamController<int>(
        onCancel: () => Future<void>.error(StateError('cancel failed')),
      );
      final done = Completer<void>();
      StreamLoop.run<int>(
        (loop) => loop.forEach(source.stream, (int event) {
          throw const FormatException('unreadable');
        }),
      ).listen((_) {}, onError: errors.add, onDone: done.complete);
      source.add(1);
      await done.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }, (error, stackTrace) => uncaught.add(error));
    expect(errors, [isA<FormatException>()]);
    expect(uncaught, isEmpty);
  });

  group('a source that fails and whose cancel fails as well: its error '
      'ends the stream, nothing is uncaught', () {
    Stream<int> failing() {
      late final StreamController<int> source;
      source = StreamController<int>(
        onListen: () => source
          ..add(1)
          ..addError(StateError('shelf gone')),
        onCancel: () => Future<void>.error(StateError('cancel failed')),
      );
      return source.stream;
    }

    Future<(List<int>, List<Object>, List<Object>)> read(
      Stream<int> stream,
    ) async {
      final events = <int>[];
      final errors = <Object>[];
      final uncaught = <Object>[];
      await runZonedGuarded(() async {
        try {
          await stream.forEach(events.add);
        } on Object catch (error) {
          errors.add(error);
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }, (error, stackTrace) => uncaught.add(error));
      return (events, errors, uncaught);
    }

    test('read by StreamLoop.forEach', () async {
      final (events, errors, uncaught) = await read(
        StreamLoop.run<int>((loop) => loop.forEach(failing(), loop.add)),
      );
      expect(events, [1]);
      expect(errors, [
        isA<StateError>().having((e) => e.message, 'message', 'shelf gone'),
      ]);
      expect(uncaught, isEmpty);
    });

    test('read by a decoder through decodeCancellable', () async {
      Stream<int> decode(Stream<int> source) async* {
        await for (final event in source) {
          yield event * 10;
        }
      }

      final (events, errors, uncaught) = await read(
        decodeCancellable(failing(), decode),
      );
      expect(events, [10]);
      expect(errors, [
        isA<StateError>().having((e) => e.message, 'message', 'shelf gone'),
      ]);
      expect(uncaught, isEmpty);
    });
  });
}

/// A model whose first stream calls the tool `shelve` and whose next one
/// answers.
final class _ToolCallModel implements ChatModel {
  int streams = 0;

  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Future<ChatResponse> call(Prompt prompt) => throw UnimplementedError();

  @override
  Stream<ChatResponse> stream(Prompt prompt) {
    streams++;
    return Stream.value(
      streams == 1
          ? ChatResponse([
              Generation(
                AssistantMessage([
                  const ToolCallPart(id: 'c1', name: 'shelve', arguments: '{}'),
                ]),
                metadata: const ChatGenerationMetadata(
                  finishReason: 'tool_calls',
                  category: FinishReasonCategory.toolCall,
                ),
              ),
            ])
          : ChatResponse([Generation(AssistantMessage.text('Shelved'))]),
    );
  }
}

/// A tool loop whose doAfterStream waits for [release].
final class _SlowAfterStream extends ToolCallingAdvisor {
  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<ChatClientResponse> doAfterStream(
    ChatClientResponse response,
    StreamAdvisorChain chain,
  ) async {
    started.complete();
    await release.future;
    return response;
  }
}
