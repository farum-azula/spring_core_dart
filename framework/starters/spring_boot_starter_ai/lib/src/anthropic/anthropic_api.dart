import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Anthropic's Messages API, an HTTP service client of the group
/// `anthropic`: the generator writes its calls. The starter's
/// `AnthropicChatModel` is built on it; an application may replace it with
/// a `@Primary` bean of its own that delegates to this one
/// (`@Qualifier('anthropicApi')`) when the API changes.
///
/// A whole answer comes with its headers, which hold the rate limits
/// (`anthropic-ratelimit-*`).
///
/// Spring AI (Java): the Anthropic SDK's `messages()` (its
/// `withRawResponse()`).
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class AnthropicApi {
  /// `POST /v1/messages`: the model's whole answer to [request] with its
  /// headers, the options' [headers] sent.
  @PostExchange('/v1/messages')
  Future<ResponseEntity<AnthropicMessage>> messages(
    @RequestBody() AnthropicRequest request, {
    @RequestHeader() Map<String, String> headers = const {},
  });

  /// `POST /v1/messages` with `stream: true`: the answer as server-sent
  /// events, with the options' [headers]. Sent once: a `POST` stream never
  /// reconnects by itself.
  @PostExchange.of(url: '/v1/messages', accept: [MediaType.textEventStream])
  EventStream<AnthropicStreamEvent> streamMessages(
    @RequestBody() AnthropicRequest request, {
    @RequestHeader() Map<String, String> headers = const {},
  });
}
