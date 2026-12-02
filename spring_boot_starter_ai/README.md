# spring_boot_starter_ai

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

> **Tested live on Ollama only, so far.** The other providers (OpenAI,
> Anthropic, Google GenAI, Mistral AI, DeepSeek and the rest) are tested
> against their APIs' requests and responses, not yet against the real
> services. The plan, section by section:
> [roadmap/spring_ai.md](../roadmap/spring_ai.md).

**Documentation:** [farum-azula.org/components/spring-boot-starter-ai](https://farum-azula.org/components/spring-boot-starter-ai)

```yaml
# pubspec.yaml
dependencies:
  spring_boot_starter_ai: ^0.11.0

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.11.0
```

Spring AI for [`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart):
the API of **Spring AI 2.1** — `ChatClient` and its advisors, chat models
and messages of ordered parts, tools, structured output — and every model
provider in one starter, each an HTTP service client (`@HttpExchange`) of
a group of its own. On the VM, in AOT executables, in Flutter and on the
web.

```yaml
# lib/resources/application.yml
spring:
  ai:
    model.chat: anthropic          # the provider in the build; a list for several
    anthropic:
      api-key: ${ANTHROPIC_API_KEY}
      chat.model: claude-sonnet-5-5   # required: there is no default model
```

```dart
@Service()
class Librarian {
  Librarian(ChatClientBuilder builder)
    : chat = builder.defaultSystem('You recommend books.').build();

  final ChatClient chat;

  Future<String?> recommend(String mood) => chat
      .prompt()
      .user('Something for a {mood} evening', params: {'mood': mood})
      .call()
      .content();

  Stream<String> recommendStreaming(String mood) =>
      chat.prompt('Something for a $mood evening').stream().content();
}
```

## Examples

- [example/example.dart](example/example.dart): a short application on a
  local Ollama (`ollama pull qwen3:1.7b`): a call, a `@Tool` method of a
  bean that the model calls, and an answer read as a Dart value
  (`entity<T>()`). From this directory: `dart run build_runner build`,
  then `dart run example/example.dart`.
- [../example/ai_guide](../example/ai_guide/README.md): the guide, one
  application with a chapter per Spring profile (chat, tools, structured
  output, RAG, sessions, an MCP server and client, the prompt cache), each
  written both declaratively and in code:
  `dart run bin/main.dart --spring.profiles.active=rag`.

## What is built

- **Chat models and messages:** `ChatModel` (`call`, `stream`; a model
  runs no tools, as in 2.x), messages of ordered parts (`TextPart`,
  `ReasoningPart`, `ToolCallPart`, `ToolResultPart`, `MediaPart`,
  `UnknownPart`), `Prompt`, immutable `ChatOptions` (`mutate()`),
  `ChatResponse` with `FinishReasonCategory` and `Usage`,
  `MessageAggregator`, `PromptTemplate`, `SystemPromptTemplate`,
  `AssistantPromptTemplate` and `ChatPromptTemplate` (from a `Resource`
  too), `StTemplateRenderer`; a `ToolResultPart` holds text and files
  (`content`), sent as files by Anthropic, OpenAI's Responses API and
  Gemini.
- **`ChatClient`:** the `ChatClientBuilder` bean (a new one per
  injection), `ChatClientBuilderCustomizer`, `ChatClientBuilderConfigurer`;
  `prompt()`, `system`, `user` (params, media), `systemResource` and
  `userResource` (and the builder's defaults), `messages`, `advisors`,
  `options`, `tools`, `toolContext`, `call()` and `stream()`.
- **Advisors:** `CallAdvisor`, `StreamAdvisor`, `BaseAdvisor`, ordered
  chains with `copy` for advisors that run the rest again. A streamed
  answer the caller stops listening to cancels the model's request at
  once, through the tool loop, the logger, session and observation
  advisors and the providers' decoders (not at the model's next chunk).
- **Anthropic:** the Messages API (`AnthropicApi`), `AnthropicChatModel`
  with thinking sent back with its signature, tools with a tool choice,
  images and PDFs, structured output and effort, prompt caching
  (`AnthropicCacheOptions`: strategies, time to live, 4 breakpoints),
  citation documents and their citations, the web search
  (`web_search_20260318`, with `allowed-callers`), Agent Skills (no
  `anthropic-beta`: Skills, the Files API and the code execution are out
  of beta on the Claude API), the end user's metadata, per-request
  headers, the rate limits of a call's headers (`AnthropicRateLimit`),
  streaming; a block of an unknown kind goes back as it came. The
  thinking of a message whose earlier history a session's compaction or
  window changed is not sent back (the API refuses it with a 400; see
  "Sessions and thinking"). `spring.ai.anthropic.*` as Spring
  AI's (`timeout`, `custom-headers`, `chat.*`); retries are
  `spring.ai.retry.*`. The key goes in `x-api-key` (`api-key`, the
  `anthropicApiKey` bean, `ANTHROPIC_API_KEY`); without one, an OAuth
  access token in `ANTHROPIC_AUTH_TOKEN` goes in `Authorization: Bearer`
  with the `anthropic-beta` OAuth needs (`oauth-2025-04-20`), as
  Anthropic's SDKs send them.
- **OpenAI:** Chat Completions (`OpenAiChatModel`,
  `spring.ai.openai.chat.*`) and the Responses API
  (`OpenAiResponsesChatModel`, `spring.ai.openai.chat.api: responses`,
  `spring.ai.openai.responses.*`) on `OpenAiApi`; every compatible server
  through `base-url` (Groq, vLLM, LM Studio), Microsoft Foundry (Azure
  OpenAI: `microsoft-foundry`, `microsoft-deployment-name`,
  `microsoft-foundry-service-version`, the key as `api-key`; Spring AI's
  Azure `credential` is not supported, a key or an `openAiApiKey` bean is)
  and GitHub Models (`git-hub-models`, `GITHUB_TOKEN`), each model's
  `base-url`, `api-key`, `timeout`, `custom-headers` and Foundry settings
  its own or `spring.ai.openai.*`'s, the key `OPENAI_API_KEY` when none is
  set and the base URL is OpenAI's own (see "Differs from Spring"); an
  `OpenAiConnectionDetails` bean gives the base URL and the key of every
  OpenAI model before `spring.ai.openai.base-url` and `api-key` (a
  model's own still win), as Spring AI 2.1's; tools
  (tool choice, strict schemas: `gpt-6-astra`, `gpt-6.1-sol`,
  `gpt-6.1-terra`, `gpt-6.2-astra` and `gpt-6.2-sol` call tools only on
  the Responses API, `spring.ai.openai.chat.api: responses`; `gpt-6-sol`
  and `gpt-6-luna` on Chat Completions only with `reasoning-effort:
  none`), images, audio and PDFs,
  reasoning effort, structured output, streaming. Chat Completions takes
  every option of Spring AI's (seed, logit bias, log probabilities, `n`,
  audio answers, verbosity, `user`, `metadata`, stream options, the
  reasoning sent back unless `replay-reasoning-content: false`, which Groq
  needs) and reads the rate
  limits of the answer's headers (`ChatResponseMetadata.rateLimit`). The
  Responses API is always stateless (`store: false`, the reasoning's
  encrypted content asked for and sent back), its first system message
  the `instructions`; it takes PDFs and other files, the tools OpenAI
  runs (`WebSearchTool`, `FileSearchTool`, `CodeInterpreterTool`,
  `RemoteMcpTool`, `ImageGenerationTool`, `hosted-tools.*`), the tool
  choice, `include`, `truncation`, `verbosity` and `metadata`. Besides chat, each built with its
  selector: `OpenAiEmbeddingModel` (`/embeddings`,
  `spring.ai.model.embedding: openai`), `OpenAiImageModel`
  (`/images/generations`, `spring.ai.model.image`),
  `OpenAiAudioTranscriptionModel` (a multipart upload to
  `/audio/transcriptions`, streamed too; `spring.ai.model.audio.transcription`),
  `OpenAiAudioSpeechModel` (`/audio/speech`, the audio bytes or a stream of
  them; `spring.ai.model.audio.speech`), `OpenAiModerationModel`
  (`/moderations`, `spring.ai.model.moderation`) and `OpenAiDecisionModel`
  (the Decisions API, `spring.ai.model.decision`).
- **Google GenAI:** the Interactions API (`GoogleGenAiApi`, on `v1`;
  Vertex AI is not possible yet), `GoogleGenAiChatModel` with thoughts
  sent back with their signatures, thinking level, tools and tool choice,
  Google Search grounding (`google-search-retrieval`), images, audio,
  video and PDFs, structured output (`response-schema` too), safety
  settings, billing labels, streaming; server-side tools' steps go back as
  they came and are in the message metadata `serverSideToolInvocations`,
  the usage has Google's counts unless
  `include-extended-usage-metadata: false`, and `store` is `false` unless
  asked. No `Api-Revision` header: Google ignores it since the legacy
  schema went (8 June 2026), and a browser's preflight that names it is
  refused, so a Flutter web build sends only `content-type` and
  `x-goog-api-key`. Embeddings: `GoogleGenAiTextEmbeddingModel` (`embedContent`,
  `batchEmbedContents`), built with `spring.ai.model.embedding.text:
  google-genai`. On `generateContent` (`v1beta`), each built with its
  selector naming `google-genai`: `GoogleGenAiImageModel` (the Gemini
  image models, `spring.ai.model.image`), `GoogleGenAiTranscriptionModel`
  (the audio inline, `spring.ai.model.audio.transcription`) and
  `GoogleGenAiTextToSpeechModel` (Gemini-TTS: a voice, a replicated voice
  or two speakers, WAV or raw PCM; `spring.ai.model.audio.speech`).
- **Ollama:** `/api/chat` (`OllamaApi`; a local server, or Ollama's cloud
  with `spring.ai.ollama.api-key`), `OllamaChatModel` with thinking sent
  back, `think` levels, tools, images, the answer's schema as `format`
  (`json` or a schema), every runtime option of Spring AI 2.1 (`num_ctx`,
  `seed`, `mirostat`, ..., sent only when set), streaming of
  newline-delimited JSON; the model is pulled at startup only
  when `spring.ai.ollama.init.pull-model-strategy` says so (default
  `never`). Embeddings: `OllamaEmbeddingModel` (`/api/embed`), built with
  `spring.ai.model.embedding: ollama`. Decisions: `OllamaDecisionModel` on
  `/v1/systemone`, the System One protocol (`SystemOneDecisionMapper`),
  built with `spring.ai.model.decision: ollama`.
- **Mistral AI:** `/v1/chat/completions` (`MistralAiApi`),
  `MistralAiChatModel` with thinking sent back with its signature, tools
  (the application's own too) and tool choice, images and documents,
  reasoning effort, the safety prompt (off unless set), seed, `n`,
  structured output, streaming; chunks of an unknown kind go back as
  they came; no `top_k` (Mistral has none). Embeddings:
  `MistralAiEmbeddingModel` (`/v1/embeddings`, `float` or `base64`),
  built with `spring.ai.model.embedding: mistral`. Moderation:
  `MistralAiModerationModel` (`/v1/moderations`), built with
  `spring.ai.model.moderation: mistral`. OCR: `MistralOcrApi`
  (`/v1/ocr`, the bean `mistralOcrApi`; Markdown per page, the images
  found) with `spring.ai.mistralai.ocr.*`, built with
  `spring.ai.model.ocr: mistral`.
- **System One:** `SystemOneDecisionModel` on `/v1/systemone`
  (`SystemOneApi`): TypeSafe's Jev models by default, or Laya, llmman or
  another server of the protocol at `spring.ai.systemone.base-url`; its
  own retries (`spring.ai.systemone.retry.*`, a rate limit included),
  TypeSafe's request id as the response's id, `listModels()`; built with
  `spring.ai.model.decision: systemone`; a key is required for TypeSafe's
  server (`spring.ai.systemone.api-key` or a `systemOneApiKey` bean), not
  for one of the application's (Spring AI asks it for every server).
- **DeepSeek:** `DeepSeekApi` in OpenAI's format, `DeepSeekChatModel`
  with `reasoning_content` read back and sent back (DeepSeek needs it
  after a tool call), thinking and its effort, tools (the application's
  own too) and tool choice, images, JSON mode, log probabilities, chat
  prefix completion on `/beta` (both paths configurable), streaming; the
  penalties and top-k are not sent.
- **Tools:** `@Tool` and `@ToolParam` on bean methods (a `Future` result
  too; only on beans: the generator lists their methods, where Spring
  AI's `ToolCallbacks.from` reads any object by reflection; an object
  that is no bean gives its tools as `FunctionToolCallback`s),
  `FunctionToolCallback`, the `ToolCallingManager` bean of
  `spring.ai.tools.*` (limits, resolution, confirmation), the tool loop in
  `ToolCallingAdvisor` with its hooks (a `ToolExecutionEligibilityChecker`
  bean deciding which answers it runs), `returnDirect`, tool call
  confirmation (`ToolCallConfirmationPolicy`, a paused reply,
  `ToolCallDecisions` run through the manager); a failed tool tells the
  model its message (`DefaultToolExecutionExceptionProcessor`,
  `rethrowIf`), as Spring AI's, not marked as an error; arguments the
  model fills for the application (`AugmentedToolCallback`,
  `AugmentedToolCallbackProvider`, `ToolInputSchemaAugmenter`). The calls
  of an answer cut at the token limit are not run (the last one may be
  cut too): the cut answer is the loop's; a cut call sent back later has
  `{}` as its arguments for Anthropic, Ollama and Google GenAI. With
  `spring.ai.tools.limits.on-limit-exceeded: return-error-response` the
  model is told of a limit once: a call over a limit it was told of ends
  the loop as `throw` does.
- **Tool search:** `ToolSearchToolCallingAdvisor` (only `toolSearchTool`
  first, then the tools found), `RegexToolIndex`, `LuceneToolIndex`
  (BM25, in Dart), `VectorToolIndex`, `DecisionToolIndex` (a decision
  model's pick, or none), eviction strategies;
  `spring.ai.chat.client.tool-search-advisor.*` (`lucene` and `decision`
  in the build only when `tool-index-type` names them).
- **Sessions:** `SessionService`, `DefaultSessionService`, the log of
  `SessionEvent`s, `EventFilter`, `EventQuery`, `InMemorySessionRepository`,
  compaction (`TurnCountTrigger`, `TokenCountTrigger`,
  `WindowCompactionStrategy`, counting with `cl100k_base` unless given an
  estimator, `ChatModelSummarizer`), `SessionAdvisors`
  (`SessionTurnAdvisor`, `SessionMemoryAdvisor`), `SessionRecallTools`;
  `spring.ai.session.*`. A model's message the newest compaction carried
  over, or one a window of the history kept after cutting older events,
  goes into the prompt marked `AssistantMessage.historyChanged`, and
  Anthropic's request leaves its thinking out (see "Sessions and
  thinking").
- **Guards and logs:** `SafeGuardAdvisor` (`GuardrailRefusal`),
  `SimpleLoggerAdvisor`.
- **Decisions:** `DecisionModel` (yes or no, choice, score questions
  about a text, fields or a conversation, answers with probabilities,
  checked against their questions), `DecisionDocumentReranker` and
  `DecisionDocumentFilter` for RAG.
- **Evaluators:** `RelevancyEvaluator`, `FactCheckingEvaluator`, with
  Spring AI's prompts.
- **Other models:** `ImageModel`, `TranscriptionModel`,
  `TextToSpeechModel`, `ModerationModel`, with their `gen_ai.*`
  observations (none for moderation, as in Spring AI); OpenAI's, Mistral
  AI's moderation and Ollama's decisions above.
- **Local models:** `LocalChatModel` (capabilities, readiness, `prepare`
  and `release`, one generation at a time, a stream taking its turn when
  it is listened to, a prompt it cannot take refused at once), `SnapshotsToDeltas`, and `ChatModelContract` /
  `EmbeddingModelContract` in `testing.dart` for an adapter's tests.
- **Structured output:** `entity<T>()` of `@Introspected` types (schema
  from the class, checked and retried with `validateSchema`, the
  provider's own structured output with `useProviderStructuredOutput`),
  `BeanOutputConverter`, `MapOutputConverter`, `ListOutputConverter`,
  the answer cleaned first (`ThinkingTagCleaner`,
  `MarkdownCodeBlockCleaner`, `WhitespaceCleaner`,
  `CompositeResponseTextCleaner`).
- **Embeddings and vector stores:** `EmbeddingModel` (with
  `embeddingContent` and `embedDocuments` in a `BatchingStrategy`'s
  batches), `TokenCountBatchingStrategy`, the `VectorStore` API,
  `AbstractVectorStore` for a store of your own, `SimpleVectorStore`
  (saved and loaded in Spring AI's JSON: `save`, `load`, `contentAsJson`,
  `loadJson`), `DocumentEmbeddingModel`, filters (`FilterExpressionBuilder`, the text grammar, a parameterized
  SQL converter).
- **RAG:** `QuestionAnswerAdvisor`, `RetrievalAugmentationAdvisor` and its
  modules (query transformers, `MultiQueryExpander`,
  `VectorStoreDocumentRetriever`, `ConcatenationDocumentJoiner`,
  `ContextualQueryAugmenter`), with Spring AI's templates.
- **ETL:** `TextReader`, `JsonReader`, `MarkdownDocumentReader` (of
  `Resource`s), `DefaultContentFormatter` and `MetadataMode`,
  `TokenTextSplitter`, `ContentFormatTransformer`,
  `KeywordMetadataEnricher`, `SummaryMetadataEnricher`,
  `ExtractedTextFormatter`, `FileDocumentWriter`.
- **Tokenizer:** OpenAI's `cl100k_base` and `o200k_base` (`TokenEncoding`,
  the same tokens as tiktoken's; about 25 MB/s compiled; a piece over 500
  bytes, such as a long run of letters, merged with a heap as jtokkit's
  `TokenEncoderLarge` does, in time in proportion to its length),
  `TokenCountEstimator`; `spring.ai.tokenizer.encoding` makes the beans.
- **Retries (`spring.ai.retry.*`):** every model's call is retried on a
  5xx or a lost connection (a 4xx only with `on-client-errors` or
  `on-http-codes`); HTTP errors become `TransientAiException` or
  `NonTransientAiException`; a stream is never retried.
- **Keys that change (`ApiKey`):** a bean named after the provider
  (`anthropicApiKey`, `openAiApiKey`, `googleGenAiApiKey`, `ollamaApiKey`,
  `mistralAiApiKey`, `deepSeekApiKey`, `systemOneApiKey`) gives the key of
  every model of that provider, asked for on each request (`ApiKey.of`,
  `SimpleApiKey`, `NoopApiKey`): a key the user entered and kept with
  `SecretTemplate`, a token the application's server refreshes. Without
  one, the property's key, fixed.
- **Keys in client apps:** in a Flutter build every AI key that is set is
  warned about once at start, saying what whoever has the app can do
  with it.
- **Observations:** Spring AI 2.1's `gen_ai.*` observations of models,
  the `ChatClient`, advisors, tools and vector stores; the token usage
  metric with an `AiMeterRegistry` bean; content off by default (each
  logging switch puts its handler in the build and warns); without
  handlers no measurable cost.
- **JDBC sessions:** `spring.ai.session.repository.jdbc.enabled: true`
  keeps sessions on the application's PostgreSQL or SQLite `DataSource`
  (the data starter); the schema is made on embedded databases, or with
  `initialize-schema: always`.
- **Only what is named is built in**: `spring.ai.model.chat`,
  `spring.ai.model.embedding` (`.text` for Google), `spring.ai.model.image`,
  `spring.ai.model.audio.transcription`, `spring.ai.model.audio.speech`,
  `spring.ai.model.moderation`, `spring.ai.model.decision`,
  `spring.ai.model.ocr`,
  `spring.ai.mcp.server.enabled` (then `.stdio`),
  `spring.ai.mcp.client.enabled`,
  `spring.ai.openai.chat.api`,
  `spring.ai.tokenizer.encoding`, `spring.ai.session.enabled` and
  `spring.ai.chat.client.tool-search-advisor.enabled` are build switches;
  a provider, an API, an encoding or a feature they do not name is no code
  (and no data) at all.
- **MCP server** (`spring.ai.mcp.server.enabled: true`): `@McpTool`,
  `@McpToolParam` (`header` for `Mcp-Param-<name>`), `@McpResource` (a
  URI with `{variables}` is a template; `annotations`, `ttlMs`,
  `cacheScope`), `@McpPrompt`, `@McpArg`, `@McpComplete`,
  `@McpProgressToken` and `McpMeta` on bean methods (schemas written at
  build time, as for `@Tool`; `meta` and `requiredCapabilities`, `-32021`
  in 2026-07-28), specification beans, the application's `ToolCallback`
  beans (`tool-response-mime-type`), `McpServerCustomizer` beans;
  `McpServer` answers every revision: 2025-03-26 to 2025-11-25 with
  `initialize` and sessions, and 2026-07-28 (`server/discover`, the
  version in each request, cache hints, pages, `subscriptions/listen`).
  In a session a handler asks its client: `createMessage`, `elicit`,
  `listRoots` (`request-timeout`), and a client's changed roots reach
  the roots handlers. A 2026-07-28 request asks with a multi round-trip
  request instead: the handler returns an `McpInputRequiredResult`, its
  state sealed (`modern.request-state-secret`, `request-state-ttl`); see
  "MCP multi round-trip requests". The 2026-07-28 revision deprecates
  roots, sampling and logging (removed at the earliest in the first
  revision on or after 2027-07-28).
  Transports: Streamable HTTP with sessions, stateless, or the
  2026-07-28 revision (`spring.ai.mcp.server.protocol`), served by the
  web starter; stdio (`spring.ai.mcp.server.stdio: true`, which needs
  `logging.console.target: stderr`). A browser origin is refused unless
  allowed, sessions are bounded and expire; one client has at most
  `max-sessions-per-client` sessions (100), a session
  `streamable-http.max-streams-per-session` `GET` streams (2) and
  `max-resource-subscriptions` subscriptions (100), a client
  `modern.max-listen-streams-per-client` `subscriptions/listen` streams
  (16) and all clients `modern.max-listen-streams` (1000); a client is
  its address, an IPv6 one its `/64`. A size or a limit of 0 or less
  stops the start. A resource template's variable is one path segment: a
  URI whose variable decodes to a value with `/` or `\`, or to `.` or
  `..`, matches no template. A tool that throws an `Exception` answers
  its client with the message of the application's
  `ToolExecutionExceptionProcessor` (the exception's message, without its
  type; for one without a text of its own, `Exception occurred in tool:
  <name> (<type>)`), one that throws an `Error` with a bare internal
  error; the whole failure is logged on the server. A tool the chat
  loop's confirmation policy names (`@Tool(requiresConfirmation: true)`,
  `spring.ai.tools.confirmation.tools`, a `ToolCallConfirmationPolicy`
  bean) is not offered over MCP, and a call a policy names by its
  arguments is refused, unless `expose-tools-requiring-confirmation:
  true`, which offers them marked `destructiveHint`.
- **MCP client** (`spring.ai.mcp.client.enabled: true`): a client per
  connection of `spring.ai.mcp.client.streamable-http.connections.*`
  (`protocol: legacy` with `initialize` and a session, or `modern` for
  2026-07-28, whose requests are served by the clients its
  `client-scope` makes: `per-request`, `shared` or `custom`; `listen`
  for the server's notifications),
  `stdio.connections.*` and `stdio.servers-configuration` (a process
  each); `McpClients` (tools, resources, prompts, completions of each
  server) and `mcpToolCallbacks`, the servers' tools for
  `ChatClient.tools(...)` (an `AsyncToolCallbackProvider`: a 2026-07-28
  connection's tools resolved for each request, see "MCP client
  scopes"): picked by an `McpToolFilter` bean and named by
  `McpToolNamePrefixGenerator` (unique names, `alt_<n>_` on a clash),
  those of 2026-07-28 by `McpModernToolFilter` and
  `McpModernToolNamePrefixGenerator` (`<connection>_<tool>`); none of the
  tool context goes to a server unless a `ToolContextToMcpMetaConverter`
  bean says what (`ToolContextToMcpMetaConverter.of(...)` for some keys,
  `.defaultConverter` for all, Spring AI's default); a legacy server's
  listed again when it says they changed. A client answers its server's
  sampling, elicitation and roots requests (a 2026-07-28 one, the input
  requests of a multi round-trip request, then asks again) and consumes
  its log messages, progress and list changes: `@McpSampling`,
  `@McpElicitation`, `@McpLogging`, `@McpProgress`,
  `@McpToolListChanged`, ... methods and `McpClientCustomizer` beans.
  The HTTP connections go through the
  application's `HttpTransport` and its allowed addresses (each
  connection's host on its port). What a server sends cannot fail the
  application: a message it cannot read is dropped and logged, a message
  over `spring.ai.mcp.client.max-message-size` (16 MB) is skipped (stdio)
  or fails its request (HTTP; a notification's, an answer's or the end
  of a session's body too: it is read and dropped up to that size), a
  notification, an answer or the end of a session waits
  `request-timeout` at most, a result whose fields have the wrong types
  is an `McpError` (a tool's reaches the model as the tool's failure), a
  list whose server repeats its cursor or gives more than
  `McpClient.maxPages` pages (1000) fails, and once a stdio server's
  process ends, or the client is closed, every request fails at once
  (the process is not started again). An HTTP exchange whose
  `request-timeout` runs out is given up: aborted before its headers,
  its body cancelled after them, so a body that trickles or an event
  stream without end holds neither a connection nor the client; closing
  a client does the same to its requests and its listen stream, and
  drops what the server still sends. A stdio server that does not read
  its stdin is ended when its client closes, and the clients close
  together, so one server that does not answer holds up no other. See
  "MCP servers over stdio".
- **MCP tool calls and timeouts:** a tool call is one `tools/call`
  request, bound by `spring.ai.mcp.client.request-timeout` (20 seconds);
  the server's progress notifications do not extend it, so tools that
  take longer need it raised (`request-timeout: 2m`), and a 2026-07-28
  connection may bound the whole call with `modern.call-timeout`. A call
  that runs out reaches the model as `TimeoutException ...: The MCP
  server at http://localhost:8080/mcp did not answer tools/call` (stdio:
  `The MCP server 'npx' did not answer tools/call`). A result with no
  `content` but `structuredContent` reaches the model as that structured
  content in a text block, the form MCP asks servers to send it in as
  well.
- **Tests:** `MockChatModel` (`package:spring_boot_starter_ai/testing.dart`).

## MCP servers over stdio

A stdio connection starts its server as a process. The process gets only
`HOME`, `LOGNAME`, `PATH`, `SHELL`, `TERM`, `TMPDIR` and `USER` of the
application's environment (on Windows `APPDATA`, `COMSPEC`, `HOMEDRIVE`,
`HOMEPATH`, `LOCALAPPDATA`, `PATH`, `PATHEXT`, `PROCESSOR_ARCHITECTURE`,
`PROGRAMFILES`, `SYSTEMDRIVE`, `SYSTEMROOT`, `TEMP`, `USERNAME`,
`USERPROFILE`), as with the MCP SDKs for TypeScript and Python, and the
connection's `env` over them: the application's API keys stay its own.
What a server needs beyond them goes in its `env`: the display of a
server that opens windows (`DISPLAY`, `WAYLAND_DISPLAY`), a proxy
(`HTTPS_PROXY`, `HTTP_PROXY`, `NO_PROXY`), the certificates of a
company's TLS inspection (`NODE_EXTRA_CA_CERTS`, `SSL_CERT_FILE`,
`REQUESTS_CA_BUNDLE`). `inherit-environment: true` passes all of it. On
Windows `npx` is a `.cmd` script a process is not started from directly:
run it through `cmd.exe /c`, as Spring AI's documentation says.

