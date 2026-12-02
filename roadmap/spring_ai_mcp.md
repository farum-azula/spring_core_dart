# MCP in spring_boot_starter_ai (planned)

> **In 0.11.0, after the chat client** ([spring_ai.md](spring_ai.md), step
> 8 of its order of work): the tool calling and the MCP tools share the
> generated JSON schemas. Checked against Spring AI 2.1.0 (MCP Java SDK
> 2.2, the "modern" protocol revision 2026-07-28) on 28 November 2026;
> the protocol versions are read again in the MCP specification before
> it is built.

MCP (Model Context Protocol) servers and clients in Dart, like Spring AI's
MCP starters, inside `spring_boot_starter_ai`. Beans' methods become tools,
resources, prompts and completions that AI clients (Claude, IDEs, agents)
call; the tools of other MCP servers become tools of the `ChatClient`.

## Server

```dart
@Service()
class BookTools {
  BookTools(this.books);
  final BookService books;

  @McpTool(description: 'Find a book by its ISBN')
  Future<Book> findBook(
    @McpToolParam(description: 'ISBN-10 or ISBN-13') @Length(min: 10, max: 13) String isbn,
  ) => books.find(isbn);

  @McpResource(uri: 'books://catalog', description: 'The whole catalog')
  Future<List<Book>> catalog() => books.all();

  @McpPrompt(description: 'Summarize a book for a reader')
  String summarize(String isbn) => 'Summarize the book $isbn in three sentences.';

  @McpComplete(prompt: 'summarize')
  Future<List<String>> isbns(String prefix) => books.isbnsStartingWith(prefix);
}
```

```yaml
spring:
  ai:
    mcp:
      server:
        name: books
        version: 1.0.0
        protocol: streamable   # streamable | stateless | modern | (stdio: true)
```

- **Annotations** (Spring AI 2.x, `org.springframework.ai.mcp.annotation`):
  `@McpTool`, `@McpToolParam`, `@McpResource`, `@McpPrompt`, `@McpComplete`;
  special parameters `McpSyncRequestContext` / async, `McpTransportContext`,
  `@McpProgressToken`, `McpMeta`. The generator writes every tool's input
  schema at build time (types, nullability, descriptions, validation
  constraints), the same schemas as `@Tool`; arguments are read with the
  `ObjectMapper` and validated (server-side input validation on by
  default, as in 2.0).
- **Exceptions** dispatched as for `@Tool` (2.0.1): the processor decides
  what the client sees.
- **Transports**: Streamable HTTP (the default) on
  [spring_boot_starter_web](spring_boot_starter_web.md): `POST` / `GET` /
  `DELETE` on one endpoint, SSE answers, `Mcp-Session-Id`,
  `Last-Event-ID`, `maxSessions` and `sessionIdleTimeout` (2.0.1);
  stateless HTTP; the modern revision (2026-07-28,
  `spring.ai.mcp.server.protocol: modern`); stdio for local tools (a
  compiled Dart executable, no web starter). **No SSE transport**: it is
  deprecated in 2.x. The AI starter does not depend on the web starter;
  an application serving MCP over HTTP lists it.
- **Server to client**: progress (`McpAsyncNotifier`), logging,
  `notifications/tools/list_changed`, sampling and elicitation requests
  (elicitation types as `ParameterizedTypeReference`'s Dart equivalent: the
  introspected class), `InputRequiredResult` (2.1).
- **Security**: `Origin` checks and `127.0.0.1` by default for local
  servers; the OAuth 2.1 resource server and protected resource metadata
  from [spring_boot_starter_security](spring_boot_starter_security.md);
  `@PreAuthorize` on tool methods through the beans' proxies. (Spring's MCP
  security is a community project; ours is the security starter's.)
- **Flutter**: the app's beans as tools for a desktop assistant; the server
  runs in the main isolate with the same beans as the UI. Not on phones or
  in the browser over stdio (`ModulePlatform`).

## Client

- Connections by name (`spring.ai.mcp.client.streamable-http.connections.*`,
  `stdio.connections.*`, `protocol: modern` per connection), client scope
  `PER_REQUEST` (default), `SHARED`, `CUSTOM` (2.1).
- The servers' tools as a `ToolCallbackProvider` with `McpToolFilter`, for
  `ChatClient.tools(...)`; not listed eagerly.
