import 'package:a2ui_core/a2ui_core.dart' show AgentToRendererMessage;
import 'package:spring_boot_starter_ai/a2ui.dart' show A2uiCatalogSchema;
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    show ModelCapabilities;

/// How a model the app itself asks writes its surfaces: what it is told of
/// the catalog and of the notation, and how its reply is read back.
///
/// An `A2uiConversation` with a `ChatClient` of its own takes the catalog's
/// (`A2uiCatalog.replyFormat`), or the one of its `format`. With the
/// starter it is a bean, `a2uiReplyFormat`, on A2UI's agent package
/// (`A2uiAgentReplyFormat`); an `A2uiReplyFormat` bean of the application
/// replaces it.
///
/// A notation of your own is an `InferenceFormatFactory` of `a2ui_agent`, as
/// A2UI's two are, given to that class:
/// `A2uiAgentReplyFormat(MyFormatFactory())`. This interface is implemented
/// only to do without A2UI's agent package: its session then also keeps the
/// surfaces' state and checks each reply against the catalog.
///
/// A catalog built in code is given its format:
///
/// ```dart
/// import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
/// import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
/// import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
///
/// A2uiCatalog weatherCatalog(
///   List<A2uiComponent<Object>> components,
///   ObjectMapper mapper,
/// ) => A2uiCatalog(
///   components,
///   mapper,
///   basicWidgets: const A2uiMaterialWidgets(),
///   replyFormat: const A2uiAgentReplyFormat(),
/// );
/// ```
///
/// A conversation with an agent on a server (`A2uiConversation.remote`)
/// needs none: the agent reads the model's replies.
///
/// An interface, its implementation in a library apart: A2UI's agent
/// package brings a parser (`antlr4`) that keeps a package whose main
/// library imports it from being listed for WebAssembly on pub.dev.
abstract interface class A2uiReplyFormat {
  /// The format in a new conversation about [catalog], with a model of
  /// [capabilities] (`null` when they are not known), told of the
  /// [components] named only (every one when `null`).
  A2uiReplySession open(
    A2uiCatalogSchema catalog, {
    ModelCapabilities? capabilities,
    Set<String>? components,
  });
}

/// An [A2uiReplyFormat] in one conversation: what its model is told, and
/// the surfaces its replies have made so far, which each reply is checked
/// against.
abstract interface class A2uiReplySession {
  /// What the model is told of the catalog and of the notation, which
  /// follows the conversation's instructions in the system text.
  String get prompt;

  /// A reader of the model's next reply. Only one reads at a time.
  A2uiReplyReader read();

  /// The blocks of the whole [reply] that can be read, each as its
  /// messages, neither checked nor applied to the surfaces: what a reply
  /// that sends a surface again is searched for.
  List<List<AgentToRendererMessage>> blocksOf(String reply);

  /// Applies [messages] to the session's surfaces, all of them or, when
  /// the surfaces refuse one, none: it throws what refused it.
  void apply(List<AgentToRendererMessage> messages);

  /// Lets the session's surfaces go, with the conversation.
  void dispose();
}

/// Reads one reply of a model as it streams. What it returns has been
/// applied to its session's surfaces.
///
/// It never throws: a block that cannot be read or is refused is an
/// [A2uiReplyError], and once the reader could not go on, there is nothing
/// more from it.
abstract interface class A2uiReplyReader {
  /// Reads the next [chunk] of the reply: the parts it completed.
  List<A2uiReplyPart> add(String chunk);

  /// Ends the reply: the parts held back until it was whole.
  List<A2uiReplyPart> close();
}

/// A part of a model's reply, as an [A2uiReplyReader] reads it.
sealed class A2uiReplyPart {
  const A2uiReplyPart();
}

/// Text for the user.
final class A2uiReplyText extends A2uiReplyPart {
  /// The part of [text].
  const A2uiReplyText(this.text);

  /// The text, a piece of the reply's.
  final String text;
}

/// Messages for the renderer.
final class A2uiReplyMessages extends A2uiReplyPart {
  /// The part of [messages].
  const A2uiReplyMessages(this.messages);

  /// The messages, in the order the model wrote them.
  final List<AgentToRendererMessage> messages;
}

/// A block that could not be read, or that the surfaces refused.
final class A2uiReplyError extends A2uiReplyPart {
  /// The part of [error], met on the surface [surfaceId].
  const A2uiReplyError(this.error, {this.surfaceId = ''});

  /// What was wrong, an `A2uiError` where A2UI found it.
  final Object error;

  /// The id of the surface the block is of; empty when it is not known.
  final String surfaceId;
}
