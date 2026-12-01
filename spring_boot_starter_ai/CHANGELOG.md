## Unreleased

- First release: Spring AI 2.1 for the family (tested live on Ollama
  only, so far): chat models,
  `ChatClient`, advisors, tools (with call confirmation and tool search),
  structured output; Anthropic, OpenAI (Chat Completions, the Responses
  API, compatible servers such as Groq), Google GenAI (the Interactions
  API), Ollama, Mistral AI, DeepSeek; embeddings, vector stores, RAG and
  ETL; sessions in memory and on JDBC; decisions (OpenAI's Decisions API,
  System One: TypeSafe, Laya, llmman, Ollama), evaluators; OpenAI's
  embedding, image, transcription, speech and moderation models, Mistral
  AI's moderation; local models' adapters; retries, observations, key
  warnings and `ApiKey` (a key asked for on each request) as in Spring AI
  2.1; OpenAI's `cl100k_base` and `o200k_base` tokenizers; the MCP server
  (annotations, every protocol revision to 2026-07-28, Streamable HTTP,
  stateless and stdio transports) and client (HTTP and stdio connections,
  the servers' tools for the chat models). Checked against Spring AI
  2.1.0's sources: its configuration keys, defaults and behaviours.
- **Security:** an MCP stdio server cannot fail the application: its
  stdout and stderr are read with malformed UTF-8 replaced and their
  errors handled, a line that is no JSON-RPC message and a message whose
  fields have the wrong types (a log message's `logger`, a progress's
  numbers, in a stdio stream or an HTTP request's event stream) are
  dropped and logged, a broken stdin ends the connection instead of
  failing the zone; once the process ends every request waiting and
  every later one fails at once with an `McpError` (the process is not
  started again), and so do they once the transport is closed; a request
  that times out is forgotten, its late answer dropped
  (`McpClientTransport.request(timeout:)`). A line, an HTTP body or an
  event over `spring.ai.mcp.client.max-message-size` (new, 16 MB) is
  skipped (stdio, with a warning) or fails its request (HTTP) without
  being read whole (`McpStdioClientTransport(maxMessageSize:)`,
  `McpStreamableHttpClientTransport(maxMessageSize:)`): an answer, and
  the bodies the client reads and drops, of a notification, of its
  answer to a server's request, of a `404` and of a refused listen
  stream (the body of the `DELETE` that ends a session is read up to the
  limit and left). A notification, an answer to the server and the end
  of a session wait `spring.ai.mcp.client.request-timeout` at most, so
  a server that answers `notifications/initialized` with a body that
  never ends cannot hold up `initialize()` and the application's start.
- **Security:** an MCP HTTP exchange whose timeout runs out is given up
  (`McpClientTransport.send(timeout:)` and `close(timeout:)`, as
  `request(timeout:)`): aborted while the headers of its answer have not
  arrived, its body cancelled after them, which closes the connection,
  so a JSON body that trickles or an event stream of keep-alive comments
  and small events without end holds neither the connection nor the
  client, and its messages stop at the timeout; the `DELETE` that ends a
  session too. `McpClient.close()` ends the listen stream (the `GET`, or
  the 2026-07-28 `subscriptions/listen` a server counts against its
  per-client cap) and every request on its way; a closed client drops
  what its transport still hands it (a `list_changed` no longer lists
  the tools again and initializes a session on it) and refuses every
  request, `initialize()` included, with an `McpError`
  (`McpClient.isClosed`). `close()` returns even with a paused listener
  of `notifications`, or when called from a loop over them; a client
  closed while its transport starts ends the transport again, so no
  stdio process is left running. A stdio server that does not read its stdin no
  longer holds up `close()` and stays running: its stdin is waited for
  `McpStdioClientTransport.stdinWait` (500 ms) at most, then the process
  is ended. `McpClients` closes its clients together, so servers that do
  not answer hold up the application's shutdown `request-timeout` once,
  not once each.
- A timed-out MCP request names the server and the method on HTTP too
  (`The MCP server at http://localhost:8080/mcp did not answer
  tools/call`, the URL without its query, as stdio names its command),
  and a call over `modern.call-timeout` names the server and the tool,
  instead of `Future not completed`. The README and the `request-timeout`
  property say that a tool call is one request, whose timeout the
  server's progress does not extend: slow tools need it raised.
- `McpToolCallback` (the revisions before 2026-07-28) gives the model a
  result with no `content` but `structuredContent` as that structured
  content in a text block, the form MCP asks servers to send with it,
  instead of `[]`; so does `Error calling tool: ...`.
- **Security:** a server's result whose fields have the wrong types (a
  `tools/call` result whose `content` is no list, a `tools/list` whose
  `tools` is none, a `server/discover` whose `supportedVersions` is a
  string) fails with an `McpError` naming the field, never a `TypeError`:
  a tool's reaches the model as the tool's failure instead of failing the
  whole `ChatClient` call, and so does a result marked `isError`
  (`Error calling tool: ...`, an `Exception`, as Spring AI's
  `IllegalStateException`).
- **Security:** an MCP stdio server's process gets only `HOME`,
  `LOGNAME`, `PATH`, `SHELL`, `TERM`, `TMPDIR` and `USER` of the
  application's environment (the Windows set on Windows, with `COMSPEC`
  and `PROGRAMFILES`), and its connection's `env`, as with the MCP SDKs
  for TypeScript and Python (the README and the properties name what to
  pass in `env`: `DISPLAY`, `WAYLAND_DISPLAY`, a proxy, the certificates
  of a TLS inspection);
  `spring.ai.mcp.client.stdio.inherit-environment: true` (new, `false`
  by default) or `McpStdioClientTransport(inheritEnvironment: true)`
  passes all of it, as Spring AI does
  (`McpStdioClientTransport.environmentOf`, `inheritedVariables`,
  `inheritedWindowsVariables`). The README shows the `cmd.exe /c npx`
  form for Windows.