```yaml
spring:
  ai:
    mcp:
      client:
        enabled: true
        max-message-size: 16777216   # bytes: 16 MB, the default
        stdio:
          inherit-environment: false # the default
          connections:
            library:
              command: npx           # on Windows: cmd.exe
              # on Windows: [/c, npx, -y, '@modelcontextprotocol/server-filesystem', 'C:\library']
              args: [-y, '@modelcontextprotocol/server-filesystem', /srv/library]
              env:
                LIBRARY_READ_ONLY: 'true'
                HTTPS_PROXY: http://proxy.internal:3128 # what it needs beyond the few it gets
```

The same in code:

```dart
final library = McpClient(
  'library',
  McpStdioClientTransport(
    Platform.isWindows ? 'cmd.exe' : 'npx',
    arguments: [
      if (Platform.isWindows) ...['/c', 'npx'],
      '-y',
      '@modelcontextprotocol/server-filesystem',
      if (Platform.isWindows) r'C:\library' else '/srv/library',
    ],
    environment: const {'LIBRARY_READ_ONLY': 'true'},
    inheritEnvironment: false, // the default
    maxMessageSize: 16 * 1024 * 1024, // the default
  ),
  clientInfo: const McpImplementation(name: 'library-app', version: '1.0.0'),
);
await library.initialize();
```

