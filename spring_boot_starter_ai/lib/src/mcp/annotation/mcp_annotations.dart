import 'package:spring_boot_dart/spring_boot_dart.dart'
    show BeanMethodAnnotation;
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';

/// Makes a bean's method a tool of the application's MCP server: its
/// parameters are the tool's arguments (their JSON schema written from
/// their types, nullability, defaults, `@McpToolParam` descriptions and
/// validation constraints), its result the call's content.
///
/// A parameter of type [McpRequestContext] gets the request (progress, log
/// messages, the client), one of type [McpMeta] its `_meta`, one marked
/// `@McpProgressToken()` its progress token. The method may return a
/// `Future`. Its result: an [McpCallToolResult] (or another
/// [McpCallToolOutcome]) as it is, a `String` as text, `null` (or `void`)
/// as the text `Done`, anything else as its JSON (and as
/// `structuredContent` with [generateOutputSchema]). An argument the model
/// left out that the method requires is the error `-32602`
/// (`Missing argument: <name>`).
///
/// ```dart
/// class Book {
///   Book(this.isbn, this.title);
///   final String isbn;
///   final String title;
/// }
///
/// @Service()
/// class BookTools {
///   final _books = {'9780141439518': Book('9780141439518', 'Emma')};
///
///   @McpTool(description: 'Find a book by its ISBN')
///   Book? findBook(
///     @McpToolParam(description: 'ISBN-10 or ISBN-13') String isbn,
///   ) => _books[isbn];
/// }
/// ```
///
/// Spring AI (Java): `@McpTool`.
@BeanMethodAnnotation()
class McpTool {
  /// The tool; [name] defaults to the method's.
  const McpTool({
    this.name,
    this.title,
    this.description = '',
    this.annotations,
    this.generateOutputSchema = false,
    this.icons = const [],
    this.meta,
    this.requiredCapabilities = const [],
  });

  /// The tool's name, or `null` for the method's.
  final String? name;

  /// The name for people, or `null`.
  final String? title;

  /// What it does, for the model; empty for the method's name.
  final String description;

  /// Hints about what it does, or `null` for the protocol's defaults (not
  /// read-only, destructive, not idempotent, open world).
  final McpToolAnnotations? annotations;

  /// Whether the result's JSON schema is listed and its JSON sent as
  /// `structuredContent`.
  final bool generateOutputSchema;

  /// Its icons.
  final List<McpIcon> icons;

  /// The `_meta` of its definition, or `null` for none.
  ///
  /// Spring AI (Java): `metaProvider` (a class whose `getMeta()` gives
  /// it; a constant map here).
  final Map<String, Object?>? meta;

  /// The client capabilities it cannot work without: a 2026-07-28 request
  /// whose client declares not all of them is answered with the error
  /// `-32021` (Missing required client capability) before the method
  /// runs. The revisions before 2026-07-28 do not check it (their
  /// `McpRequestContext` refuses a request to a client that lacks the
  /// capability).
  final List<McpClientCapability> requiredCapabilities;
}

/// Describes a parameter of an `@McpTool` method.
///
/// Spring AI (Java): `@McpToolParam`.
class McpToolParam {
  /// The parameter's [description]; [required] unless it is nullable or
  /// has a default.
  const McpToolParam({
    this.description = '',
    this.required = true,
    this.header = false,
  });

  /// What it is, for the model.
  final String description;

  /// Whether the model must give it.
  final bool required;

  /// Whether a Streamable HTTP client also sends it as the
  /// `Mcp-Param-<name>` header (2026-07-28): its schema says
  /// `"x-mcp-header": "<name>"`, and the `modern` HTTP transport refuses a
  /// call that gives the argument without the header, or a header that
  /// is not the argument, with `-32020` (HTTP 400). Only a parameter whose
  /// schema is a string, an integer or a boolean can be a header; another
  /// fails the startup.
  final bool header;
}

/// Makes a bean's method a resource of the application's MCP server, or,
/// when [uri] has `{variables}`, a resource template whose variables are
/// the method's parameters of their names.
///
/// The method's result: an [McpReadResourceResult] (or another
/// [McpReadResourceOutcome]) as it is, one [McpResourceContents] as the
/// only contents, a `String` as the text of [uri] in [mimeType], bytes
/// (`List<int>`) as its blob, anything else as its JSON
/// (`application/json`). A template variable for a parameter that is not
/// a `String` is read as JSON (`42`, `true`), else as text.
///
/// ```dart
/// @Service()
/// class BookResources {
///   final _summaries = {'9780141439518': 'A young woman plays matchmaker.'};
///
///   @McpResource(uri: 'books://{isbn}', description: 'A book by its ISBN')
///   String book(String isbn) => _summaries[isbn] ?? 'No such book: $isbn';
/// }
/// ```
///
/// Spring AI (Java): `@McpResource`.
@BeanMethodAnnotation()
class McpResource {
  /// The resource at [uri]; [name] defaults to the method's.
  const McpResource({
    required this.uri,
    this.name,
    this.title,
    this.description,
    this.mimeType = 'text/plain',
    this.size,
    this.icons = const [],
    this.annotations,
    this.meta,
    this.ttlMs = 0,
    this.cacheScope = McpCacheScope.private,
    this.requiredCapabilities = const [],
  });

