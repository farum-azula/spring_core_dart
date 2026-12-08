import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_http_server_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_request_state.dart';

/// The `spring.ai.mcp.server.*` properties: who the server is, what it
/// offers and how it answers.
///
/// ```yaml
/// spring:
///   ai:
///     mcp:
///       server:
///         enabled: true
///         name: books
///         version: 1.0.0
///         protocol: streamable # streamable | stateless | modern
/// ```
///
/// Spring AI (Java): `McpServerProperties` and
/// `McpServerChangeNotificationProperties` (`spring.ai.mcp.server.*`;
/// without `type` (`SYNC` or `ASYNC`): every server here is one
/// asynchronous server, whose handlers may return a `Future` or not; and
/// without the `sse` protocol, deprecated since 2025-03-26). The sizes and
/// limits are checked at startup: one of 0 or less stops it.
@ConfigurationProperties('spring.ai.mcp.server')
@Validated()
class McpServerProperties {
  /// Whether the application is an MCP server. Default: `false`: a build
  /// switch, the server is no code unless it is `true` (Spring AI's
  /// starter serves as soon as it is a dependency; here one starter holds
  /// every feature).
  bool enabled = false;

  /// Whether the server answers on stdin and stdout, for a client that
  /// starts it as a process, instead of over HTTP. Default: `false`.
  bool stdio = false;

  /// The server's name. Default: `mcp-server`.
  String name = 'mcp-server';

  /// The server's version. Default: `1.0.0`.
  String version = '1.0.0';

  /// How a client should use the server. Default: none.
  String? instructions;

  /// How it answers over HTTP. Default: `streamable`.
  McpHttpProtocol protocol = McpHttpProtocol.streamable;

  /// What it offers.
  McpServerCapabilityProperties capabilities = McpServerCapabilityProperties();

  /// Whether a change of the tools is notified. Default: `true`.
  bool toolChangeNotification = true;

  /// Whether a change of the resources is notified. Default: `true`.
  bool resourceChangeNotification = true;

  /// Whether a change of the prompts is notified. Default: `true`.
  bool promptChangeNotification = true;

  /// Whether the application's `ToolCallback` and `ToolCallbackProvider`
  /// beans are the server's tools too. Default: `true`.
  bool toolCallbackConverter = true;

  /// Whether the tools of the MCP servers the application is a client of
  /// are this server's tools too (a client of this server would call the
  /// other servers through it). Default: `false`.
  bool exposeMcpClientTools = false;

  /// Whether the application's tools that require a person's confirmation
  /// (those the chat loop's policy names: `@Tool(requiresConfirmation:
  /// true)`, `spring.ai.tools.confirmation.tools`, a
  /// `ToolCallConfirmationPolicy` bean) are this server's tools too,
  /// marked destructive (`destructiveHint`) for the client to ask its
  /// user. Default: `false`: an MCP client calls a tool without the
  /// application's confirmation, so they are left out, with a warning,
  /// and a call a policy names by its arguments is refused (Spring AI
  /// offers them as any other).
  bool exposeToolsRequiringConfirmation = false;

  /// How long a request of the server to a client (sampling,
  /// elicitation, its roots, a ping) waits for the answer. Default: 20
  /// seconds.
  Duration requestTimeout = const Duration(seconds: 20);

  /// The MIME type of the result of a tool of `tool-callback-converter`,
  /// by the tool's name: an image type (`image/png`) sends the tool's text
  /// as an image's base64, any other as text. Default: none (text).
  Map<String, String> toolResponseMimeType = {};

  /// The browser origins the HTTP server takes requests from (a request
  /// with another `Origin` is refused). Default: none, so no browser
  /// page can call the server (not in Spring AI).
  List<String> allowedOrigins = [];

  /// The same as patterns, such as `http://localhost:[*]`. Default: none.
  List<String> allowedOriginPatterns = [];

  /// The most sessions at once (`streamable`); one more is refused with
  /// `503`. Default: 1000 (not in Spring AI's properties).
  @Positive()
  int maxSessions = 1000;

  /// The most sessions of one client at once (`streamable`); one more is
  /// refused with `429`. A client is its address, an IPv6 one its `/64`
  /// (the block a host gets, whose addresses it may rotate through).
  /// Behind a proxy that does not pass the client's address on, every
  /// client has the proxy's. Default: 100 (not in Spring AI).
  @Positive()
  int maxSessionsPerClient = 100;

  /// The most resources a session subscribes to (`resources/subscribe`)
  /// and a `subscriptions/listen` stream names; one more is refused with
  /// an `invalid params` error. Default: 100 (not in Spring AI).
  @Positive()
  int maxResourceSubscriptions = 100;

  /// How long an unused session lives (`streamable`). Default: 30
  /// minutes (not in Spring AI's properties).
  Duration sessionIdleTimeout = const Duration(minutes: 30);

  /// The largest body the HTTP server reads, in bytes, whatever its
  /// protocol; a larger one is refused with `413`. Default: 16 MB (not in
  /// Spring AI).
  @Positive()
  int maxRequestSize = 16 * 1024 * 1024;
}

