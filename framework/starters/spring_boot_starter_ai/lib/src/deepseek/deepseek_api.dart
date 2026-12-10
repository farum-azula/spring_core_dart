import 'package:spring_boot_starter_ai/src/deepseek/deepseek_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// DeepSeek's chat API, an HTTP service client of the group `deepseek`:
/// the generator writes its calls. The paths follow the base URL
/// (`https://api.deepseek.com`); a chat prefix completion (DeepSeek's
/// beta) goes to `/beta/chat/completions`. The starter's client sends them
/// to `spring.ai.deepseek.chat.completions-path` and `beta-prefix-path`
/// instead when those are set otherwise. The answers are in OpenAI's
/// format, read as OpenAI's. The starter's `DeepSeekChatModel` is built
/// on it; an application may replace it with a `@Primary` bean of its own
/// that delegates to this one (`@Qualifier('deepSeekApi')`) when the API
/// changes.
///
/// The streams are read as the text of each event: they end with the
/// event `[DONE]`, which is no JSON, so the model reads each event's JSON
/// itself and stops at it.
///
/// Spring AI (Java): `DeepSeekApi`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class DeepSeekApi {
  /// `POST /chat/completions`: the model's whole answer to [request],
  /// with its status and headers.
  @PostExchange('/chat/completions')
  Future<ResponseEntity<OpenAiChatCompletion>> chatCompletions(
    @RequestBody() DeepSeekChatRequest request,
  );

  /// `POST /chat/completions` with `stream: true`: the answer as
  /// server-sent events, each a chunk's JSON and the last one `[DONE]`.
  /// Sent once: a `POST` stream never reconnects by itself.
  @PostExchange.of(
    url: '/chat/completions',
    accept: [MediaType.textEventStream],
  )
  EventStream<String> streamChatCompletions(
    @RequestBody() DeepSeekChatRequest request,
  );

  /// `POST /beta/chat/completions`: the whole answer to [request], whose
  /// last message is the start of it (chat prefix completion), with its
  /// status and headers.
  @PostExchange('/beta/chat/completions')
  Future<ResponseEntity<OpenAiChatCompletion>> prefixCompletions(
    @RequestBody() DeepSeekChatRequest request,
  );

  /// `POST /beta/chat/completions` with `stream: true`: the prefix
  /// completion as server-sent events, as above.
  @PostExchange.of(
    url: '/beta/chat/completions',
    accept: [MediaType.textEventStream],
  )
  EventStream<String> streamPrefixCompletions(
    @RequestBody() DeepSeekChatRequest request,
  );
}
