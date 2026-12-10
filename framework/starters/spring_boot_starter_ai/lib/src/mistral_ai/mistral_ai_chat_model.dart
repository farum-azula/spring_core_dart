import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, RetryTemplate, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_mapping.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_messages.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on Mistral AI's chat API ([MistralAiApi]).
///
/// The prompt's system messages keep their place; user text, images (an
/// address, or the bytes as a `data:` URL) and documents (an address),
/// the model's text, its thinking (sent back with its signature), its
/// tool calls and the tools' results become the request's messages. A
/// chunk of a kind this version does not know (a `reference`) comes back
/// as an `UnknownPart` and goes back as it came. The answer's schema is a
/// strict `json_schema` format. `topK` is not sent: Mistral AI's API has
/// no `top_k` (a warning is logged once).
///
/// A successful answer (or a streamed chunk) that carries an `error`
/// fails with a `NonTransientAiException` of its message; one without
/// `choices` is a `NonTransientAiException` that names the call, the
/// status, the content type and the size, never the body; one whose
/// choices are empty is logged as a warning and is a response without
/// generations (with the answer's metadata, as Spring AI maps it).
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `MistralAiChatModel`.
final class MistralAiChatModel implements ChatModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the streamed chunks.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  MistralAiChatModel(
    this._api,
    this.defaultOptions,
    this._mapper, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ChatModelObservations(
         AiProvider.mistralAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  static const _log = SpringLog('spring.ai.mistralai');

  final MistralAiApi _api;
  final ObjectMapper _mapper;

  @override
  final MistralAiChatOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  bool _warnedTopK = false;

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      _observations.call(prompt, defaultOptions, () async {
        final body = request(prompt);
        final completion = await RetryUtils.execute(
          retryTemplate,
          () async => mistralAiCompletion(await _api.chatCompletions(body)),
        );
        if (completion.choices case []) {
          _log.warning(
            'No choices returned for the Mistral AI chat completion of '
            '${body.model}',
          );
        }
        return mistralAiResponse(completion);
      });

  @override
  Stream<ChatResponse> stream(Prompt prompt) => _observations.stream(
    prompt,
    defaultOptions,
    () => _api
        .streamChatCompletions(request(prompt, stream: true))
        .transform(MistralAiStreamDecoder(_mapper)),
  );

  /// The request of [prompt], with the default options under its own.
  MistralAiChatRequest request(Prompt prompt, {bool? stream}) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Mistral AI model: set spring.ai.mistralai.chat.model '
        "(such as mistral-large-4-0) or the prompt's model option",
      );
    }
    if (!_warnedTopK && options.topK != null) {
      _warnedTopK = true;
      _log.warning("topK is not sent: Mistral AI's API has no top_k");
    }
    return MistralAiChatRequest(
      model: model,
      messages: mistralAiMessages(prompt.messages),
      tools: mistralAiTools(options.toolCallbacks) ?? options.tools,
      toolChoice: options.toolChoice?.name,
      temperature: options.temperature,
      topP: options.topP,
      maxTokens: options.maxTokens,
      n: options.n,
      presencePenalty: options.presencePenalty,
      frequencyPenalty: options.frequencyPenalty,
      stream: stream,
      safePrompt: options.safePrompt,
      stop: options.stopSequences,
      reasoningEffort: options.reasoningEffort,
      randomSeed: options.randomSeed,
      responseFormat: mistralAiResponseFormat(options),
    );
  }
}
