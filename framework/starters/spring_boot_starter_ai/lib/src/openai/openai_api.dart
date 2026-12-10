import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's Chat Completions and Responses APIs (and every compatible
/// server's), an HTTP service client of the group `openai`: the generator
/// writes its calls. The paths follow the base URL, which holds the
/// version (`https://api.openai.com/v1`, `https://api.groq.com/openai/v1`).
/// The starter's `OpenAiChatModel` and `OpenAiResponsesChatModel` are
/// built on it; an application may replace it with a `@Primary` bean of
/// its own that delegates to this one (`@Qualifier('openAiApi')`) when the
/// API changes.
///
/// The streams are read as the text of each event: Chat Completions ends
/// with the event `[DONE]`, which is no JSON, so the models read each
/// event's JSON themselves and stop at it. A whole answer of Chat
/// Completions comes with its headers, which hold the rate limits
/// (`x-ratelimit-*`).
///
/// Spring AI (Java): the OpenAI SDK's `chat().completions()` (its
/// `withRawResponse()`) and `responses()`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OpenAiApi {
  /// `POST /chat/completions`: the model's whole answer to [request] with
  /// its headers, the options' [headers] sent.
  @PostExchange('/chat/completions')
  Future<ResponseEntity<OpenAiChatCompletion>> chatCompletions(
    @RequestBody() OpenAiChatRequest request, {
    @RequestHeader() Map<String, String> headers = const {},
  });

  /// `POST /chat/completions` with `stream: true`: the answer as
  /// server-sent events, each a chunk's JSON and the last one `[DONE]`,
  /// the options' [headers] sent. Sent once: a `POST` stream never
  /// reconnects by itself.
  @PostExchange.of(
    url: '/chat/completions',
    accept: [MediaType.textEventStream],
  )
  EventStream<String> streamChatCompletions(
    @RequestBody() OpenAiChatRequest request, {
    @RequestHeader() Map<String, String> headers = const {},
  });

  /// `POST /responses`: the model's whole answer to [request] with its
  /// status and headers, the options' [headers] sent.
  @PostExchange('/responses')
  Future<ResponseEntity<OpenAiResponse>> responses(
    @RequestBody() OpenAiResponsesRequest request, {
    @RequestHeader() Map<String, String> headers = const {},
  });

  /// `POST /responses` with `stream: true`: the answer as server-sent
  /// events, each an event's JSON. Sent once, as above.
  @PostExchange.of(url: '/responses', accept: [MediaType.textEventStream])
  EventStream<String> streamResponses(
    @RequestBody() OpenAiResponsesRequest request, {
    @RequestHeader() Map<String, String> headers = const {},
  });
}