## What the MCP HTTP server lets one client hold

```yaml
spring:
  ai:
    mcp:
      server:
        enabled: true
        max-sessions: 1000
        max-sessions-per-client: 100     # then 429
        max-resource-subscriptions: 100  # a session's, a listen stream's
        expose-tools-requiring-confirmation: false
        streamable-http:
          max-streams-per-session: 2     # GET streams, then 409
        modern:
          max-listen-streams-per-client: 16  # then 429
```

The same in code, for a server of your own:

```dart
final server = McpServer(
  const McpImplementation(name: 'library', version: '1.0.0'),
  tools: [
    for (final tool in tools)
      if (!tool.metadata.requiresConfirmation)
        McpToolUtils.toToolSpecification(tool),
  ],
  maxResourceSubscriptions: 100,
  toolExecutionExceptionProcessor:
      const DefaultToolExecutionExceptionProcessor(),
);
final transport = McpHttpServerTransport(
  server,
  maxSessionsPerClient: 100,
  maxStreamsPerSession: 2,
  maxListenStreamsPerClient: 16,
);
```

A client is its address (`ServerHttpRequest.remoteAddress`): behind a
proxy that does not pass it on, every client has the proxy's.

## MCP servers and Spring Security

With `spring_boot_starter_security`, the MCP endpoint is a web endpoint
like any other. The security chain authenticates each request before
the transport sees it, with HTTP Basic, a session or a bearer token.
Method security applies to MCP methods, because the server calls them
through the bean's proxy:

```dart
@Configuration()
class McpSecurity {
  @Bean()
  SecurityFilterChain mcp(HttpSecurity http) => http
      .authorizeHttpRequests(
        (auth) => auth
            .requestMatchers('/mcp')
            .hasRole('AGENT')
            .anyRequest()
            .authenticated(),
      )
      .sessionManagement(
        (session) =>
            session.sessionCreationPolicy(SessionCreationPolicy.stateless),
      )
      .csrf((csrf) => csrf.disable())
      .oauth2ResourceServer((server) => server.jwt())
      .build();
}

@Component()
class CatalogMcp {
  @McpTool(description: 'Remove a book')
  @PreAuthorize("hasRole('ADMIN')")
  String removeBook(String isbn) => 'removed $isbn';

  @McpTool(description: "A user's shelf")
  @PreAuthorize('#owner == authentication.name')
  String shelf(String owner) => 'shelf of $owner';

  @McpResource(uri: 'catalog://audit', description: 'The audit log')
  @RolesAllowed(['AUDITOR'])
  String audit() => 'audit log';
}
```

A specification written in code is plain code: it calls a secured bean,
and the bean's rule applies there too, or it reads the user from
`SecurityContextHolder.getContext().authentication`:

```dart
@Bean()
McpToolSpecification removeBook(CatalogService catalog) => McpToolSpecification(
  const McpToolDefinition(
    name: 'remove_book',
    inputSchema: {
      'type': 'object',
      'properties': {
        'isbn': {'type': 'string'},
      },
      'required': ['isbn'],
    },
  ),
  // CatalogService.remove has @PreAuthorize("hasRole('ADMIN')").
  (context, arguments) =>
      McpCallToolResult.text(catalog.remove(arguments['isbn']! as String)),
);
```

