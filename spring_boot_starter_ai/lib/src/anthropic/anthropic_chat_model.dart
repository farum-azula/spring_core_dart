import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate, SpringLog;
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_api.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_chat_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_mapping.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_rate_limit.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The chat model on Anthropic's Messages API ([AnthropicApi]).
///
/// The prompt's system messages become the request's system block (or
/// blocks); user text, images, PDFs and plain-text documents, the model's
/// text, thinking (sent back with its signature) and tool calls, and the
/// tools' results become the turns' blocks; the options' citation
/// documents go before the first user message. A block of a kind this
/// version does not know (a web search's use and result, say) comes back
/// as an `UnknownPart` and goes back as it came.
///
/// The options' prompt caching places `cache_control` breakpoints (4 at
/// most) on the system prompt, the citation documents, the last user
/// text, the last tool result and the last tool; the web search and the
/// Agent Skills' code execution are offered with the application's tools,
/// the tool choice only when there are tools. The citations of the answer
/// are in the response metadata `citations` and `citationCount`, the web
/// search's pages in `web-search-results`. A call's answer has the rate
/// limits of its headers (`ChatResponseMetadata.rateLimit`, an
/// `AnthropicRateLimit`); a stream's has none.
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `AnthropicChatModel` (whose SDK client retries by
/// itself, `spring.ai.anthropic.max-retries`; here the starter's
/// `retryTemplate`, as the other providers').
final class AnthropicChatModel implements ChatModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  AnthropicChatModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ChatModelObservations(
         AiProvider.anthropic.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  static const _log = SpringLog('spring.ai.anthropic');

  final AnthropicApi _api;

  @override
  final AnthropicChatOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ChatModelObservations _observations;

  bool _warnedSampling = false;

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      _observations.call(prompt, defaultOptions, () async {
        final options = defaultOptions.mergedWith(prompt.options);
        final body = _request(prompt, options);
        final headers = anthropicHeaders(options);
        final entity = await RetryUtils.execute(
          retryTemplate,
          () => _api.messages(body, headers: headers),
        );
        final message =
            entity.body ?? (throw StateError('The message had no body'));
        return anthropicResponse(
          message,
          rateLimit: AnthropicRateLimit.from(entity.headers),
        );
      });

  @override
  Stream<ChatResponse> stream(Prompt prompt) =>
      _observations.stream(prompt, defaultOptions, () {
        final options = defaultOptions.mergedWith(prompt.options);
        return _api
            .streamMessages(
              _request(prompt, options, stream: true),
              headers: anthropicHeaders(options),
            )
            .transform(const AnthropicStreamDecoder());
      });

  /// The request of [prompt], with the default options under its own.
  ///
  /// Spring AI (Java): `AnthropicChatModel.createRequest`.
  AnthropicRequest request(Prompt prompt, {bool? stream}) => _request(
    prompt,
    defaultOptions.mergedWith(prompt.options),
    stream: stream,
  );

  /// The HTTP headers of [prompt]'s request: the options' `httpHeaders`,
  /// and the `anthropic-beta` of Agent Skills.
  ///
  /// Spring AI (Java): `AnthropicChatModel.createRequest` (its additional
  /// headers).
  Map<String, String> requestHeaders(Prompt prompt) =>
      anthropicHeaders(defaultOptions.mergedWith(prompt.options));

  AnthropicRequest _request(
    Prompt prompt,
    AnthropicChatOptions options, {
    bool? stream,
  }) {
    if (!_warnedSampling &&
        (options.temperature != null ||
            options.topP != null ||
            options.topK != null)) {
      _warnedSampling = true;
      _log.warning(
        'temperature, topP and topK are not sent: the Messages API version '
        '$anthropicApiVersionInUse refuses them',
      );
    }
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Anthropic model: set spring.ai.anthropic.chat.model '
        "(such as claude-sonnet-5-5) or the prompt's model option",
      );
    }
    return anthropicRequest(model, prompt.messages, options, stream: stream);
  }
}

/// The version of the Messages API the client is written for.
const anthropicApiVersionInUse = '2026-10-21';