- Client annotations: `@McpLogging`, `@McpSampling`, `@McpElicitation`,
  `@McpProgress`, `@McpToolListChanged`, `@McpResourceListChanged`,
  `@McpPromptListChanged`; `McpClientCustomizer`.

## Tests

An in-memory MCP client over `MockMvc` (`tools/list`, `tools/call`) and
over stdio pipes; recorded sessions for the client.

## Dependencies

Only this repository and the Dart team: JSON-RPC and the schema are small
enough to write here. The protocol revisions supported are listed in the
README.

## Status (29 November 2026, nothing committed)

Server built and tested (29 tests; the generator's placements 8): the
schema of both revision families (`lib/src/mcp/schema`), `McpServer`
(sessions before 2026-07-28, the stateless 2026-07-28 requests with
`server/discover`, version checks, `resultType`, cache hints, pages,
list changes, resource subscriptions), the stdio transport, the HTTP
transport as a `HandlerMapping` (Streamable HTTP with sessions,
stateless, 2026-07-28 with `Mcp-Method`/`Mcp-Name` checks and
`subscriptions/listen`; origins, sizes, session limits and expiry), the
annotations and their generator placements, `spring.ai.mcp.server.*`.

Client built and tested (the MCP tests now 38): `McpClient` (both
revision families, a forgotten session initialized again, pages,
progress), the Streamable HTTP transport on the application's
`HttpTransport` (sessions, 2026-07-28 headers and `_meta`, listening) and
the stdio transport (a process), `McpToolCallbackProvider` with
`McpToolFilter` and `DefaultMcpToolNamePrefixGenerator`,
`spring.ai.mcp.client.*` with its build switch.

Spring AI 2.1 parity pass (29 November 2026, the MCP tests now 71; the
generator's placements 11):
the 2026-07-28 connections named and filtered as Spring does
(`McpModernToolNamePrefixGenerator.connectionPrefix`, `McpModernToolFilter`,
a legacy filter alone refused, nested `McpModernToolCallbackProvider`,
duplicate names a `StateError`); `ToolContextToMcpMetaConverter`
(Spring's default, `noOp`, a bean); the client's properties
(`root-change-notification`, `modern.call-timeout`,
`stdio.servers-configuration`, `annotation-scanner.enabled`) and the
server's (`request-timeout`, `tool-response-mime-type`,
`modern.discover-cache-scope`, `page-size`, `subscriptions`,
`annotation-scanner.enabled`); the server's requests to its client
(sampling, elicitation, roots, ping, in a session) and its roots
handlers; the client's answers (roots, sampling, elicitation), consumers
and `setLoggingLevel`; the client annotations (`@McpSampling`,
`@McpElicitation`, `@McpLogging`, `@McpProgress`, the list-changed ones,
with the generator's placements); `McpClientCustomizer`,
`McpServerCustomizer`; `@McpToolParam(header)` (`x-mcp-header`,
`Mcp-Param-*` sent and checked, `-32020`), `meta` and
`requiredCapabilities` (`-32021`) on `@McpTool`, `@McpResource`,
`@McpPrompt`, `@McpResource(annotations, ttlMs, cacheScope)`, `McpMeta`.

0.11.1 (1 December 2026): multi round-trip requests of 2026-07-28 on
both sides (`McpInputRequiredResult` with `McpCallToolOutcome`,
`McpReadResourceOutcome`, `McpGetPromptOutcome` handlers; the state
sealed by `McpHmacRequestStateCodec`, `modern.request-state-secret`,
`request-state-ttl`, an `McpRequestStateCodec` bean; the client's
handlers answer the input requests and it asks again, `maxInputRounds`;
in a session the server fulfils them itself); the client scopes of
2026-07-28 (`client-scope: per-request`, `shared`, `custom` with an
`McpModernClientScope` bean; `McpModernConnection`) and the tools of a
2026-07-28 connection resolved for each request
(`AsyncToolCallbackProvider`, kept as the listing's `ttlMs` and
`cacheScope` allow). The 2026-07-28 revision deprecates roots, sampling
and logging (SEP-2577; removed at the earliest in the first revision on
or after 2027-07-28): documented next to their APIs.

Not yet: `@PreAuthorize` and the OAuth resource server on tools; the
security starter's resource metadata; Spring AI's
`McpHttpAuthorizationErrorHandler`, `SyncModernMcpToolCallCustomizer`
and `transportContextProvider` (a client customizer reads the caller
when a `per-request` client is made).