What a client gets:

- **Its own user.** Each call meets the user of its own request, in
  every protocol (`streamable`, `stateless`, `modern`).
- **A denied tool call** is a tool result with `isError: true` and the
  text `Access Denied`; the `ToolExecutionExceptionProcessor` decides, as
  for any failure of a tool.
- **A denied resource read or prompt** is the JSON-RPC error `-32603`
  `Internal error`. Neither answer names the rule that failed.
- **The lists** (`tools/list`, `resources/list`, `prompts/list`) show
  every method, including those the user may not call, as Spring AI's
  server does. When the list itself is private, put the whole endpoint
  behind a URL rule (`requestMatchers('/mcp').hasRole(...)`).
- **Its own session.** A Streamable HTTP session belongs to the user who
  opened it: another user's request with its `Mcp-Session-Id` is `404`,
  as is a request without a user. A request with a user is also `404`
  for a session opened without one.
- **Nothing on stdio.** There is no request and nobody is signed in, so
  a secured method is always denied
  (`AuthenticationCredentialsNotFoundException`, a tool error).

The security starter's `test/mcp_security_test.dart` tests all of this.

## MCP multi round-trip requests

A 2026-07-28 request has no session to ask the client in. A tool's,
resource's or prompt's handler that needs input returns an
`McpInputRequiredResult` (MCP's `InputRequiredResult`, SEP-2322): its
input requests (an elicitation; sampling and roots, deprecated in that
revision) and a state. The server checks the requests against the
capabilities the client declared (`-32021` naming the missing ones),
seals the state, and answers `input_required`; the client fulfils the
requests with its handlers (`@McpElicitation`, `@McpSampling`, its
roots), asks again with the answers and the state as it came, and the
handler finds both in its `McpRequestContext` (`elicitResult`,
`createMessageResult`, `listRootsResult`, `requestState`). In a session
of an earlier revision the server fulfils the result itself, asking the
client, so one handler serves every revision.

Declarative, an `@McpTool` method:

```dart
@McpTool(description: 'Book a reading room')
McpCallToolOutcome bookRoom(McpRequestContext context, int seats) {
  final confirmation = context.elicitResult('confirm');
  if (confirmation == null) {
    return McpInputRequiredResult.elicit(
      'confirm',
      McpElicitRequest(
        'Book a reading room for $seats?',
        requestedSchema: const {
          'type': 'object',
          'properties': {'ok': {'type': 'boolean'}},
        },
      ),
      requestState: 'seats=$seats',
    );
  }
  final booked =
      confirmation.action == McpElicitAction.accept &&
      confirmation.content?['ok'] == true;
  return McpCallToolResult.text(booked ? 'Booked' : 'Not booked');
}
```

```yaml
spring.ai.mcp.server.modern:
  request-state-secret: ${MCP_REQUEST_STATE_SECRET}  # 32 bytes or more
  request-state-ttl: 10m                             # the default
```

Programmatic, a server of your own:

```dart
final server = McpServer(
  const McpImplementation(name: 'library', version: '1.0.0'),
  tools: [
    McpToolSpecification(
      const McpToolDefinition(name: 'book_room', inputSchema: {'type': 'object'}),
      (context, arguments) => context.elicitResult('confirm') == null
          ? McpInputRequiredResult.elicit(
              'confirm',
              const McpElicitRequest('Book a reading room?'),
            )
          : McpCallToolResult.text('Booked'),
    ),
  ],
  requestStateCodec: McpHmacRequestStateCodec.ofSecret(secret),
);
```

The state is signed (HMAC-SHA-256), not hidden: keep secrets out of it,
or give an `McpRequestStateCodec` bean that encrypts. It is bound to the
request's method, its tool, resource or prompt, a digest of its
arguments, the transport's principal and an expiry; a retry whose state
does not open is refused (`-32602`). It bounds a replay, it does not
make a state single-use. Without `request-state-secret` each process has
a random key (a warning the first time it seals), the same in every
isolate of the web server's pool (`server.isolates.count`): a retry must
reach the process that sealed its state, so instances behind a load
balancer share the secret. On a cloud platform (`CloudPlatform`:
Kubernetes, Cloud Foundry, Heroku...), where an application usually runs
as replicas, the `modern` server without the secret warns when it
starts. With a pool, the sessions of the earlier
revisions (`protocol: streamable`) and the `subscriptions/listen` streams
are kept in the isolate that has them, and the pool's warning names them:
another isolate does not know a session, and a notification raised in
one isolate reaches its own streams only. A retry's read is marked not to be kept (`ttlMs: 0`,
`private`). A client asks again at most 10 times
(`McpClient.maxInputRounds`), each round within `request-timeout`; an
input request it has no handler for fails the call.