- **Security:** a provider's key from the environment
  (`OPENAI_API_KEY`, `MICROSOFT_FOUNDRY_API_KEY`, `GITHUB_TOKEN`,
  `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`) goes only to that
  provider's own host over `https`; another base URL gets the key of its
  `api-key` property only, and Microsoft Foundry no longer falls back to
  `OPENAI_API_KEY` (`ApiKeys.fromEnvironment`,
  `OpenAiModelProvider.keyHosts`). A deliberate difference from Spring
  AI.
- Anthropic's key goes in `x-api-key` (`api-key`, the `anthropicApiKey`
  bean, `ANTHROPIC_API_KEY`); without one, `ANTHROPIC_AUTH_TOKEN`, an
  OAuth access token, goes in `Authorization: Bearer` with the
  `anthropic-beta` OAuth needs (`oauth-2025-04-20`) added to each
  request's, as Anthropic's SDKs send them.
- **Security:** a tool that requires confirmation is not offered by the
  MCP server (with a warning) unless
  `spring.ai.mcp.server.expose-tools-requiring-confirmation: true` (new),
  which marks it `destructiveHint`. The chat loop's confirmation policy
  decides: `@Tool(requiresConfirmation: true)`,
  `spring.ai.tools.confirmation.tools` and every
  `ToolCallConfirmationPolicy` bean (`spring.ai.tools.confirmation.enabled:
  false` leaves out only the flag, as in the chat loop), and a call a
  policy names by its arguments is refused with an error result.
