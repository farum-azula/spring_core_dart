import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, RetryTemplate, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_api.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_mapping.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_rate_limit.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on OpenAI's Chat Completions API ([OpenAiApi]), and on
/// every server compatible with it (Groq, vLLM, LM Studio, NVIDIA, ...)
/// through `spring.ai.openai.base-url`, on Microsoft Foundry (Azure
/// OpenAI) and on GitHub Models.
///
/// The prompt's system messages keep their place (role `system`, or
/// `developer` with `OpenAiChatOptions.systemRole`); user text, images (an
/// address, or the bytes as a `data:` URL), audio (`input_audio`, its
/// bytes) and PDFs (a `file`), the model's text and tool calls, and the
/// tools' results become the request's messages. The reasoning of a
/// compatible server (`reasoning_content`, `reasoning`) comes back as a
/// `ReasoningPart`, sent back as `reasoning_content` unless
/// `OpenAiChatOptions.replayReasoningContent` is `false`. A refusal is the
/// answer's text, of the kind `filtered`. An audio model's spoken answer
/// (`outputModalities` with `audio`) is a `MediaPart`, its transcript the
/// text; it is not sent back. A whole answer carries the rate limits of
/// its headers (`ChatResponseMetadata.rateLimit`).
///
/// A streamed answer asks for its usage (`stream_options.include_usage`)
/// and ends at `[DONE]`; a tool call comes in pieces and then whole. It
/// has no rate limits and no audio.
///
/// A successful answer that carries an `error` fails the call as a
/// streamed one does (a `TransientAiException` for a server error or a
/// rate limit, else a `NonTransientAiException`); one without `choices`
/// is a `NonTransientAiException` that names the call, the status, the
/// content type and the size, never the body; one whose choices are empty
/// is logged as a warning and is a response without generations, as in
/// Spring AI.
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `OpenAiChatModel` (whose SDK client retries by
/// itself, `spring.ai.openai.max-retries`; here the starter's
/// `retryTemplate`, as the other providers').
final class OpenAiChatModel implements ChatModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the streamed chunks.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  OpenAiChatModel(
    this._api,
    this.defaultOptions,
    this._mapper, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ChatModelObservations(
         AiProvider.openai.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  static const _log = SpringLog('spring.ai.openai');

  final OpenAiApi _api;
  final ObjectMapper _mapper;

  @override
  final OpenAiChatOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  bool _warnedTopK = false;

  @override
  Future<ChatResponse> call(Prompt prompt) => _observations.call(
    prompt,
    defaultOptions,
    () async {
      final body = request(prompt);
      final headers = _headers(prompt);
      final (completion, rateLimit) = await RetryUtils.execute(
        retryTemplate,
        () async {
          final entity = await _api.chatCompletions(body, headers: headers);
          return (
            openAiCompletion(entity),
            OpenAiRateLimit.from(entity.headers),
          );
        },
      );
      if (completion.choices case []) {
        _log.warning(
          'No choices returned for the OpenAI chat completion of '
          '${body.model}',
        );
        return ChatResponse(const []);
      }
      return openAiResponse(
        completion,
        rateLimit: rateLimit,
        audioFormat: body.audio?.format,
      );
    },
  );

  @override
  Stream<ChatResponse> stream(Prompt prompt) => _observations.stream(
    prompt,
    defaultOptions,
    () => _api
        .streamChatCompletions(
          request(prompt, stream: true),
          headers: _headers(prompt),
        )
        .transform(OpenAiStreamDecoder(_mapper)),
  );

  Map<String, String> _headers(Prompt prompt) =>
      defaultOptions.mergedWith(prompt.options).customHeaders;

  /// The request of [prompt], with the default options under its own.
  OpenAiChatRequest request(Prompt prompt, {bool? stream}) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No OpenAI model: set spring.ai.openai.chat.model '
        "(such as gpt-6.1-terra) or the prompt's model option",
      );
    }
    if (!_warnedTopK && options.topK != null) {
      _warnedTopK = true;
      _log.warning(
        'topK is not sent: Chat Completions has no such parameter '
        "(a compatible server's top_k goes in extraBody)",
      );
    }
    final completionTokens = options.maxCompletionTokens;
    final audio = options.outputAudio;
    final streamOptions = options.streamOptions;
    return OpenAiChatRequest(
      model: model,
      messages: openAiMessages(
        prompt.messages,
        systemRole: options.systemRole,
        replayReasoningContent: options.replayReasoningContent ?? true,
      ),
      maxTokens: completionTokens == null ? options.maxTokens : null,
      maxCompletionTokens: completionTokens,
      temperature: options.temperature,
      topP: options.topP,
      frequencyPenalty: options.frequencyPenalty,
      presencePenalty: options.presencePenalty,
      stop: _nonEmpty(options.stopSequences),
      seed: options.seed,
      logitBias: _nonEmptyMap(options.logitBias),
      logprobs: options.logprobs,
      topLogprobs: options.topLogprobs,
      n: options.n,
      modalities: options.outputModalities
          ?.map((modality) => modality.toLowerCase())
          .toList(),
      audio: audio == null
          ? null
          : OpenAiAudioParameters(
              voice: audio.voice?.toLowerCase(),
              format: audio.format,
            ),
      tools: openAiTools(
        options.toolCallbacks,
        strict: options.strict ?? false,
      ),
      toolChoice: openAiToolChoice(options.toolChoice),
      parallelToolCalls: options.parallelToolCalls,
      responseFormat: openAiResponseFormat(options),
      reasoningEffort: options.reasoningEffort?.toLowerCase(),
      verbosity: options.verbosity,
      serviceTier: options.serviceTier,
      promptCacheKey: options.promptCacheKey,
      safetyIdentifier: options.safetyIdentifier,
      user: options.user,
      store: options.store,
      metadata: _nonEmptyMap(options.metadata),
      stream: stream,
      streamOptions: stream == true
          ? OpenAiStreamOptions(
              includeUsage: streamOptions?.includeUsage ?? true,
              includeObfuscation: streamOptions?.includeObfuscation,
              additionalProperties:
                  streamOptions?.additionalProperties ?? const {},
            )
          : null,
      extra: options.extraBody,
    );
  }

  static List<T>? _nonEmpty<T>(List<T>? values) =>
      values == null || values.isEmpty ? null : values;

  static Map<String, V>? _nonEmptyMap<V>(Map<String, V>? values) =>
      values == null || values.isEmpty ? null : values;
}
