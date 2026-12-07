import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, ObservationRegistry, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/message_aggregator.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The context of a chat model's observation: the prompt with the
/// model's default options under its own, the provider, whether it is a
/// stream, and the answer (a stream's gathered into one).
///
/// Spring AI (Java): `ChatModelObservationContext`.
final class ChatModelObservationContext
    extends ModelObservationContext<Prompt, ChatResponse> {
  /// The context of [prompt] to [provider] (an `AiProvider` value).
  ChatModelObservationContext(
    Prompt prompt, {
    required String provider,
    this.streaming = false,
  }) : super(
         prompt,
         AiOperationMetadata(AiOperationType.chat.value, provider),
       );

  /// Whether the answer is streamed.
  final bool streaming;

  /// The chat model context of the observation of [context]; `null` for
  /// another observation.
  static ChatModelObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final ChatModelObservationContext chat => chat,
        _ => null,
      };
}

/// What a chat model's observation is called and tagged with.
///
/// Spring AI (Java): `ChatModelObservationConvention`.
abstract interface class ChatModelObservationConvention
    implements AiObservationConvention<ChatModelObservationContext> {}

/// Spring AI's names and tags of a chat model's observation:
/// `gen_ai.client.operation`, contextual name `chat <model>`.
///
/// - Low cardinality: `gen_ai.operation.name`, `gen_ai.system`,
///   `gen_ai.request.model` and `gen_ai.response.model` (`none` when
///   unknown).
/// - High cardinality: the request's penalties, most tokens, stop
///   sequences, `stream`, temperature, tool names, top K and top P; the
///   answer's finish reasons and id; the usage (the cache's tokens when
///   told).
///
/// Extend it to change one tag.
///
/// Spring AI (Java): `DefaultChatModelObservationConvention`.
class DefaultChatModelObservationConvention
    implements ChatModelObservationConvention {
  /// The convention.
  const DefaultChatModelObservationConvention();

  /// The observation's name.
  static const defaultName = 'gen_ai.client.operation';

  @override
  String get name => defaultName;

  @override
  String? contextualName(ChatModelObservationContext context) {
    final operation = context.operationMetadata.operationType;
    return switch (context.request.options?.model) {
      final model? when model.isNotEmpty => '$operation $model',
      _ => operation,
    };
  }

  @override
  Map<String, String> lowCardinalityKeyValues(
    ChatModelObservationContext context,
  ) => {
    AiObservationAttributes.aiOperationType.value:
        context.operationMetadata.operationType,
    AiObservationAttributes.aiProvider.value:
        context.operationMetadata.provider,
    AiObservationAttributes.requestModel.value: _text(
      context.request.options?.model,
    ),
    AiObservationAttributes.responseModel.value: _text(
      context.response?.metadata.model,
    ),
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    ChatModelObservationContext context,
  ) {
    final options = context.request.options;
    final response = context.response;
    final usage = response?.metadata.usage;
    final tools = {
      for (final tool in options?.toolCallbacks ?? const <ToolCallback>[])
        tool.definition.name,
    };
    final reasons = [
      for (final generation in response?.results ?? const <Generation>[])
        if (generation.metadata.finishReason case final reason?
            when reason.isNotEmpty)
          reason,
    ];
    final id = response?.metadata.id;
    return {
      AiObservationAttributes.requestFrequencyPenalty.value: ?options
          ?.frequencyPenalty
          ?.toString(),
      AiObservationAttributes.requestMaxTokens.value: ?options?.maxTokens
          ?.toString(),
      AiObservationAttributes.requestPresencePenalty.value: ?options
          ?.presencePenalty
          ?.toString(),
      if (options?.stopSequences case final stops? when stops.isNotEmpty)
        AiObservationAttributes.requestStopSequences.value:
            ObservabilityHelper.concatenateStrings(stops),
      if (context.streaming)
        AiObservationAttributes.requestStream.value: 'true',
      AiObservationAttributes.requestTemperature.value: ?options?.temperature
          ?.toString(),
      if (tools.isNotEmpty)
        AiObservationAttributes.requestToolNames.value:
            ObservabilityHelper.concatenateStrings(tools),
      AiObservationAttributes.requestTopK.value: ?options?.topK?.toString(),
      AiObservationAttributes.requestTopP.value: ?options?.topP?.toString(),
      if (reasons.isNotEmpty)
        AiObservationAttributes.responseFinishReasons.value:
            ObservabilityHelper.concatenateStrings(reasons),
      if (id != null && id.isNotEmpty)
        AiObservationAttributes.responseId.value: id,
      if (usage != null) ...{
        AiObservationAttributes.usageCacheWriteInputTokens.value: ?usage
            .cacheWriteInputTokens
            ?.toString(),
        AiObservationAttributes.usageCacheReadInputTokens.value: ?usage
            .cacheReadInputTokens
            ?.toString(),
        AiObservationAttributes.usageInputTokens.value: '${usage.promptTokens}',
        AiObservationAttributes.usageOutputTokens.value:
            '${usage.completionTokens}',
        AiObservationAttributes.usageTotalTokens.value: '${usage.totalTokens}',
      },
    };
  }

  static String _text(String? value) =>
      value == null || value.isEmpty ? 'none' : value;
}