- **Security:** a tool's `Exception` reaches an MCP client as the message
  of the application's `ToolExecutionExceptionProcessor` (the exception's
  message without its type; `McpServer(toolExecutionExceptionProcessor:)`)
  instead of its whole text; an `Error`, or a processor that throws,
  gives a bare internal error; the failure is logged on the server. An
  exception without a text of its own (Dart's `Instance of '<type>'`)
  is `Exception occurred in tool: <name> (<type>)`, for an MCP client and
  for the model (`DefaultToolExecutionExceptionProcessor.messageOf`).
- **Security:** the MCP HTTP server bounds what one client holds:
  `spring.ai.mcp.server.max-sessions-per-client` (100, then `429`),
  `streamable-http.max-streams-per-session` (2 `GET` streams, then
  `409`), `modern.max-listen-streams-per-client` (16
  `subscriptions/listen` streams, then `429`) and
  `max-resource-subscriptions` (100 per session or listen stream), and
  what all of them hold: `modern.max-listen-streams` (1000, then `503`),
  all new, as `max-sessions` (1000, then `503`). A client is its
  address, an IPv6 one its `/64` (whose addresses one host may rotate
  through), an IPv4-mapped one its IPv4 address. These sizes and limits,
  `max-request-size`, `modern.page-size` and
  `spring.ai.mcp.client.max-message-size` are checked when they are
  bound: 0 or less stops the start, naming the property.
- **Security:** an MCP resource template's variable is one path segment:
  a URI whose variable decodes to a value with `/` or `\`, to `.` or
  `..`, or has an escape that is no UTF-8, matches no template.
- **Security:** each provider's base URL and each MCP HTTP connection
  joins the application's allow list as its host on its port (a URL
  entry of spring_web_dart's `AllowedAddresses`): enabling Ollama allows
  `localhost:11434`, no longer every port of `localhost`.
- The MCP client stops a list whose server repeats its `nextCursor`, gives
  a cursor that is no string or more than `McpClient(maxPages:)` pages
  (1000), with an `McpError`.
- The tool loop has a ceiling with `spring.ai.tools.limits.on-limit-exceeded:
  return-error-response`: a model that calls a tool again over a limit it
  was told of ends the loop with a `ToolCallLimitExceededException`'s
  answer (Spring AI has no cap). The calls of an answer cut at the token
  limit (`FinishReasonCategory.truncated`) are not run
  (`DefaultToolExecutionEligibilityChecker`, `DefaultToolCallingManager`),
  and a cut call sent back is `{}` for Anthropic, Ollama and Google GenAI
  instead of failing the request.
- `ToolSearchToolCallingAdvisor` reads a tool search result that is no
  JSON (a search whose arguments were not) as no tools found, instead of
  failing the call.
- A streamed answer the caller cancels cancels the model's request at
  once: `ToolCallingAdvisor`, `SimpleLoggerAdvisor`, the session advisors,
  `MessageAggregator.aggregating` and the providers' stream decoders no
  longer hold it until the model's next chunk. A cancel while the tool
  loop aggregates a round (an asynchronous `doAfterStream`) runs none of
  its tools, and a reader that fails, or a source that fails, while the
  source's cancel fails too leaves no uncaught error in the zone
  (`StreamLoop.forEach`, the providers' stream decoders).
- `LocalChatModel.stream` takes its turn when it is listened to: a stream
  nobody listens to no longer holds up the generations after it.
- The tokenizer merges a piece over 500 bytes with a heap (jtokkit's
  `TokenEncoderLarge`), the same tokens in time in proportion to the
  piece's length: 320,000 letters in 86 ms instead of 23 s.
- A provider's chat options merged over portable ones (a client's
  default `ChatOptions` under a request's `AnthropicChatOptions` with
  `thinking`) keep their own settings, the portable ones filling what
  they leave unset (`ChatOptions.mergedWith`).
- The MCP server's `capabilities.resource-subscribe` (default `false`)
  lets a client subscribe to a resource's changes whatever the protocol
  (`resources/subscribe`, a resource named by `subscriptions/listen`),
  and `max-request-size` (16 MB, then `413`) is the largest body of
  every HTTP protocol.
- `spring.ai.model.embedding.text` (Google GenAI's text embedding model,
  Spring AI's key) is described for the editors; a YAML file holds it or
  `spring.ai.model.embedding`, not both, so with both providers they go
  in `application.properties`.
- Google GenAI's speech model takes an empty text when speakers' turns
  are said instead.