## MCP client scopes

A 2026-07-28 connection has no session, so a client stands for one
caller. `client-scope` says how many clients serve its requests:

```yaml
spring.ai.mcp.client.streamable-http.connections:
  weather:
    url: https://weather.example
    protocol: modern
    client-scope: per-request   # the default; shared; custom
```

- `per-request`: a new client each time the tools are resolved, which a
  `ChatClient` does once for each request (give it `mcpToolCallbacks`,
  not the callbacks it returned once); the `McpClientCustomizer` beans
  run for each, in the request's zone, and the request's tool calls go
  through it. A `private` tool listing is never kept.
- `shared`: one client for every request, which keeps the server's
  listing as long as its `ttlMs` says, a `private` one too. For a server
  called under one identity.
- `custom`: an `McpModernClientScope` bean picks the client of each
  request, one it keeps or a new one of the factory it gets (the startup
  fails without the bean):

```dart
@Bean()
McpModernClientScope perUser(CurrentUser user) {
  final clients = <String, McpClient>{};
  return McpModernClientScope.of(
    (connection, clientFactory) =>
        clients.putIfAbsent('${connection.name}/${user.name}', clientFactory),
  );
}
```

A listing the server marks `public` with a `ttlMs` is kept for every
request of the connection; a `ttlMs` of zero is listed for each request.
A connection that listens drops what it keeps when the server says its
tools changed. Programmatic: `McpModernToolCallbackProvider` of
`McpModernConnection(client, newClient: ..., scope: ...)` or
`McpModernConnection.shared(client)`, and `resolveToolCallbacks()`.

