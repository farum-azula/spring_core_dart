import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's chat API, an HTTP service client of the group
/// `mistral-ai`: the generator writes its calls. The paths follow the base
/// URL (`https://api.mistral.ai`). The starter's `MistralAiChatModel` is
/// built on it; an application may replace it with a `@Primary` bean of
/// its own that delegates to this one (`@Qualifier('mistralAiApi')`) when
/// the API changes.
///
/// The stream is read as the text of each event: it ends with the event
/// `[DONE]`, which is no JSON, so the model reads each event's JSON itself
/// and stops at it.
///
/// Spring AI (Java): `MistralAiApi` (`chatCompletionEntity`,
/// `chatCompletionStream`).
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class MistralAiApi {
  /// `POST /v1/chat/completions`: the model's whole answer to [request],
  /// with its status and headers.
  @PostExchange('/v1/chat/completions')
  Future<ResponseEntity<MistralAiChatCompletion>> chatCompletions(
    @RequestBody() MistralAiChatRequest request,
  );

  /// `POST /v1/chat/completions` with `stream: true`: the answer as
  /// server-sent events, each a chunk's JSON and the last one `[DONE]`.
  /// Sent once: a `POST` stream never reconnects by itself.
  @PostExchange.of(
    url: '/v1/chat/completions',
    accept: [MediaType.textEventStream],
  )
  EventStream<String> streamChatCompletions(
    @RequestBody() MistralAiChatRequest request,
  );
}
