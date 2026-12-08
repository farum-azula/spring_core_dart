import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show BeanFactory, BeanFactoryAware, ObservationRegistry;
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/message_aggregator.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';

/// A chat model for tests: answers with what the test scripted, in order,
/// and keeps every prompt it was asked.
///
/// ```dart
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
/// import 'package:spring_boot_starter_ai/testing.dart';
/// import 'package:test/test.dart';
///
/// void main() {
///   test('the client answers with the model text', () async {
///     final model = MockChatModel()..respond('Dune');
///     final chat = ChatClient.create(model);
///     expect(await chat.prompt('A book?').call().content(), 'Dune');
///     expect(model.prompts.single.userMessage!.text, 'A book?');
///   });
///
///   test('a script of several answers, in order', () async {
///     final model = MockChatModel()
///       ..respondToolCalls([
///         const ToolCallPart(id: '1', name: 'findBooks', arguments: '{}'),
///       ])
///       ..respondStream(['Du', 'ne']);
///     final first = await model.call(Prompt.text('Find a book'));
///     expect(first.hasToolCalls, isTrue);
///     final pieces = model.stream(Prompt.text('Its title?'));
///     expect(await pieces.map((r) => r.text).join(), 'Dune');
///   });
/// }
/// ```
///
/// The last answer repeats once the script is used up; a call without any
/// scripted answer fails with a `StateError`.
///
/// Each call and each listen of a stream is an observation
/// (`gen_ai.client.operation`, provider `mock`), as the providers' models
/// make: in the `observationRegistry` the constructor is given; else, as
/// a bean (`BeanOverride<ChatModel>`, a `@TestBean`, `withBean`), in the
/// context's `ObservationRegistry`, found at the first call; else in
/// none. So the usage a test scripts (`respond(usage:)`,
/// `respondStream(usage:)`) reaches an `AiMeterRegistry` bean and the
/// observation handlers.
final class MockChatModel implements ChatModel, BeanFactoryAware {
  /// A model with [defaultOptions] and nothing scripted yet, observed in
  /// `observationRegistry` when given.
  MockChatModel({
    this.defaultOptions = const ChatOptions(),
    this._observationRegistry,
  });

  @override
  final ChatOptions defaultOptions;

  final ObservationRegistry? _observationRegistry;
  BeanFactory? _beanFactory;
  ChatModelObservations? _observations;

  /// The context's factory, whose `ObservationRegistry` observes the
  /// calls when the constructor was given none; the container calls it
  /// (again for each context the model is a bean of).
  @override
  void setBeanFactory(BeanFactory beanFactory) {
    _beanFactory = beanFactory;
    _observations = null;
  }

  ChatModelObservations get _observed =>
      _observations ??= ChatModelObservations(
        'mock',
        registry:
            _observationRegistry ??
            _beanFactory?.findBean<ObservationRegistry>(),
      );

  final List<Object> _answers = [];
  int _next = 0;

  /// Every prompt asked, oldest first.
  final List<Prompt> prompts = [];

  /// The last prompt asked.
  Prompt get lastPrompt =>
      prompts.isEmpty ? throw StateError('No prompt yet') : prompts.last;

  /// Answers the next call with [text], ended for [category].
  void respond(
    String text, {
    FinishReasonCategory category = FinishReasonCategory.completed,
    Usage usage = Usage.empty,
  }) => respondWith(
    ChatResponse(
      [
        Generation(
          AssistantMessage.text(text),
          metadata: ChatGenerationMetadata(category: category),
        ),
      ],
      metadata: ChatResponseMetadata(usage: usage),
    ),
  );

  /// Answers the next call with the tool calls [calls].
  void respondToolCalls(List<ToolCallPart> calls) => respondWith(
    ChatResponse([
      Generation(
        AssistantMessage(calls),
        metadata: const ChatGenerationMetadata(
          category: FinishReasonCategory.toolCall,
        ),
      ),
    ]),
  );

  /// Answers the next call with [response] as it is.
  void respondWith(ChatResponse response) => _answers.add(response);

  /// Answers the next call by [answer], which sees the prompt.
  void respondBy(FutureOr<ChatResponse> Function(Prompt prompt) answer) =>
      _answers.add(answer);

  /// Answers the next streamed call with [chunks] of text, one response
  /// each, the last one ended for [category] with [usage], as a
  /// provider's stream ends.
  void respondStream(
    List<String> chunks, {
    FinishReasonCategory category = FinishReasonCategory.completed,
    Usage usage = Usage.empty,
  }) => _answers.add([
    for (final (i, chunk) in chunks.indexed)
      if (i == chunks.length - 1)
        ChatResponse(
          [
            Generation(
              AssistantMessage.text(chunk),
              metadata: ChatGenerationMetadata(
                finishReason: category.name,
                category: category,
              ),
            ),
          ],
          metadata: ChatResponseMetadata(usage: usage),
        )
      else
        ChatResponse([Generation(AssistantMessage.text(chunk))]),
  ]);

  Object _take() {
    if (_answers.isEmpty) {
      throw StateError('MockChatModel: no answer scripted');
    }
    final answer =
        _answers[_next < _answers.length ? _next : _answers.length - 1];
    if (_next < _answers.length) {
      _next++;
    }
    return answer;
  }

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      _observed.call(prompt, defaultOptions, () => _call(prompt));

  @override
  Stream<ChatResponse> stream(Prompt prompt) =>
      _observed.stream(prompt, defaultOptions, () => _stream(prompt));

  Future<ChatResponse> _call(Prompt prompt) async {
    prompts.add(prompt);
    return switch (_take()) {
      final ChatResponse response => response,
      final List<ChatResponse> chunks => await MessageAggregator.aggregate(
        Stream.fromIterable(chunks),
      ),
      final FutureOr<ChatResponse> Function(Prompt) answer => await answer(
        prompt,
      ),
      final other => throw StateError('Unknown answer $other'),
    };
  }

  Stream<ChatResponse> _stream(Prompt prompt) async* {
    prompts.add(prompt);
    switch (_take()) {
      case final List<ChatResponse> chunks:
        yield* Stream.fromIterable(chunks);
      case final ChatResponse response:
        yield response;
      case final FutureOr<ChatResponse> Function(Prompt) answer:
        yield await answer(prompt);
    }
  }

  /// Forgets the script and the prompts.
  void reset() {
    _answers.clear();
    _next = 0;
    prompts.clear();
  }
}
