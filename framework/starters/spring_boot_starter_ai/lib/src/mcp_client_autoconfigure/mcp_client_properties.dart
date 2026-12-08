import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';

/// The `spring.ai.mcp.client.*` properties: who the client is and how it
/// talks to the servers of `streamable-http.connections` and
/// `stdio.connections`.
///
/// ```yaml
/// spring:
///   ai:
///     mcp:
///       client:
///         enabled: true
///         streamable-http:
///           connections:
///             books:
///               url: http://localhost:8080
///             catalog:
///               url: https://catalog.example
///               protocol: modern
///         stdio:
///           connections:
///             files:
///               command: npx
///               args: [-y, '@modelcontextprotocol/server-filesystem', /tmp]
/// ```
///
/// On Windows `npx` is a `.cmd` script a process cannot be started from:
/// `command: cmd.exe` with
/// `args: [/c, npx, -y, '@modelcontextprotocol/server-filesystem', /tmp]`.
///
/// Spring AI (Java): `McpClientCommonProperties` (without `type`
/// (`SYNC` or `ASYNC`): every client here is one asynchronous client, and
/// without the `sse` connections of the transport deprecated since
/// 2025-03-26). `max-message-size` is checked at startup: 0 or less stops
/// it.
@ConfigurationProperties('spring.ai.mcp.client')
@Validated()
class McpClientProperties {
  /// Whether the application is an MCP client. Default: `false`: a build
  /// switch, the client is no code unless it is `true` (Spring AI's
  /// starter connects as soon as it is a dependency).
  bool enabled = false;

  /// The client's name. Default: `spring-ai-mcp-client`. A connection of
  /// a revision before 2026-07-28 sends `<name> - <connection>`, titled
  /// with the connection's name; one of 2026-07-28 sends [name].
  String name = 'spring-ai-mcp-client';

  /// The client's version. Default: `1.0.0`.
  String version = '1.0.0';

  /// Whether the connections of the revisions before 2026-07-28 are
  /// initialized at startup (one of 2026-07-28 has no handshake: it
  /// contacts its server on its first request). Default: `true`.
  bool initialized = true;

  /// How long a request may wait for its answer. Default: 20 seconds. A
  /// tool call (`tools/call`) is one request, and the server's progress
  /// notifications do not extend it: raise it for tools that take
  /// longer. A request that runs out fails naming the server and the
  /// method, and its answer is no longer read.
  Duration requestTimeout = const Duration(seconds: 20);

  /// The largest message read from a server, in bytes: a line of a stdio
  /// server (a longer one is skipped, with a warning), a body or one
  /// event of an HTTP server (a larger one fails its request). Default:
  /// 16777216 (16 MB; not in Spring AI, whose clients read a message of
  /// any size). A body the client does not read (a notification's, the
  /// end of a session's) is read up to it too.
  @Positive()
  int maxMessageSize = 16777216;

  /// Whether a client that offers roots tells its server when they
  /// change (`notifications/roots/list_changed`), its roots capability
  /// saying `listChanged`. Default: `true` (bound but not read in Spring
  /// AI 2.1).
  bool rootChangeNotification = true;

  /// The servers' tools as tools of the chat models.
  McpToolCallbackProperties toolcallback = McpToolCallbackProperties();
}

/// The `spring.ai.mcp.client.annotation-scanner.*` properties.
///
/// Spring AI (Java): `McpClientAnnotationScannerProperties`.
@ConfigurationProperties('spring.ai.mcp.client.annotation-scanner')
class McpClientAnnotationScannerProperties {
  /// Whether the `@McpSampling`, `@McpElicitation`, `@McpLogging`,
  /// `@McpProgress` and list-changed methods of the beans are the
  /// clients' handlers. Default: `true`.
  bool enabled = true;
}

/// The `spring.ai.mcp.client.toolcallback.*` properties.
///
/// Spring AI (Java): `McpClientCommonProperties.Toolcallback`.
class McpToolCallbackProperties {
  /// Whether the `mcpToolCallbacks` provider is made. Default: `true`.
  bool enabled = true;
}

/// The `spring.ai.mcp.client.streamable-http.*` properties: the servers
/// reached over HTTP, by connection name.
///
/// Spring AI (Java): `McpStreamableHttpClientProperties`.
@ConfigurationProperties('spring.ai.mcp.client.streamable-http')
class McpStreamableHttpClientProperties {
  /// The connections by name.
  Map<String, McpStreamableHttpConnection> connections = {};
}

/// An HTTP connection: the server's [url] and [endpoint], the revision it
/// speaks, how many clients serve a 2026-07-28 connection and whether its
/// own notifications are listened to.
///
/// ```yaml
/// spring.ai.mcp.client.streamable-http.connections:
///   weather:
///     url: http://localhost:8080
///     protocol: modern
///     client-scope: shared   # per-request (the default), shared, custom
/// ```
///
/// Spring AI (Java): `McpStreamableHttpClientProperties.ConnectionParameters`.
class McpStreamableHttpConnection {
  /// The server, such as `http://localhost:8080`; a connection without
  /// one stops the startup.
  String? url;

  /// The path of its endpoint. Default: `/mcp`.
  String endpoint = '/mcp';