/// The `spring.ai.mcp.server.annotation-scanner.*` properties.
///
/// Spring AI (Java): `McpServerAnnotationScannerProperties`.
@ConfigurationProperties('spring.ai.mcp.server.annotation-scanner')
class McpServerAnnotationScannerProperties {
  /// Whether the `@McpTool`, `@McpResource`, `@McpPrompt` and
  /// `@McpComplete` methods of the beans are the server's features.
  /// Default: `true`.
  bool enabled = true;
}

/// The `spring.ai.mcp.server.capabilities.*` properties.
///
/// Spring AI (Java): `McpServerProperties.Capabilities`.
class McpServerCapabilityProperties {
  /// Whether the server offers tools. Default: `true`.
  bool tool = true;

  /// Whether the server offers resources. Default: `true`.
  bool resource = true;

  /// Whether the server offers prompts. Default: `true`.
  bool prompt = true;

  /// Whether the server completes arguments. Default: `true`.
  bool completion = true;

  /// Whether a client may subscribe to a resource's changes
  /// (`resources/subscribe`, a resource named by `subscriptions/listen`),
  /// whatever the protocol. Default: `false` (not in Spring AI).
  bool resourceSubscribe = false;
}

/// The `spring.ai.mcp.server.streamable-http.*` properties (the
/// `streamable` and `stateless` protocols).
///
/// Spring AI (Java): `McpServerStreamableHttpProperties`.
@ConfigurationProperties('spring.ai.mcp.server.streamable-http')
@Validated()
class McpServerStreamableHttpProperties {
  /// The path. Default: `/mcp`.
  String mcpEndpoint = '/mcp';

  /// How often an open stream gets a comment (0: never). Default: none.
  Duration? keepAliveInterval;

  /// Whether a client may not end its session with `DELETE`. Default:
  /// `false`.
  bool disallowDelete = false;

  /// The most `GET` streams (the server's own messages) a session has
  /// open at once; one more is refused with `409`. Default: 2, one and
  /// the one that replaces it (not in Spring AI).
  @Positive()
  int maxStreamsPerSession = 2;
}

/// The `spring.ai.mcp.server.modern.*` properties (the `modern`
/// protocol, the 2026-07-28 revision).
///
/// Spring AI (Java): `McpServerModernProperties`.
@ConfigurationProperties('spring.ai.mcp.server.modern')
@Validated()
class McpServerModernProperties {
  /// The path. Default: `/mcp`.
  String mcpEndpoint = '/mcp';

  /// The revisions answered. Default: `2026-07-28`.
  List<String> supportedVersions = ['2026-07-28'];

  /// How long a client may keep `server/discover`'s answer. Default: 0
  /// (not at all).
  Duration discoverTtl = Duration.zero;

  /// Who may keep `server/discover`'s answer: `private` (the client that
  /// asked) or `public`. Default: `private`.
  McpCacheScope discoverCacheScope = McpCacheScope.private;

  /// How long a client may keep a list (`tools/list`, `prompts/list`,
  /// `resources/list`, `resources/templates/list`). Default: 0 (not at
  /// all). A read is kept as its resource says (`@McpResource(ttlMs:)`).
  Duration listTtl = Duration.zero;

  /// Who may keep a list: `private` (the client that asked) or `public`.
  /// Default: `private`.
  McpCacheScope listCacheScope = McpCacheScope.private;

  /// The most entries of a list page. Default: none, every entry on one
  /// page.
  @Positive()
  int? pageSize;

  /// Whether `subscriptions/listen` is served (the list changes and the
  /// resource updates). Default: `true`.
  bool subscriptions = true;

  /// The most `subscriptions/listen` streams of one client open at once;
  /// one more is refused with `429`. A client is its address, an IPv6 one
  /// its `/64`. Default: 16 (not in Spring AI).
  @Positive()
  int maxListenStreamsPerClient = 16;

  /// The most `subscriptions/listen` streams of all clients open at once;
  /// one more is refused with `503`. Default: 1000 (not in Spring AI).
  @Positive()
  int maxListenStreams = 1000;

  /// How often an open stream gets a comment (0: never). Default: 30
  /// seconds.
  Duration? keepAliveInterval = const Duration(seconds: 30);

  /// The secret that seals the `requestState` of an input-required
  /// result (HMAC-SHA-256), at least 32 bytes in UTF-8, or the startup
  /// stops. Set the same one on every instance behind a load balancer.
  /// Default: none, a random key of each process, shared by its isolates
  /// (`server.isolates.count`); a retry that reaches another instance, or
  /// the same one after a restart, is refused. An
  /// `McpRequestStateCodec` bean replaces the codec of these properties.
  String? requestStateSecret;

  /// How long a sealed `requestState` is valid. Default: 10 minutes, as
  /// the MCP Java SDK's.
  Duration requestStateTtl = McpHmacRequestStateCodec.defaultTtl;
}