## Sessions and thinking

Anthropic binds each thinking block to everything before it (the system
prompt, the tools, the earlier messages): a block sent back after that
changed is refused with a 400 (Claude Fable 5.2, Mythos 5.1 and 5.2;
possibly the other models with preserved thinking). A session's
compaction replaces or leaves out what came before the turns it keeps,
and a window (`EventFilter.lastN`) that cuts older events does the same
on every request. So the memory advisor marks those messages
(`AssistantMessage.historyChanged`) and Anthropic's request leaves their
thinking out, as Anthropic's documentation asks; the messages written
after a compaction keep theirs (the oldest blocks are left out, never
one between two kept). The log keeps every message as it was. Compact
rarely, in large steps; a sliding window drops the history's thinking
on every request.

## OpenAI connection details

Declarative, the properties:

```yaml
spring.ai.openai:
  base-url: https://gateway.example/openai/v1
  api-key: ${OPENAI_API_KEY}
```

Programmatic, a bean read before them (a model's own `base-url` and
`api-key` still win; a `null` leaves it to the environment, a blank key
sends none):

```dart
@Bean()
OpenAiConnectionDetails openAiConnectionDetails(Gateway gateway) =>
    OpenAiConnectionDetails.of(
      baseUrl: gateway.openAiUrl,
      apiKey: gateway.openAiKey,
    );
```

## Anthropic's web search

Sent as `web_search_20260318`. From `web_search_20260209` on, the search
runs from code the model writes, which filters the results first
(dynamic filtering, `allowed_callers` defaulting to
`["code_execution_20260120"]`): a model without programmatic tool
calling (Claude Haiku 4.5) refuses that with a 400 that asks for
`["direct"]`, and dynamic filtering is not eligible for Zero Data
Retention. The Claude API, Claude Platform on AWS, Claude Models on
Google Cloud (Anthropic managed) and Microsoft Foundry hosted on
Anthropic take it; Claude Models on Google Cloud (Google managed) and
Microsoft Foundry hosted on Azure take only `web_search_20250305`, which
this starter does not send.

```yaml
spring.ai.anthropic.chat.web-search-tool:
  allowed-callers: [direct]
  max-uses: 3
```

```dart
const options = AnthropicChatOptions(
  webSearchTool: AnthropicWebSearchTool(allowedCallers: ['direct'], maxUses: 3),
);
```

## Live tests

`test/live/` runs against real services and is skipped unless its
variable is set. A local Ollama (`ollama serve`, with `qwen3:1.7b` and
`nomic-embed-text` pulled): a call, a stream, the tool loop,
`entity<T>()`, embeddings and retrieval, a session's memory.

```sh
OLLAMA_LIVE=1 dart test test/live/ollama_live_test.dart
```

Anthropic with a key of yours (a few cents a run, the smallest models): the
key in `x-api-key` and an OAuth token as a Bearer token, a call, a stream,
the tool loop with thinking, `entity<T>()` with the format instructions
and with Anthropic's structured output, a session whose window cuts its
history while the model thinks, the web search tool with and without
allowed callers.

```sh
ANTHROPIC_LIVE=1 ANTHROPIC_API_KEY=... dart test test/live/anthropic_live_test.dart
```

## Differs from Spring

