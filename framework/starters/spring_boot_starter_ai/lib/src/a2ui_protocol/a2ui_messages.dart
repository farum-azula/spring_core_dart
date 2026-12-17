import 'package:spring_boot_dart/spring_boot_dart.dart';

/// What a client sends an `A2uiAgent` for one turn: the user's [text], or
/// the renderer's [messages] (an action no handler of the client handled,
/// the errors its surfaces met, a function call), with the data model of
/// the surfaces created with `sendDataModel` and the client's catalogs,
/// in the conversation [conversationId] the agent issued (none for a new
/// one). The request body of an application's controller, as JSON:
///
/// ```json
/// {
///   "conversationId": "3f2a9c0e5b7d41f8a6c2e9b0d4f71a38",
///   "text": "The weather in Oslo?",
///   "capabilities": {
///     "1.0": {"supportedCatalogIds": ["weather:a2ui/v1"]}
///   }
/// }
/// ```
///
/// All of it is untrusted: the agent continues only a conversation it
/// issued, of the same owner; checks each of [messages] as an A2UI
/// message; passes the model the data model of only those surfaces it
/// created with `sendDataModel`; and refuses a catalog it does not know.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class A2uiClientMessage {
  /// A turn of [text] or [messages].
  const A2uiClientMessage({
    this.conversationId,
    this.text,
    this.messages = const [],
    this.dataModel,
    this.capabilities,
  });

  /// The id of the conversation, as the agent issued it in the
  /// [A2uiAgentEventKind.conversation] event of its first reply; `null`
  /// to start a new conversation.
  final String? conversationId;

  /// The user's text; `null` for a turn of [messages].
  final String? text;

  /// The renderer's messages to the agent, each a JSON object of A2UI v1.0
  /// (`{"version": "1.0", "action": {...}}`); empty for a turn of [text].
  final List<Map<String, Object?>> messages;

  /// The renderer's data model of its surfaces created with
  /// `sendDataModel` (`MessageProcessor.getRendererDataModel()`:
  /// `{"version": "1.0", "surfaces": {"<surfaceId>": {...}}}`), or `null`.
  final Map<String, Object?>? dataModel;

  /// The renderer's capabilities (`A2uiRendererCapabilities.toJson()`):
  /// the ids of the catalogs it draws, and its inline catalogs. `null`
  /// for a renderer of every catalog of the agent.
  final Map<String, Object?>? capabilities;
}

/// The kinds of an [A2uiAgentEvent].
enum A2uiAgentEventKind {
  /// The id of a new conversation ([A2uiAgentEvent.conversationId]), the
  /// first event of its first reply: the client sends it back as
  /// [A2uiClientMessage.conversationId] with each later turn.
  conversation,

  /// The model's text, as it streams.
  text,

  /// An A2UI message for the client's renderer (`createSurface`,
  /// `updateComponents`, `updateDataModel`, `deleteSurface`, a function
  /// call), checked against the catalog.
  message,

  /// A turn the agent sent the model on its own: the errors its reply met
  /// (`error VALIDATION_FAILED`). A diagnostic.
  sent,

  /// An error the model's reply met, `<code> on "<surfaceId>": <message>`,
  /// sent back to the model to correct. A diagnostic.
  error,

  /// A failure of the turn, for the user: a client message refused, the
  /// request to the model failed, no reply. A failure of the server (a
  /// store, the model) has a fixed text and an `errorId`.
  failure,
}

/// One event of an `A2uiAgent`'s reply, what an application's controller
/// streams to the client as a server-sent event's JSON data:
/// `{"kind": "conversation", "conversationId": "3f2a..."}`,
/// `{"kind": "text", "text": "Here is the weather."}`,
/// `{"kind": "message", "message": {"version": "1.0", "createSurface": ...}}`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class A2uiAgentEvent {
  /// An event of [kind].
  const A2uiAgentEvent({
    required this.kind,
    this.text,
    this.message,
    this.conversationId,
    this.errorId,
  });

  /// What the event is.
  final A2uiAgentEventKind kind;

  /// The text of a [A2uiAgentEventKind.text], [A2uiAgentEventKind.sent],
  /// [A2uiAgentEventKind.error] or [A2uiAgentEventKind.failure] event.
  final String? text;

  /// The A2UI message of a [A2uiAgentEventKind.message] event.
  final Map<String, Object?>? message;

  /// The id of the conversation of a [A2uiAgentEventKind.conversation]
  /// event.
  final String? conversationId;

  /// The id under which the server logged the error of a
  /// [A2uiAgentEventKind.failure] event that a store or the model caused;
  /// the event's text is fixed, and says nothing of the error.
  final String? errorId;
}