/// The observations of a chat model's calls and streams: what every
/// provider's model runs its work in, so each records the same.
///
/// Each call or listen of a stream is an observation of [registry] named
/// by [convention] (Spring AI's `gen_ai.client.operation` by default),
/// a child of the observation it runs in (a `ChatClient` call, an
/// advisor). With `ObservationRegistry.noop`, or a registry without
/// handlers, the work runs as it is: nothing is made, nothing measured.
///
/// Spring AI (Java): what each model does with
/// `ChatModelObservationDocumentation.CHAT_MODEL_OPERATION`.
final class ChatModelObservations {
  /// The observations of [provider]'s model (an `AiProvider` value) in
  /// [registry] (none by default), named by [convention].
  ChatModelObservations(
    this.provider, {
    ObservationRegistry? registry,
    ChatModelObservationConvention? convention,
  }) : registry = registry ?? ObservationRegistry.noop,
       convention = convention ?? const DefaultChatModelObservationConvention();

  /// The provider, such as `anthropic`.
  final String provider;

  /// Where the observations are made.
  final ObservationRegistry registry;

  /// What they are called and tagged with.
  final ChatModelObservationConvention convention;

  /// The response [work] gives to [prompt], in an observation; the
  /// prompt's options are merged over [defaultOptions] for its tags.
  Future<ChatResponse> call(
    Prompt prompt,
    ChatOptions defaultOptions,
    Future<ChatResponse> Function() work,
  ) {
    final observation = registry.observation(convention.name);
    if (observation.isNoop) {
      return work();
    }
    final context = _context(prompt, defaultOptions, streaming: false);
    return AiObservations.run(observation, convention, context, () async {
      final response = await work();
      context.response = response;
      return response;
    });
  }

  /// The responses [work] streams to [prompt], in an observation for each
  /// listen; the whole answer is its response.
  Stream<ChatResponse> stream(
    Prompt prompt,
    ChatOptions defaultOptions,
    Stream<ChatResponse> Function() work,
  ) {
    if (registry.observation(convention.name).isNoop) {
      return work();
    }
    return AiObservations.stream(
      registry,
      convention,
      () => _context(prompt, defaultOptions, streaming: true),
      (context) => MessageAggregator.aggregating(
        work(),
        (whole) => context.response = whole,
      ),
    );
  }

  ChatModelObservationContext _context(
    Prompt prompt,
    ChatOptions defaultOptions, {
    required bool streaming,
  }) => ChatModelObservationContext(
    Prompt(
      prompt.messages,
      options: defaultOptions.mergedWith(prompt.options),
    ),
    provider: provider,
    streaming: streaming,
  );
}

/// Counts the tokens of every chat model call into an [AiMeterRegistry]
/// (`gen_ai.client.token.usage`).
///
/// Spring AI (Java): `ChatModelMeterObservationHandler`.
final class ChatModelMeterObservationHandler extends ObservationHandler {
  /// The handler counting into [meterRegistry].
  const ChatModelMeterObservationHandler(this.meterRegistry);

  /// Where the tokens are counted.
  final AiMeterRegistry meterRegistry;

  @override
  void onStop(ObservationContext context) {
    if (ChatModelObservationContext.of(context)?.response
        case final response?) {
      ModelUsageMetricsGenerator.generate(
        response.metadata.usage,
        context,
        meterRegistry,
      );
    }
  }
}

/// Logs the text of the prompt of every chat model call, at the info
/// level: on with `spring.ai.chat.observations.log-prompt: true`, never
/// in production (the prompts hold what users wrote).
///
/// Spring AI (Java): `ChatModelPromptContentObservationHandler`.
final class ChatModelPromptContentObservationHandler
    extends ObservationHandler {
  /// The handler, logging to [log].
  const ChatModelPromptContentObservationHandler({
    this.log = const SpringLog('spring.ai.chat.observation'),
  });

  /// Where the prompts are logged.
  final SpringLog log;

  @override
  void onStop(ObservationContext context) {
    if (ChatModelObservationContext.of(context) case final chat?) {
      final texts = [for (final message in chat.request.messages) message.text];
      log.info(
        'Chat Model Prompt Content:\n'
        '${ObservabilityHelper.concatenateStrings(texts)}',
      );
    }
  }
}

/// Logs the text of the answer of every chat model call, at the info
/// level: on with `spring.ai.chat.observations.log-completion: true`,
/// never in production.
///
/// Spring AI (Java): `ChatModelCompletionObservationHandler`.
final class ChatModelCompletionObservationHandler extends ObservationHandler {
  /// The handler, logging to [log].
  const ChatModelCompletionObservationHandler({
    this.log = const SpringLog('spring.ai.chat.observation'),
  });

  /// Where the answers are logged.
  final SpringLog log;

  @override
  void onStop(ObservationContext context) {
    if (ChatModelObservationContext.of(context) case final chat?) {
      final texts = [
        for (final generation in chat.response?.results ?? const <Generation>[])
          if (generation.output.text.isNotEmpty) generation.output.text,
      ];
      log.info(
        'Chat Model Completion:\n'
        '${ObservabilityHelper.concatenateStrings(texts)}',
      );
    }
  }
}
