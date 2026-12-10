import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, RetryTemplate, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_interactions.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_mapping.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on Google's Interactions API ([GoogleGenAiApi]), the
/// Gemini API's with an API key. Vertex AI is not possible yet.
///
/// Every call sends the whole conversation (no `previous_interaction_id`)
/// with `store: false` unless `GoogleGenAiChatOptions.store` asks
/// otherwise: nothing is kept on Google's servers. The prompt's system
/// messages become the system instruction; user text and files (images,
/// audio, video, PDF and other documents: bytes or an address), the
/// model's text and files, its function calls, its thoughts (sent back
/// unchanged with their signatures) and the tools' results become the
/// input steps. A step of a kind this version does not know (a server-side
/// tool's call and result) comes back as an `UnknownPart` and goes back as
/// it came; the server-side tools' calls and results are also in the
/// message's metadata `serverSideToolInvocations`, as Spring AI gives
/// them. The answer's JSON schema is `response_format`.
///
/// `GoogleGenAiChatOptions.googleSearchRetrieval` adds Google Search
/// (`google_search`) to the tools, its searches and results coming back
/// as those steps; the labels, the safety settings and the service tier
/// are sent only when set.
///
/// `temperature`, `topP`, `topK` and the penalties are not sent (a warning
/// is logged once): see `GoogleGenAiChatOptions`.
///
/// A successful answer that carries Google's `error` in place of an
/// interaction fails the call with it; an interaction that did not fail
/// and has no `steps` is a `NonTransientAiException` that names the call,
/// the status, the content type and the size, never the body; one whose
/// steps are empty is logged as a warning and is one generation without
/// parts, carrying its end. A prompt a filter blocked is no error: its
/// failed interaction is a generation of the kind `filtered` (Spring AI,
/// on `generateContent`, reads a blocked prompt's missing candidates as
/// no generations).
///
/// A call is tried again by [retryTemplate], also when the interaction
/// failed with a transient error (`service_unavailable`); a stream is
/// not. Each call and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `GoogleGenAiChatModel` (on `generateContent` through
/// Google's SDK; this one is on the Interactions API).
final class GoogleGenAiChatModel implements ChatModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the streamed events.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  GoogleGenAiChatModel(
    this._api,
    this.defaultOptions,
    this._mapper, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ChatModelObservations(
         AiProvider.googleGenAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  static const _log = SpringLog('spring.ai.google.genai');

  final GoogleGenAiApi _api;
  final ObjectMapper _mapper;

  @override
  final GoogleGenAiChatOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  bool _warnedUnsent = false;

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      _observations.call(prompt, defaultOptions, () async {
        final body = request(prompt);
        final extended = _extendedUsage(prompt);
        return await RetryUtils.execute(retryTemplate, () async {
          final interaction = googleGenAiInteraction(
            await _api.createInteraction(body),
          );
          if (interaction.steps case [] when interaction.status != 'failed') {
            _log.warning(
              'No steps returned for the Google GenAI interaction of '
              '${body.model}',
            );
          }
          return googleGenAiResponse(interaction, extended: extended);
        });
      });

  @override
  Stream<ChatResponse> stream(Prompt prompt) => _observations.stream(
    prompt,
    defaultOptions,
    () => _api
        .streamInteraction(request(prompt, stream: true))
        .transform(
          GoogleGenAiStreamDecoder(_mapper, extended: _extendedUsage(prompt)),
        ),
  );

  bool _extendedUsage(Prompt prompt) =>
      defaultOptions.mergedWith(prompt.options).includeExtendedUsageMetadata ??
      true;

  /// The request of [prompt], with the default options under its own.
  GoogleGenAiInteractionRequest request(Prompt prompt, {bool? stream}) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Google GenAI model: set spring.ai.google.genai.chat.model '
        "(such as gemini-3.8-flash) or the prompt's model option",
      );
    }
    if (!_warnedUnsent &&
        (options.temperature != null ||
            options.topP != null ||
            options.topK != null ||
            options.frequencyPenalty != null ||
            options.presencePenalty != null)) {
      _warnedUnsent = true;
      _log.warning(
        'temperature, topP, topK and the penalties are not sent: the '
        'Interactions API has no topK nor penalties, and Gemini 4 and 3.6+ '
        'ignore the deprecated temperature and topP',
      );
    }
    final thoughts = options.includeThoughts;
    final config = GoogleGenAiGenerationConfig(
      maxOutputTokens: options.maxTokens,
      stopSequences: options.stopSequences,
      thinkingLevel: options.thinkingLevel?.name,
      thinkingSummaries: thoughts == null ? null : (thoughts ? 'auto' : 'none'),
      toolChoice: googleGenAiToolChoice(options.toolChoice),
    );
    final configured =
        config.maxOutputTokens != null ||
        config.stopSequences != null ||
        config.thinkingLevel != null ||
        config.thinkingSummaries != null ||
        config.toolChoice != null;
    return GoogleGenAiInteractionRequest(
      model: model,
      input: googleGenAiInput(prompt.messages),
      systemInstruction: googleGenAiSystemInstruction(prompt.messages),
      tools: googleGenAiTools(
        options.toolCallbacks,
        googleSearch: options.googleSearchRetrieval ?? false,
      ),
      generationConfig: configured ? config : null,
      responseFormat: googleGenAiResponseFormat(options),
      safetySettings: switch (options.safetySettings) {
        final settings? when settings.isNotEmpty => settings,
        _ => null,
      },
      labels: switch (options.labels) {
        final labels? when labels.isNotEmpty => labels,
        _ => null,
      },
      serviceTier: options.serviceTier?.name,
      store: options.store ?? false,
      stream: stream,
    );
  }
}