- One starter for every provider; `spring.ai.model.chat` takes a list.
- `chat.model` is required, and so is every model that costs: the
  embedding, image, transcription, speech and decision models have no
  default (Spring AI's: `text-embedding-ada-002`, `gpt-image-1-mini`,
  `whisper-1`, `gpt-4o-mini-tts`, `gpt-6-luna`, Ollama's `d1-omni:600m`,
  System One's `jev-latest`).
  OpenAI's and Mistral AI's moderation keep Spring AI's
  `omni-moderation-latest` and `mistral-moderation-latest` (OpenAI's is
  free, Mistral AI has one), and the speech voice `alloy`.
- The MCP server is off unless `spring.ai.mcp.server.enabled: true`
  (Spring AI's starter serves as soon as it is a dependency), and only
  where a server can run: a browser build has none of its code, and its
  start fails if the property is `true` (a page listens on no port); every
  server is asynchronous (no `type`); no HTTP+SSE transport (deprecated);
  browser origins are refused unless `allowed-origins` names them, at
  most `max-sessions` (1000) sessions, each ending after
  `session-idle-timeout` (30 minutes) unused; a tool's `Error` (a bug)
  reaches the client as an internal error without its message, an
  `Exception` as the `ToolExecutionExceptionProcessor`'s message (Spring
  AI sends the exception's text); a tool that requires confirmation is
  not offered unless `expose-tools-requiring-confirmation: true`; a
  client (an address, an IPv6 `/64`) has at most `max-sessions-per-client`
  sessions, a session `max-streams-per-session` `GET` streams and
  `max-resource-subscriptions` subscriptions, a client
  `max-listen-streams-per-client` listen streams and all of them
  `max-listen-streams` (none of them in Spring AI). One server type
  answers every revision, so `requiredCapabilities` and a resource's
  cache hints apply to the 2026-07-28 requests and the others ignore
  them, without a warning, and an input-required result of a handler is
  fulfilled by the server itself in a session of an earlier revision
  (Spring AI's legacy servers have no such results); a stateless request
  of an earlier revision has nobody to ask. The default request-state
  codec binds the state to the transport's principal and to a digest of
  the request's arguments as well (Spring AI's auto-configured codec, to
  the method and the primitive only).
- The MCP client is off unless `spring.ai.mcp.client.enabled: true`; it
  is asynchronous (no `type`), without HTTP+SSE; a stdio server's process
  gets a few variables of the application's environment, not all of it
  (`stdio.inherit-environment`), and a message larger than
  `max-message-size` is not read (Spring AI reads any size); a list whose
  server repeats its cursor fails instead of being asked forever; a
  legacy server's tools are listed at startup and when they change (a
  getter cannot wait; a 2026-07-28 connection's are resolved for each
  request through `AsyncToolCallbackProvider.resolveToolCallbacks`,
  which `ChatClient` awaits), a server that does not answer, for any
  reason, is left out and tried again after
  `spring.ai.mcp.client.modern.unreachable-cool-down` (Spring AI throws
  a `401`, `403` or `404` to the caller). A 2026-07-28 client answers
  the sampling and roots input requests of a multi round-trip request
  too (Spring AI 2.1's modern client has elicitation only), each round
  within `request-timeout` (Spring AI's leaves the round after an
  accepted URL elicitation untimed); there is no
  `McpHttpAuthorizationErrorHandler`, `SyncModernMcpToolCallCustomizer`
  or `transportContextProvider`: a client customizer reads the caller
  when a `per-request` client is made, in the request's zone.
- A provider's key from the environment (`OPENAI_API_KEY`,
  `MICROSOFT_FOUNDRY_API_KEY`, `GITHUB_TOKEN`, `ANTHROPIC_API_KEY`,
  `ANTHROPIC_AUTH_TOKEN`) goes only to that provider's own host over
  `https` (`api.openai.com`; `*.openai.azure.com` and
  `*.cognitiveservices.azure.com`; `models.github.ai`;
  `api.anthropic.com`); another base URL (a proxy, Groq, a server of a
  test) gets the key of its `api-key` property only, such as
  `api-key: ${ANTHROPIC_API_KEY}`. Spring AI sends the environment's
  key to any base URL, and an `OPENAI_API_KEY` to Microsoft Foundry too.
  A deliberate difference: secure defaults.
- The tool loop has a ceiling with `on-limit-exceeded:
  return-error-response`: a model that calls a tool again over a limit
  it was told of ends the loop with a `ToolCallLimitExceededException`'s
  answer (Spring AI asks such a model forever). The calls of an answer
  cut at the token limit are not run (Spring AI runs them, the last one
  with half its arguments).
- Every model retries with `spring.ai.retry.*` (Spring AI's OpenAI models
  rely on the SDK's retries, and Ollama's decision model on the System One
  client's); System One's own model has `spring.ai.systemone.retry.*`, as
  in Spring AI, without waiting for a rate limit's `Retry-After`.
- Without a chat model the application starts (embeddings, an MCP server
  alone); a `ChatClientBuilder` injected then fails naming
  `spring.ai.model.chat`.
- Dart has no overloads: `user(text, params:, media:)` instead of a
  `Consumer<UserSpec>`, `promptOf(prompt)` for `prompt(Prompt)`, and
  `systemResource` / `userResource` for `system(Resource)` /
  `user(Resource)`; a resource's text is read when the request first
  runs (reading is asynchronous), and a template of a resource comes
  from `PromptTemplate.fromResource` (a `Future`).
- The converters' text cleaner is also `MapOutputConverter`'s and
  `ListOutputConverter`'s, and `validateSchema` checks the cleaned
  answer; a tool result's files are sent by Anthropic, OpenAI's Responses
  API and Gemini (Spring AI 2.1 sends every tool result as text). The
  arguments an augmented tool adds are an `@Introspected` class's
  properties, described with `@JsonPropertyDescription` (`@ToolParam` is
  for `@Tool` methods). `LuceneToolIndex` is written in Dart, without
  Lucene: the same words and BM25 scores, lengths exact where Lucene
  rounds them.
- `Advisor` is Spring AI's: the core's AOP `Advisor` is not exported by
  this library (import `spring_boot_dart` with a prefix when you need
  both).
- No tokenizer unless one is named: `TokenTextSplitter` and
  `TokenCountBatchingStrategy` take a `Tokenizer` or a
  `TokenCountEstimator` (`TokenEncoding.cl100kBase` is Spring AI's
  default), and `spring.ai.tokenizer.encoding` (not in Spring AI) makes
  the beans; the session compaction's estimator is `cl100k_base`, as in
  Spring AI, its data in the build only when no estimator is given; a vector store without a strategy asks for 64 documents at a
  time. A special token's text (`<|endoftext|>`) is read as text, where
  jtokkit throws.
- `MarkdownDocumentReader` joins paragraphs with a space (Spring AI glues
  them); `JsonReader` writes an object without the keys asked for as its
  JSON (Spring AI writes Java's map text).
- Google GenAI's chat model is on the Interactions API (Spring AI 2.1
  uses `generateContent` through Google's SDK); temperature, top-k and
  top-p are not sent, and Spring AI's `thinking-budget`,
  `candidate-count`, cached contents (`cached-content-name`,
  `use-cached-content`, `auto-cache-*`, the `GoogleGenAiCachedContentService`)
  and `include-server-side-tool-invocations` have no counterpart there
  (no explicit context caching; the server-side steps always come). The
  image, transcription and speech models need their `model` (Spring AI
  defaults to `gemini-2.5-flash-image`, `gemini-3.5-transcribe` and
  `gemini-2.5-flash-tts`).
- Anthropic's web search goes as `web_search_20260318` with
  `allowed-callers` (Spring AI 2.1: `web_search_20260209`, without
  `allowed_callers`); Agent Skills go without `anthropic-beta` (Spring AI
  2.1 adds `skills-2025-10-02`, `code-execution-2025-08-25` and
  `files-api-2025-04-14`); the thinking of a message whose history a
  session changed is left out. An `OpenAiConnectionDetails` bean is read
  when the application defines one, else the properties (Spring AI 2.1
  registers a bean backed by them).
- Sessions are in the build with `spring.ai.session.enabled: true` (Spring
  adds the module as a dependency); a session's methods return `Future`s.
- The deprecated `ChatMemory` and its advisors are not ported: sessions
  replace them.