  /// Where it is, or the template of where they are (`books://{isbn}`).
  final String uri;

  /// The programmatic name, or `null` for the method's.
  final String? name;

  /// The name for people, or `null`.
  final String? title;

  /// What it is, or `null`.
  final String? description;

  /// Its type.
  final String mimeType;

  /// Its size in bytes, or `null`.
  final int? size;

  /// Its icons.
  final List<McpIcon> icons;

  /// Who it is for, how much it matters and when it changed, or `null`.
  final McpAnnotations? annotations;

  /// The `_meta` of its definition, or `null` for none.
  ///
  /// Spring AI (Java): `metaProvider` (a constant map here).
  final Map<String, Object?>? meta;

  /// How long, in milliseconds, a client may keep what a read gave: the
  /// `ttlMs` of a 2026-07-28 `resources/read` result (0, the default: not
  /// at all). A method that returns an `McpReadResourceResult` with its
  /// own hints in `_meta` keeps them. The revisions before 2026-07-28
  /// have no cache hints.
  final int ttlMs;

  /// Who may keep it ([McpCacheScope.private], the default: the client
  /// that read it), with [ttlMs].
  final McpCacheScope cacheScope;

  /// The client capabilities it cannot work without (2026-07-28), as
  /// [McpTool.requiredCapabilities].
  final List<McpClientCapability> requiredCapabilities;
}

/// Makes a bean's method a prompt of the application's MCP server: its
/// `String` parameters are the prompt's arguments (described by
/// [McpArg]; an argument without one is optional).
///
/// The method's result: an [McpGetPromptResult] (or another
/// [McpGetPromptOutcome]) as it is, a list of [McpPromptMessage]s (or one)
/// as its messages, anything else (a `String`) as the text of one user's
/// message.
///
/// ```dart
/// @Service()
/// class BookPrompts {
///   @McpPrompt(description: 'Summarize a book for a reader')
///   String summarize(@McpArg(required: true) String isbn) =>
///       'Summarize the book $isbn in three sentences.';
/// }
/// ```
///
/// Spring AI (Java): `@McpPrompt`.
@BeanMethodAnnotation()
class McpPrompt {
  /// The prompt; [name] defaults to the method's.
  const McpPrompt({
    this.name,
    this.title,
    this.description,
    this.icons = const [],
    this.meta,
    this.requiredCapabilities = const [],
  });

  /// The programmatic name, or `null` for the method's.
  final String? name;

  /// The name for people, or `null`.
  final String? title;

  /// What it is for, or `null`.
  final String? description;

  /// Its icons.
  final List<McpIcon> icons;

  /// The `_meta` of its definition, or `null` for none.
  ///
  /// Spring AI (Java): `metaProvider` (a constant map here).
  final Map<String, Object?>? meta;

  /// The client capabilities it cannot work without (2026-07-28), as
  /// [McpTool.requiredCapabilities].
  final List<McpClientCapability> requiredCapabilities;
}

/// Describes an argument of an `@McpPrompt` method.
///
/// Spring AI (Java): `@McpArg`.
class McpArg {
  /// The argument; [name] defaults to the parameter's.
  const McpArg({
    this.name,
    this.title,
    this.description,
    this.required = false,
  });

  /// The argument's name, or `null` for the parameter's.
  final String? name;

  /// The name for people, or `null`.
  final String? title;

  /// What it is, or `null`.
  final String? description;

  /// Whether the client must give it.
  final bool required;
}

/// Makes a bean's method the completions of an argument of the prompt
/// [prompt] or of the resource template [uri].
///
/// Its parameters: a `String` gets the value typed so far, an
/// `McpCompleteRequest` the whole request, an `McpRequestContext` the
/// request's context. Its result: an `McpCompleteResult` as it is, or a
/// list of strings.
///
/// ```dart
/// @Service()
/// class BookCompletions {
///   final _isbns = ['9780141439518', '9780141439587', '9780199535569'];
///
///   @McpComplete(prompt: 'summarize')
///   List<String> isbns(String prefix) => [
///     for (final isbn in _isbns)
///       if (isbn.startsWith(prefix)) isbn,
///   ];
/// }
/// ```
///
/// Spring AI (Java): `@McpComplete`.
@BeanMethodAnnotation()
class McpComplete {
  /// The completions of the prompt [prompt] or the template [uri].
  const McpComplete({this.prompt, this.uri})
    : assert(
        (prompt == null) != (uri == null),
        'Name either a prompt or a uri',
      );

  /// The prompt, or `null`.
  final String? prompt;

  /// The resource template, or `null`.
  final String? uri;
}

/// Marks the parameter of an MCP method that gets the request's progress
/// token (`null` when the client asked for no progress).
///
/// Spring AI (Java): `@McpProgressToken`.
class McpProgressToken {
  /// The marker.
  const McpProgressToken();
}

