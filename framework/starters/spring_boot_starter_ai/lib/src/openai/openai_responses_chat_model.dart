import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, RetryTemplate, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_api.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_mapping.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_options.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on OpenAI's Responses API ([OpenAiApi]), chosen with
/// `spring.ai.openai.chat.api: responses`.
///
/// Every call is stateless: the whole conversation sent (no
/// `previous_response_id`) with `store: false`, nothing kept on OpenAI's
/// servers, and the reasoning's encrypted content asked for
/// (`include: ["reasoning.encrypted_content"]`). The first system
/// message is the `instructions`, a later one a `developer` message; the
/// user's messages are text, images and files (a PDF); the model's text,
/// its function calls and its reasoning items, which come back as
/// `ReasoningPart`s (the summary as text with
/// `OpenAiResponsesChatOptions.reasoningSummary`) holding the item with
/// its encrypted content, go back unchanged; an item of a kind this
/// version does not know (a hosted tool's call) comes back as an
/// `UnknownPart` and goes back as it came. The answer's JSON schema is
/// `text.format`.
///
/// Stop sequences, `topK` and the penalties are not sent: the Responses
/// API has none of them (a warning is logged once).
///
/// A `failed` answer, or a successful one that carries an `error`, fails
/// the call with its error; one without `output` is a
/// `NonTransientAiException` that names the call, the status, the content
/// type and the size, never the body; one whose output is empty is logged
/// as a warning and is one generation without parts, as Spring AI maps it.
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `OpenAiResponsesChatModel` (whose SDK client retries
/// by itself, `spring.ai.openai.max-retries`; here the starter's
/// `retryTemplate`, as the other providers').
final class OpenAiResponsesChatModel implements ChatModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the streamed events.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  OpenAiResponsesChatModel(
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
  final OpenAiResponsesChatOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  bool _warnedUnsent = false;

  @override
  Future<ChatResponse> call(Prompt prompt) => _observations.call(
    prompt,
    defaultOptions,
    () async {
      final body = request(prompt);
      final headers = _headers(prompt);
      final response = await RetryUtils.execute(
        retryTemplate,
        () async =>
            openAiResponsesAnswer(await _api.responses(body, headers: headers)),
      );
      if (response.output case []) {
        _log.warning(
          'No output returned for the OpenAI response of ${body.model}',
        );
      }
      return openAiResponsesResponse(response);
    },
  );

  @override
  Stream<ChatResponse> stream(Prompt prompt) => _observations.stream(
    prompt,
    defaultOptions,
    () => _api
        .streamResponses(
          request(prompt, stream: true),
          headers: _headers(prompt),
        )
        .transform(OpenAiResponsesStreamDecoder(_mapper)),
  );

  Map<String, String> _headers(Prompt prompt) =>
      defaultOptions.mergedWith(prompt.options).customHeaders;

  /// The request of [prompt], with the default options under its own.
  OpenAiResponsesRequest request(Prompt prompt, {bool? stream}) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No OpenAI model: set spring.ai.openai.responses.model '
        "(such as gpt-6.1-terra) or the prompt's model option",
      );
    }
    if (!_warnedUnsent &&
        (options.topK != null ||
            options.stopSequences != null ||
            options.frequencyPenalty != null ||
            options.presencePenalty != null)) {
      _warnedUnsent = true;
      _log.warning(
        'topK, stop sequences and the penalties are not sent: the '
        'Responses API has none of them',
      );
    }
    final effort = options.reasoningEffort?.toLowerCase();
    final summary = options.reasoningSummary?.toLowerCase();
    final (instructions, input) = openAiInput(prompt.messages);
    return OpenAiResponsesRequest(
      model: model,
      input: input,
      instructions: instructions,
      include: options.includes,
      maxOutputTokens: options.maxOutputTokens ?? options.maxTokens,
      temperature: options.temperature,
      topP: options.topP,
      tools: openAiResponsesTools(
        options.toolCallbacks,
        strict: options.strict,
        hosted: options.hostedTools,
      ),
      toolChoice: openAiResponsesToolChoice(options.toolChoice),
      parallelToolCalls: options.parallelToolCalls,
      maxToolCalls: options.maxToolCalls,
      reasoning: effort == null && summary == null
          ? null
          : OpenAiReasoning(effort: effort, summary: summary),
      text: openAiResponsesText(options),
      truncation: options.truncation,
      serviceTier: options.serviceTier,
      promptCacheKey: options.promptCacheKey,
      safetyIdentifier: options.safetyIdentifier,
      metadata: options.metadata == null || options.metadata!.isEmpty
          ? null
          : options.metadata,
      store: false,
      stream: stream,
      extra: options.extraBody,
    );
  }
}
