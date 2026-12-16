import 'package:spring_boot_dart/spring_boot_dart.dart';

/// What a client sends an `A2uiAgent` for one turn: the user's [text], or
/// the renderer's [messages] (an action no handler of the client handled,
/// the errors its surfaces met, a function call), with the data model of
/// the surfaces created with `sendDataModel` and the client's catalogs.
/// The request body of an application's controller, as JSON:
///
/// ```json
/// {
///   "text": "The weather in Oslo?",
///   "capabilities": {
///     "1.0": {"supportedCatalogIds": ["weather:a2ui/v1"]}
///   }
/// }
/// ```
///
/// All of it is untrusted: the agent checks each of [messages] as an A2UI
/// message, passes the model the data model of only those surfaces it
/// created with `sendDataModel`, and refuses a catalog it does not know.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class A2uiClientMessage {
  /// A turn of [text] or [messages].
  const A2uiClientMessage({
    this.text,
    this.messages = const [],
    this.dataModel,
    this.capabilities,
  });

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
  /// request to the model failed, no reply.
  failure,
}

/// One event of an `A2uiAgent`'s reply, what an application's controller
/// streams to the client as a server-sent event's JSON data:
/// `{"kind": "text", "text": "Here is the weather."}`,
/// `{"kind": "message", "message": {"version": "1.0", "createSurface": ...}}`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class A2uiAgentEvent {
  /// An event of [kind].
  const A2uiAgentEvent({required this.kind, this.text, this.message});

  /// What the event is.
  final A2uiAgentEventKind kind;

  /// The text of a [A2uiAgentEventKind.text], [A2uiAgentEventKind.sent],
  /// [A2uiAgentEventKind.error] or [A2uiAgentEventKind.failure] event.
  final String? text;

  /// The A2UI message of a [A2uiAgentEventKind.message] event.
  final Map<String, Object?>? message;
}
