import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.a2ui.*` properties: the application's A2UI catalog, and
/// the catalogs of other parties its agent knows.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       enabled: true
///       catalog-id: weather:a2ui/v1
///       catalogs:
///         - resources:a2ui/notes_catalog.json
/// ```
@ConfigurationProperties('spring.ai.a2ui')
class A2uiProperties {
  /// Whether A2UI is in the build: its catalog, its agent and their code.
  /// A build key, read when the application is built. Off in the AI
  /// starter unless `true`; on in the Flutter AI starter unless `false`.
  bool? enabled;

  /// The id of the application's catalog, named by each surface the model
  /// writes (its `catalogId`). Default: [catalogUrl] when it is set, else
  /// `<spring.application.name>:a2ui/v1` (`app:a2ui/v1` without a name).
  String? catalogId;

  /// The URL where the application publishes its catalog's document (see
  /// `A2uiCatalogSchema.document`), for agents and renderers elsewhere;
  /// the catalog's id unless [catalogId] gives another. Nothing is fetched
  /// from it.
  String? catalogUrl;

  /// Catalog documents of other parties the agent knows beside the
  /// application's: `resources:` locations (read from the application's
  /// resources, no network) and `https://` URLs of an origin of
  /// `spring.ai.a2ui.remote-catalogs.allowed-origins`. Each is read once,
  /// when the application starts; one that cannot be read fails the
  /// start. Empty by default.
  List<String> catalogs = [];

  /// The largest message of a client of the agent: its text and the JSON
  /// of its data model and its messages, in UTF-8, together; a larger one
  /// is refused, the model not asked. 64KB by default.
  DataSize maxMessageSize = DataSize.ofKilobytes(64);

  /// How many turns of a conversation's history the agent sends the
  /// model, the last ones; a `SessionService` keeps them all, the memory
  /// the last `spring.ai.a2ui.memory.max-turns`. 10 by default.
  int maxHistoryTurns = 10;

  /// The id of the catalog: [catalogId], else [catalogUrl], else
  /// `<applicationName>:a2ui/v1` (`app:a2ui/v1` without a name).
  String catalogIdOf(String? applicationName) =>
      catalogId ?? catalogUrl ?? '${applicationName ?? 'app'}:a2ui/v1';
}

/// The `spring.ai.a2ui.media.*` properties: which URLs A2UI's media
/// components (the basic catalog's `Image`, `Video` and `AudioPlayer`)
/// may load.
///
/// A security control. A media component loads its URL as soon as it is
/// drawn, with no tap, so a model (or a prompt injected into what it
/// reads) could make the app call any server, with what the conversation
/// holds in the URL. Off by default: the media components are left out of
/// the model's prompt and refused in its replies (by the agent on a
/// server too, which sends the model the refusal to correct and never the
/// message to its client), and the renderer draws an empty placeholder
/// for any URL. An origin listed here (https only) enables them for the
/// URLs of that origin. The same origins apply to the properties a
/// catalog document marks as media (`"x-a2ui-url": "media"`: the photos
/// and files of spring_boot_starter_telegram's catalog).
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       media:
///         allowed-origins:
///           - https://covers.example.org
/// ```
@ConfigurationProperties('spring.ai.a2ui.media')
class A2uiMediaProperties {
  /// The origins (`https://host`, or `https://host:port`) whose URLs the
  /// media components load. Empty by default: no media.
  List<String> allowedOrigins = [];
}

/// The `spring.ai.a2ui.links.*` properties: which URLs the properties a
/// catalog document marks as links (`"x-a2ui-url": "link"`: the URL
/// buttons and text links of spring_boot_starter_telegram's catalog) may
/// hold.
///
/// A security control. A link the model writes is opened by whoever taps
/// it, wherever it leads, with what the conversation put in it. Off by
/// default: a marked link of any origin is refused (by the agent, which
/// sends the model the refusal to correct, and never the message to its
/// client). An origin listed here (https only) allows the links of that
/// origin.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       links:
///         allowed-origins:
///           - https://weather.example.org
/// ```
@ConfigurationProperties('spring.ai.a2ui.links')
class A2uiLinkProperties {
  /// The origins (`https://host`, or `https://host:port`) whose URLs a
  /// marked link may hold. Empty by default: no links.
  List<String> allowedOrigins = [];
}

/// The `spring.ai.a2ui.remote-catalogs.*` properties: where the catalog
/// documents of `spring.ai.a2ui.catalogs` may come from over the network.
///
/// A security control. A catalog's text goes into the model's system
/// prompt, so a catalog from a URL is untrusted input: a prompt injected
/// into it steers the model, and a large one costs tokens on every turn.
/// No origin is allowed by default; each document is read once at start,
/// at most [maxSize].
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       catalogs:
///         - https://catalogs.example.org/notes.json
///       remote-catalogs:
///         allowed-origins:
///           - https://catalogs.example.org
/// ```
@ConfigurationProperties('spring.ai.a2ui.remote-catalogs')
class A2uiRemoteCatalogProperties {
  /// The origins (`https://host`, or `https://host:port`) whose catalog
  /// documents the agent reads. Empty by default: none.
  List<String> allowedOrigins = [];

  /// The largest catalog document read from a URL; a larger one fails the
  /// start. 256KB by default.
  DataSize maxSize = DataSize.ofKilobytes(256);
}

/// The `spring.ai.a2ui.client-catalogs.*` properties: whether the agent
/// takes the catalogs a client sends inline, in its capabilities.
///
/// A security control. An inline catalog is the client's text in the
/// model's system prompt: any client could inject a prompt, or make every
/// turn cost more tokens. Off by default: a client message with an inline
/// catalog is refused. When on, each inline catalog is at most [maxSize],
/// and all of those of one message together at most [maxTotalSize].
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       client-catalogs:
///         enabled: true
///         max-size: 16KB
/// ```
@ConfigurationProperties('spring.ai.a2ui.client-catalogs')
class A2uiClientCatalogProperties {
  /// Whether the agent takes inline catalogs from its clients. `false` by
  /// default.
  bool enabled = false;

  /// The largest inline catalog, its JSON in UTF-8; a larger one is
  /// refused. 32KB by default.
  DataSize maxSize = DataSize.ofKilobytes(32);

  /// The most JSON, in UTF-8, of all the inline catalogs of one client
  /// message together, all of which go into the model's system prompt;
  /// more is refused. 64KB by default.
  DataSize maxTotalSize = DataSize.ofKilobytes(64);
}

/// The `spring.ai.a2ui.memory.*` properties: how much of the agent's
/// conversations the memory keeps when there is no `SessionService` bean
/// (with one, its store keeps them).
///
/// A memory limit: at most [maxConversations] conversations of at most
/// [maxTurns] turns each, a turn at most `spring.ai.a2ui.max-message-size`
/// and the model's reply. The conversation used longest ago goes first,
/// and then its id is refused as an unknown one; of a conversation, its
/// oldest turn goes first, and the surfaces made in it are forgotten (a
/// later update of one is reported to the model, which makes it again).
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       memory:
///         max-conversations: 10000
///         max-turns: 50
/// ```
@ConfigurationProperties('spring.ai.a2ui.memory')
class A2uiMemoryProperties {
  /// How many conversations the memory keeps, those used last. 1000 by
  /// default.
  int maxConversations = 1000;

  /// How many turns of each conversation the memory keeps, the last ones;
  /// not fewer than `spring.ai.a2ui.max-history-turns` to give the model
  /// all it may be sent. 20 by default.
  int maxTurns = 20;
}