  /// `legacy` (up to 2025-11-25) or `modern` (2026-07-28). Default:
  /// `legacy`.
  McpClientProtocol protocol = McpClientProtocol.legacy;

  /// How many clients serve a `modern` connection: `per-request` (a new
  /// one each time its tools are resolved, once per `ChatClient` request:
  /// the client customizers run for each, and a `private` tool listing is
  /// never kept), `shared` (one for every request, made at startup, which
  /// keeps the listing as long as the server allows; for a server called
  /// under one identity) or `custom` (the application's
  /// `McpModernClientScope` bean picks the client of each request; the
  /// startup fails without one). A `legacy` connection has one client,
  /// whatever it says. Default: `per-request`.
  McpClientScope clientScope = McpClientScope.perRequest;

  /// Whether the server's own notifications (its tools changed) are
  /// listened to: a `subscriptions/listen` stream (2026-07-28), or the
  /// session's `GET` stream (not in Spring AI, which opens no stream for
  /// a legacy connection). Default: `false`.
  bool listen = false;

  /// The endpoint's URL.
  Uri get uri {
    final base = url;
    if (base == null || base.isEmpty) {
      throw StateError('An MCP connection needs a url');
    }
    final trimmed = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    return Uri.parse('$trimmed${endpoint.startsWith('/') ? '' : '/'}$endpoint');
  }
}

/// The `spring.ai.mcp.client.stdio.*` properties: the servers started as
/// processes, by connection name.
///
/// Spring AI (Java): `McpStdioClientProperties`.
@ConfigurationProperties('spring.ai.mcp.client.stdio')
class McpStdioClientProperties {
  /// The connections by name; a connection named as a server of
  /// [serversConfiguration] replaces that server.
  Map<String, McpStdioConnection> connections = {};

  /// Where a JSON file of servers is, in Claude Desktop's format
  /// (`{"mcpServers": {"notes": {"command": "npx", "args": ["-y",
  /// "notes-mcp-server"], "env": {"NOTES_DIR": "/srv/notes"}}}}`; the
  /// servers are those of its first key, whatever its name), such as
  /// `file:mcp-servers.json` or `resources:mcp-servers.json`: each server
  /// a connection. It is read at startup, so it is a file or an embedded
  /// resource (`resources:`); another location stops the startup.
  /// Default: none.
  String? serversConfiguration;

  /// Whether a server process gets the whole environment of the
  /// application. Default: `false`: it gets only `HOME`, `LOGNAME`,
  /// `PATH`, `SHELL`, `TERM`, `TMPDIR` and `USER` (on Windows `APPDATA`,
  /// `COMSPEC`, `HOMEDRIVE`, `HOMEPATH`, `LOCALAPPDATA`, `PATH`,
  /// `PATHEXT`, `PROCESSOR_ARCHITECTURE`, `PROGRAMFILES`, `SYSTEMDRIVE`,
  /// `SYSTEMROOT`, `TEMP`, `USERNAME`, `USERPROFILE`) and its connection's
  /// `env`, as with the MCP SDKs for TypeScript and Python; what a server
  /// needs beyond them (`DISPLAY`, `WAYLAND_DISPLAY`, a proxy's
  /// `HTTPS_PROXY`, the certificates of `NODE_EXTRA_CA_CERTS` or
  /// `SSL_CERT_FILE`) goes in its `env`. Spring AI's server processes get
  /// all of it, the application's API keys and other secrets included.
  bool inheritEnvironment = false;
}

/// A process connection: the server's [command], [args] and [env]. On
/// Windows a script such as `npx` runs through the shell: `command:
/// cmd.exe`, `args: [/c, npx, -y, notes-mcp-server]`.
///
/// Spring AI (Java): `McpStdioClientProperties.Parameters`.
class McpStdioConnection {
  /// The server's executable; a connection without one stops the
  /// startup with a [StateError] that names its `command` key.
  String? command;

  /// Its arguments.
  List<String> args = [];

  /// Its environment variables, over the few it inherits from the
  /// application (see `spring.ai.mcp.client.stdio.inherit-environment`):
  /// the display of a server that opens windows (`DISPLAY`,
  /// `WAYLAND_DISPLAY`), a proxy (`HTTPS_PROXY`, `HTTP_PROXY`,
  /// `NO_PROXY`), the certificates of a company's TLS inspection
  /// (`NODE_EXTRA_CA_CERTS`, `SSL_CERT_FILE`, `REQUESTS_CA_BUNDLE`).
  Map<String, String> env = {};
}

/// The `spring.ai.mcp.client.modern.*` properties: those of the
/// connections of the 2026-07-28 revision (`protocol: modern`), and the
/// cool-down of every server.
///
/// Spring AI (Java): `McpClientModernProperties`.
@ConfigurationProperties('spring.ai.mcp.client.modern')
class McpClientModernProperties {
  /// How long a whole tool call may take. Default: none, each request
  /// bound by `spring.ai.mcp.client.request-timeout` only.
  Duration? callTimeout;

  /// How long a server that did not answer is left before its tools are
  /// listed again: a 2026-07-28 connection's, and one of an earlier
  /// revision too. Default: 30 seconds.
  Duration unreachableCoolDown = const Duration(seconds: 30);
}
