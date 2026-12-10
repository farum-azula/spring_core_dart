import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, RetryTemplate, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_api.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_chat_options.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_mapping.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_messages.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_mapping.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on DeepSeek's chat API ([DeepSeekApi]), in OpenAI's
/// format.
///
/// The prompt's system messages keep their place; user text and images,
/// the model's text, its reasoning (sent back as `reasoning_content`,
/// which DeepSeek needs after a tool call), its tool calls and the tools'
/// results become the request's messages. The answer's
/// `reasoning_content` comes back as a `ReasoningPart`, a refusal as the
/// answer's text of the kind `filtered`. An `AssistantMessage` last in
/// the prompt with [prefixMetadataKey] set to `true` in its metadata is
/// the start of the answer (chat prefix completion, on `/beta`).
///
/// A streamed answer ends at `[DONE]`; its reasoning and text come as
/// they are written, a tool call in pieces and then whole.
///
/// A successful answer that carries an `error` fails the call as a
/// streamed one does; one without `choices` is a
/// `NonTransientAiException` that names the call, the status, the content
/// type and the size, never the body; one whose choices are empty is
/// logged as a warning and is a response without generations (with the
/// answer's metadata, as Spring AI maps an empty list).
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `DeepSeekChatModel`.
final class DeepSeekChatModel implements ChatModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the streamed chunks.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  DeepSeekChatModel(
    this._api,
    this.defaultOptions,
    this._mapper, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ChatModelObservations(
         AiProvider.deepseek.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// The key of an `AssistantMessage`'s metadata that makes it, set to
  /// `true` on the last message of a prompt, the start the answer goes on
  /// from (DeepSeek's chat prefix completion, a beta).
  ///
  /// ```dart
  /// Future<String> continueCode(ChatModel deepSeek) async {
  ///   final response = await deepSeek.call(
  ///     Prompt([
  ///       UserMessage('Write a quick sort in Python.'),
  ///       AssistantMessage.text(
  ///         'def quick_sort(items):',
  ///         metadata: {DeepSeekChatModel.prefixMetadataKey: true},
  ///       ),
  ///     ]),
  ///   );
  ///   return response.text;
  /// }
  /// ```
  ///
  /// Spring AI (Java): `DeepSeekChatModel.PREFIX_METADATA_KEY`.
  static const prefixMetadataKey = 'deepseek.prefix';

  static const _log = SpringLog('spring.ai.deepseek');

  final DeepSeekApi _api;
  final ObjectMapper _mapper;

  @override
  final DeepSeekChatOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  bool _warnedUnsent = false;
  bool _warnedThinking = false;

  @override
  Future<ChatResponse> call(Prompt prompt) => _observations.call(
    prompt,
    defaultOptions,
    () async {
      final body = request(prompt);
      final prefix = deepSeekIsPrefix(prompt.messages);
      final completion = await RetryUtils.execute(
        retryTemplate,
        () async => openAiCompletion(
          await (prefix
              ? _api.prefixCompletions(body)
              : _api.chatCompletions(body)),
          call: 'The DeepSeek chat completion',
        ),
      );
      if (completion.choices case []) {
        _log.warning(
          'No choices returned for the DeepSeek chat completion of '
          '${body.model}',
        );
      }
      return openAiResponse(completion);
    },
  );

  @override
  Stream<ChatResponse> stream(Prompt prompt) =>
      _observations.stream(prompt, defaultOptions, () {
        final body = request(prompt, stream: true);
        final events = deepSeekIsPrefix(prompt.messages)
            ? _api.streamPrefixCompletions(body)
            : _api.streamChatCompletions(body);
        return events.transform(OpenAiStreamDecoder(_mapper));
      });

  /// The request of [prompt], with the default options under its own.
  DeepSeekChatRequest request(Prompt prompt, {bool? stream}) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No DeepSeek model: set spring.ai.deepseek.chat.model '
        "(such as deepseek-flash) or the prompt's model option",
      );
    }
    if (!_warnedUnsent &&
        (options.frequencyPenalty != null ||
            options.presencePenalty != null ||
            options.topK != null)) {
      _warnedUnsent = true;
      _log.warning(
        'frequencyPenalty, presencePenalty and topK are not sent: DeepSeek '
        'ignores the penalties and has no top_k',
      );
    }
    final thinking = switch (options.thinking) {
      final thinking? => thinking.type == DeepSeekThinking.enabled.type,
      null => options.reasoningEffort != 'none',
    };
    if (!_warnedThinking &&
        thinking &&
        (options.temperature != null || options.topP != null)) {
      _warnedThinking = true;
      _log.warning(
        'temperature has no effect in thinking mode (DeepSeek thinks by '
        'default), and topP is mostly ignored: disable thinking to use them',
      );
    }
    final tools = openAiTools(options.toolCallbacks) ?? options.tools;
    return DeepSeekChatRequest(
      model: model,
      messages: deepSeekMessages(prompt.messages),
      maxTokens: options.maxTokens,
      responseFormat: options.responseFormat,
      stop: options.stopSequences,
      stream: stream,
      temperature: options.temperature,
      topP: options.topP,
      logprobs: options.logprobs,
      topLogprobs: options.topLogprobs,
      tools: tools,
      // A choice without tools is refused: sent only with them.
      toolChoice: tools?.isEmpty ?? true ? null : options.toolChoice?.value,
      thinking: options.thinking,
      reasoningEffort: options.reasoningEffort,
    );
  }
}