/// Makes a bean's method the answer of the MCP clients [clients] (their
/// connections' names) to a server's sampling requests: its one parameter
/// gets the `McpCreateMessageRequest`, it returns the
/// `McpCreateMessageResult` (or a `Future` of it). The clients declare the
/// `sampling` capability. One method per client; a second fails the
/// startup with an [ArgumentError]. A connection of the 2026-07-28
/// revision (`protocol: modern`) does not call it: a warning says so when
/// its client is made (an `McpClientSpec.sampling` set by an
/// `McpClientCustomizer` answers its sampling input requests).
///
/// The 2026-07-28 revision deprecates sampling: it stays at least until
/// the first revision on or after 2027-07-28, which may remove it.
///
/// ```dart
/// @Service()
/// class BooksSampling {
///   BooksSampling(ChatClientBuilder builder) : _chat = builder.build();
///
///   final ChatClient _chat;
///
///   @McpSampling(clients: ['books'])
///   Future<McpCreateMessageResult> sample(
///     McpCreateMessageRequest request,
///   ) async {
///     final question = [
///       for (final message in request.messages)
///         for (final block in message.content)
///           if (block case McpTextContent(:final text)) text,
///     ].join('\n');
///     final answer = await _chat.prompt(question).call().content();
///     return McpCreateMessageResult.text(answer ?? '', model: 'notes');
///   }
/// }
/// ```
///
/// Spring AI (Java): `@McpSampling`.
@BeanMethodAnnotation()
class McpSampling {
  /// The sampling of [clients].
  const McpSampling({required this.clients});

  /// The connections whose clients it answers for.
  final List<String> clients;
}

/// Makes a bean's method the answer of the MCP clients [clients] to a
/// server's elicitation requests (it asks the user): its one parameter
/// gets the `McpElicitRequest`, it returns the `McpElicitResult` (or a
/// `Future` of it). The clients declare the `elicitation` capability (its
/// form mode; URL mode through an `McpClientCustomizer`'s capabilities).
/// One method per client; a second fails the startup with an
/// [ArgumentError]. A connection of the 2026-07-28 revision
/// (`protocol: modern`) does not call it: a warning says so when its
/// client is made (an `McpClientSpec.elicitation` set by an
/// `McpClientCustomizer` answers its elicitation input requests).
///
/// Spring AI (Java): `@McpElicitation`.
@BeanMethodAnnotation()
class McpElicitation {
  /// The elicitation of [clients].
  const McpElicitation({required this.clients});

  /// The connections whose clients it answers for.
  final List<String> clients;
}

/// Makes a bean's method a consumer of the log messages the servers of
/// [clients] send: its one parameter gets the `McpLoggingMessage`.
///
/// The 2026-07-28 revision deprecates logging (a server logs only on the
/// stream of a request whose client asked for a level): it stays at least
/// until the first revision on or after 2027-07-28, which may remove it.
///
/// Spring AI (Java): `@McpLogging`.
@BeanMethodAnnotation()
class McpLogging {
  /// The consumer of [clients]' log messages.
  const McpLogging({required this.clients});

  /// The connections whose messages it gets.
  final List<String> clients;
}

/// Makes a bean's method a consumer of the progress the servers of
/// [clients] send of their requests: its one parameter gets the
/// `McpProgressNotification`. With one, every tool call of those clients
/// asks for its progress.
///
/// Spring AI (Java): `@McpProgress`.
@BeanMethodAnnotation()
class McpProgress {
  /// The consumer of [clients]' progress.
  const McpProgress({required this.clients});

  /// The connections whose progress it gets.
  final List<String> clients;
}

/// Makes a bean's method a consumer of the tools of the servers of
/// [clients] each time they change: its one parameter gets the
/// `List<McpToolDefinition>` listed again. A 2026-07-28 connection hears
/// of a change only with `listen: true`. An empty [clients] is every
/// connection.
///
/// Spring AI (Java): `@McpToolListChanged`.
@BeanMethodAnnotation()
class McpToolListChanged {
  /// The consumer of [clients]' tools; an empty [clients] is every
  /// connection.
  const McpToolListChanged({required this.clients});

  /// The connections whose tools it gets, or empty for every one.
  final List<String> clients;
}

/// Makes a bean's method a consumer of the resources of the servers of
/// [clients] each time they change: its one parameter gets the
/// `List<McpResourceDefinition>` listed again.
///
/// Spring AI (Java): `@McpResourceListChanged`.
@BeanMethodAnnotation()
class McpResourceListChanged {
  /// The consumer of [clients]' resources; an empty [clients] is every
  /// connection.
  const McpResourceListChanged({required this.clients});

  /// The connections whose resources it gets, or empty for every one.
  final List<String> clients;
}

/// Makes a bean's method a consumer of the prompts of the servers of
/// [clients] each time they change: its one parameter gets the
/// `List<McpPromptDefinition>` listed again.
///
/// Spring AI (Java): `@McpPromptListChanged`.
@BeanMethodAnnotation()
class McpPromptListChanged {
  /// The consumer of [clients]' prompts; an empty [clients] is every
  /// connection.
  const McpPromptListChanged({required this.clients});

  /// The connections whose prompts it gets, or empty for every one.
  final List<String> clients;
}
