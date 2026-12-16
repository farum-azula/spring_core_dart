import 'package:spring_boot_starter_ai/src/a2ui_protocol/a2ui_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The client of an A2UI agent on a server, an HTTP service of the group
/// `a2ui`: the generator writes its call. Its base URL is the group's,
/// `spring.http.serviceclient.a2ui.base-url`, the address of the server's
/// controller (`https://weather.example.org/assistant`); a turn posts the
/// [A2uiClientMessage] to `<base-url>/<conversationId>` and reads the
/// reply's events as they come. In the build and the context only with
/// `spring.ai.a2ui.remote-agent.enabled: true`.
///
/// A Flutter app's conversation talks to it:
/// `A2uiConversation.remote(client.reply, catalog)`. The group's other
/// settings (headers, timeouts, a `RestClientHttpServiceGroupConfigurer`
/// that adds the user's token) apply.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       remote-agent:
///         enabled: true
///   http:
///     serviceclient:
///       a2ui:
///         base-url: https://weather.example.org/assistant
/// ```
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.textEventStream],
)
abstract interface class A2uiAgentClient {
  /// `POST /{conversationId}`: the agent's reply to [message] in the
  /// conversation [conversationId], its events as server-sent events.
  /// Sent once: a `POST` stream never reconnects by itself.
  @PostExchange('/{conversationId}')
  EventStream<A2uiAgentEvent> reply(
    @PathVariable() String conversationId,
    @RequestBody() A2uiClientMessage message,
  );
}
