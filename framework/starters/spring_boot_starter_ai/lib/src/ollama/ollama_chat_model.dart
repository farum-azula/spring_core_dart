import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show InitializingBean, ObjectMapper, ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_api.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_chat_options.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_mapping.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_messages.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_model_manager.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on Ollama's chat API ([OllamaApi]): a local server by
/// default, or Ollama's cloud with `spring.ai.ollama.api-key`.
///
/// The prompt's system messages keep their place; user text and images
/// (their bytes, in base64), the model's text, thinking (sent back as
/// Ollama's `thinking`) and tool calls, and the tools' results (with the
/// tool's name and the call's id) become the request's messages. The
/// answer's schema is `format`.
///
/// A streamed answer is newline-delimited JSON; each tool call comes
/// whole. Ollama sends no id of an answer.
///
/// As a bean, the model pulls its model at startup as its
/// [ModelManagementOptions] say (by default it pulls nothing); a pull is
/// awaited by `refreshAsync()` (`runApplicationAsync`).
///
/// A successful answer that carries an `error` fails the call with a
/// `TransientAiException`, as a streamed line's does; one without
/// `message` is a `NonTransientAiException` that names the call, the
/// status, the content type and the size, never the body.
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `OllamaChatModel`.
final class OllamaChatModel implements ChatModel, InitializingBean {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the streamed lines.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  OllamaChatModel(
    this._api,
    this.defaultOptions,
    this._mapper, {
    ModelManagementOptions modelManagementOptions =
        const ModelManagementOptions(),
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  }) : modelManager = OllamaModelManager(
         _api,
         _mapper,
         modelManagementOptions,
       ),
       retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ChatModelObservations(
         AiProvider.ollama.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OllamaApi _api;
  final ObjectMapper _mapper;

  @override
  final OllamaChatOptions defaultOptions;

  /// What pulls the model.
  final OllamaModelManager modelManager;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  /// Pulls the default model and the additional ones, as the
  /// [ModelManagementOptions] say; nothing to wait for when they pull
  /// nothing.
  @override
  FutureOr<void> afterPropertiesSet() =>
      modelManager.initialize(defaultOptions.model);

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      _observations.call(prompt, defaultOptions, () async {
        final body = request(prompt, stream: false);
        return ollamaResponse(
          await RetryUtils.execute(
            retryTemplate,
            () async => ollamaChat(await _api.chat(body)),
          ),
        );
      });

  @override
  Stream<ChatResponse> stream(Prompt prompt) => _observations.stream(
    prompt,
    defaultOptions,
    () => _api
        .streamChat(request(prompt, stream: true))
        .transform(OllamaStreamDecoder(_mapper)),
  );

  /// The request of [prompt], with the default options under its own.
  OllamaChatRequest request(Prompt prompt, {required bool stream}) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Ollama model: set spring.ai.ollama.chat.model '
        "(such as qwen3:8b) or the prompt's model option",
      );
    }
    final parameters = options.toMap();
    return OllamaChatRequest(
      model: model,
      messages: ollamaMessages(prompt.messages),
      stream: stream,
      tools: ollamaTools(options.toolCallbacks),
      format: options.format,
      options: parameters.isEmpty ? null : parameters,
      think: options.think?.value,
      keepAlive: options.keepAlive,
      truncate: options.truncate,
    );
  }
}
