# Spring AI

Spring AI for Dart: the API of **Spring AI 2.1.0** (GA 20 November 2026,
on Spring Boot 4.2), checked against its reference documentation and
upgrade notes on 28 November 2026. Nothing of the 1.x API is ported: not
the per-model tool loop, not `ChatMemory`, not the `.options` segment of
the property keys, not MCP over SSE.

One starter, `spring_boot_starter_ai`, pure Dart: the VM, AOT executables,
Flutter and the web, part of the 1.0 scope ([release_1_0.md](release_1_0.md)).
The Flutter tools built on it (A2UI generative UI) are another starter,
[spring_boot_starter_flutter_ai.md](spring_boot_starter_flutter_ai.md).
Both were experimental (the owner, 29 November 2026): not published and
out of CI until tested against the real services. Released with the
family's next version (the owner, 30 November 2026), in CI, their READMEs
saying they are tested live on Ollama only, so far; the other providers
are still to be tested against their real services. MCP:
[spring_ai_mcp.md](spring_ai_mcp.md).

## Decisions (the owner, 28 November 2026)

- **Everything of Spring AI 2.1**, except the vector store
  implementations: 1.0 has the vector store API, the whole RAG pipeline
  and an in-memory store, not PGvector, Qdrant or SQLite (after 1.0).
- **One starter for every provider**, each provider an `@HttpExchange`
  interface of the starter on its own HTTP service group. No vendor SDK.
  Spring AI has a starter per provider; here the build switch does what
  the class path does there (below).
- **Providers:** Anthropic, OpenAI (Chat Completions and Responses, and
  every server compatible with them: Groq, vLLM, LM Studio, NVIDIA,
  Perplexity), Google GenAI on the **Interactions
  API only**, Ollama, Mistral AI, DeepSeek. Later: Bedrock Converse (its
  own SigV4 signing).
- **`chat.model` is required** for every provider: no default model; a
  missing one fails the start naming the key. Differs from Spring, whose
  defaults are partly stale (`gemini-2.5-flash` routes elsewhere from
  1 December 2026).
- **`spring.ai.model.chat` (and `.embedding`, `.image`, …) also takes a
  list**: `[anthropic, openai, ollama]`. One value and `none` behave as in
  Spring. Differs from Spring, where several providers come from several
  starters.
- **No platform is refused for security**: an admin app may hold its keys.
  A key set in a client build (Flutter, the browser) logs one warning per
  key at start, as the Supabase starter does (`supabase_startup.dart`).
  Only what cannot work is left out per platform (`ModulePlatform`).
- **Several providers live side by side**: the application picks its main
  model with `@Primary` / `@Qualifier`, as in Spring. No fallback chain of
  ours.
- **Local models are the application's adapters**: no on-device engine is
  a dependency of ours (Apple Intelligence, Gemini Nano, Gemma files and
  the like plug in as the app's own `ChatModel` beans, below).
- **Own BPE tokenizer** (`cl100k_base`, `o200k_base`) for
  `TokenTextSplitter` and the batching, behind a build switch (its tables
  are megabytes).
- **No PDF reader of ours**: `DocumentReader` is the extension point; the
  docs show one over a PDF package.

## Package, build and platforms

- Depends on `spring_boot_dart`, `spring_web_dart`,
  `spring_boot_starter_restclient` and `spring_boot_starter_data` (for
  `JdbcSessionRepository` only; no driver, the app adds it).
- **A module per provider**, each with an `AutoConfigurationBuild.named`
  on `spring.ai.model.chat` / `.embedding` / … (`whenMissing: never`): a
  provider the configuration does not name is no code at all in the build,
  its DTOs and their JSON included. Checked by a test that builds an app
  with `chat: anthropic` and finds no OpenAI or Gemini class in the
  compiled JavaScript and AOT snapshot.
- **The generator's `ai` part**: the JSON schemas and call stubs of
  `@Tool` methods, the `@Mcp*` registrations, and the misuse errors
  (`@Tool` on a non-bean or a private method, a parameter type JSON cannot
  carry, two tools of one name, …). `entity<T>()` needs no generation: the
  schema comes from `JsonSchemaGenerator` over `T`'s introspection, the
  value from the `ObjectMapper`.
- `ModulePlatform` only for what cannot run: MCP over stdio (no processes
  on phones and in the browser), PostgreSQL-backed sessions in the
  browser (no sockets).

## 1. Chat models

- `ChatModel` (`call(Prompt)`) and `StreamingChatModel` (`stream`); a
  `ChatModel` runs no tools (2.x): it returns the tool calls.
- **Messages of ordered parts**: `SystemMessage`, `UserMessage`,
  `AssistantMessage`, `ToolResponseMessage`; parts `TextPart`,
  `ReasoningPart`, `ToolCallPart` (partial while streaming:
  `StreamingParts.isPartial`), `ToolResultPart`, `MediaPart`,
  `UnknownPart`; `OpaquePayload` for provider data that must be sent back
  unchanged (Anthropic's thinking signatures, Gemini's thought
  signatures). Reasoning through `getReasoning()`.
- **Options are immutable**: `ChatOptions` (model, maxTokens,
  temperature, topP, topK, stopSequences, frequency and presence
  penalties) and each provider's, changed with `mutate()`. A `Prompt`'s
  options replace the defaults; `ChatClient` options are a delta.
- `ChatResponse`, `Generation`, `ChatGenerationMetadata`,
  `FinishReasonCategory` (`COMPLETED`, `TRUNCATED`, `TOOL_CALL`,
  `FILTERED`, `OTHER`, `UNSPECIFIED`), `Usage` with cache read and write
  tokens, `UsageAccumulator` across a tool loop.
- `PromptTemplate`, `SystemPromptTemplate`, `TemplateRenderer` (`{name}`
  by default), `NoOpTemplateRenderer`. The full StringTemplate syntax is
  not ported: Spring's own templates only substitute.

## 2. ChatClient

- `ChatClientBuilder` bean (prototype), `ChatClientBuilderCustomizer`,
  `ChatClientBuilderConfigurer` (a builder for another model with the
  same customizers, observations and tool-calling advisor; a bare
  `ChatClient.builder(model)` has none of them, as Spring warns).
- `prompt()`, `prompt(Prompt)`, `prompt(String)`; `system`, `user`
  (text, params, metadata, media), `messages`, `tools(Object…)` (`@Tool`
  beans, `ToolCallback`s, providers, mixed), `toolContext`, `advisors`,
  `options(ChatOptions.Builder)`, `templateRenderer`; `mutate()`.
- `call()`: `content()`, `chatResponse()`, `chatClientResponse()`,
  `entity<T>()` with `validateSchema()` and `useProviderStructuredOutput()`,
  `responseEntity<T>()`. `stream()`: `content()`, `chatResponse()`,
  `chatClientResponse()`; no entity on a stream, as in Spring.
- `ContentFilteredException`, `GuardrailRefusalException`.
- Several models and no `@Primary`: the automatic builder fails the start
  naming every `ChatModel` bean and the two ways out.

## 3. Advisors

- `CallAdvisor`, `StreamAdvisor`, `BaseAdvisor` (`before` / `after`),
  `CallAdvisorChain.copy(this)` for recursive advisors, `ChatClientRequest`
  and `ChatClientResponse` with the shared context, order by `getOrder()`.
- Built in: `ToolCallingAdvisor` (registered by the client, order
  `HIGHEST_PRECEDENCE + 300`, `spring.ai.chat.client.tool-calling.*`),
  `ToolSearchToolCallingAdvisor` (regex, vector, Lucene as BM25 in Dart,
  decision indexes), `StructuredOutputValidationAdvisor`, `SafeGuardAdvisor` with
  `GuardrailRefusal`, `SimpleLoggerAdvisor`, `ReReadingAdvisor`,
  `SemanticCacheAdvisor` (requires a `SemanticCacheScopeResolver`), the
  RAG advisors (8), the session advisors (7), `VectorStoreChatMemoryAdvisor`.

## 4. Tools

- `@Tool(name, description, returnDirect, requiresConfirmation,
  resultConverter)`, `@ToolParam(description, required)`: the generator
  writes the schema from the method (types, nullability, `@ToolParam`,
  the validation constraints) and the call, no reflection. A tool method
  may return a `Future` (Spring forbids it; Dart awaits).
- `ToolCallback`, `ToolDefinition`, `ToolMetadata`, `MethodToolCallback`,
  `FunctionToolCallback`, `ToolCallbackProvider`,
  `AugmentedToolCallbackProvider`, `ToolCallbackResolver`
  (`StaticToolCallbackResolver`; the fallback to tools not on the request
  off, `spring.ai.tools.resolution.fallback.enabled`).
- `ToolContext` (never sent to the model), `returnDirect`,
  `ToolCallingManager` with the limits of 2.0.1 (40 per tool, 150 per
  turn, `THROW` or `RETURN_ERROR_RESPONSE`, `spring.ai.tools.limits.*`),
  `ToolExecutionExceptionProcessor`
  (`spring.ai.tools.throw-exception-on-error: false`),
  `ToolCallResultConverter`, confirmation (`ToolCallDecision`,
  `ToolCallConfirmationPolicy`, `ToolCallConfirmationRequiredException`).
- `ToolCallTextParser` for adapters whose engine writes tool calls as text
  (JSON by default, another format as a bean).

## 5. Structured output

- `StructuredOutputConverter` (`getFormat`, `getJsonSchema`),
  `BeanOutputConverter<T>` (draft 2020-12 from the introspection),
  `MapOutputConverter`, `ListOutputConverter`.
- `validateSchema()`: an answer that breaks the schema goes back to the
  model with the violations, 3 attempts
  (`StructuredOutputValidationAdvisor`); not on refusals and filtered
  answers.
- The provider's own JSON mode through `StructuredOutputChatOptions`, off
  by default (`useProviderStructuredOutput()` or
  `AdvisorParams.ENABLE_NATIVE_STRUCTURED_OUTPUT`).

## 6. Sessions (2.1's replacement of the deprecated ChatMemory)

`SessionService`, `SessionRepository` (`InMemorySessionRepository`,
`JdbcSessionRepository` over the data starter: PostgreSQL on a server,
SQLite on a device), `SessionAdvisors` (`SessionMemoryAdvisor`,
`SessionTurnAdvisor`, `SessionAdvisors.session(id)`), compaction
(`TurnCountTrigger`, `WindowCompactionStrategy`), `SessionRecallTools`,
`MemoryAdvisor.CONVERSATION_ID`. The 2.1 session pages are read whole
before it is built (they were not on 28 November).

## 7. Embeddings, vector stores, RAG, ETL

- `EmbeddingModel` (`embed`, `embedAll`, `dimensions`), `Document`,
  `BatchingStrategy`, `TokenCountBatchingStrategy`.
- `VectorStore`, `VectorStoreRetriever`, `SearchRequest`, `upsert` with
  precomputed vectors (2.1), `Filter.Expression`,
  `FilterExpressionTextParser`, `FilterExpressionBuilder`, a converter base
  that writes parameterized SQL (never concatenated); a base class for an
  application's own store (batching, observations), `SimpleVectorStore`,
  and **contract tests** an application runs on its own store.
- `QuestionAnswerAdvisor`, `RetrievalAugmentationAdvisor`, `Query`
  (`RagQuery`: the data starter has `@Query`), `RewriteQueryTransformer`,
  `CompressionQueryTransformer`, `TranslationQueryTransformer`,
  `MultiQueryExpander`, `VectorStoreDocumentRetriever`, `ConcatenationDocumentJoiner`,
  `DocumentPostProcessor`, `ContextualQueryAugmenter`
  (`allowEmptyContext: false`).
- `DocumentReader` (`TextReader`, `JsonReader`, `MarkdownDocumentReader`,
  an HTML reader on `package:html`), `TokenTextSplitter`,
  `ContentFormatTransformer`, `KeywordMetadataEnricher`,
  `SummaryMetadataEnricher`, `FileDocumentWriter`.

## 8. Other models

`ImageModel`, `TranscriptionModel` (streaming), `TextToSpeechModel`,
`ModerationModel`, `DecisionModel` (`YesNoQuestion`, `ScoreQuestion`;
`DecisionDocumentReranker`, `DecisionDocumentFilter`, `DecisionToolIndex`),
`Evaluator`, `RelevancyEvaluator`, `FactCheckingEvaluator`.

**Planned after 0.12.0 (the owner, 11 December 2026): OpenAI speech over the
Realtime API.** OpenAI's deprecations page (checked on 10 December 2026)
shuts down every model of `/v1/audio/speech` (`tts-1`, `tts-1-hd`,
`gpt-4o-mini-tts`) on 6 January 2027, after which
`OpenAiAudioSpeechModel` has nothing to call; Google GenAI's speech keeps
working. OpenAI's voice output stays only in the Realtime API (the
`gpt-realtime-*` models, a WebSocket session in which the model speaks), so
a `TextToSpeechModel` on it (one session per call, the audio collected,
streaming through `stream`) keeps OpenAI speech alive. Check the
deprecations page again before starting; the docs already carry the
warning.

## 9. Providers

Each: an `@HttpExchange` interface, its DTOs (`@JsonNaming`, unknown
fields ignored, unknown blocks kept as `UnknownPart` and sent back), the
mapping to and from `Prompt`, the stream decoder, options, properties as
Spring AI 2.1 names them (`spring.ai.<provider>.*`, no `.options`), its
group with the key as a sensitive header and its host contributed to the
allowed addresses. Wire formats checked against the vendors' docs on
28 November 2026; each is read again when its provider is built.

- **Anthropic** (`/v1/messages`): the key in `x-api-key`; an OAuth access
  token of `ANTHROPIC_AUTH_TOKEN` (no key set) in `Authorization: Bearer`
  with `anthropic-beta: oauth-2025-04-20`; `anthropic-version:
  2026-10-21` (no `temperature`, `top_p`, `top_k`: a 400 on that
  version; dropped with a warning as in Spring), `output_config.format` /
  `effort`, thinking (`adaptive`, `enabled` with a budget, `display`),
  prompt caching (`cache-options.strategy`, TTL), citations, the web
  search tool (`web_search_20260318`, `allowed-callers`), Agent Skills
  without betas (out of beta since August 2026), service tier, inference
  geo; the SSE events `message_start` …
  `message_stop`; 429 / 529 with `retry-after` and `x-should-retry`.
- **OpenAI**: `OpenAiChatModel` (Chat Completions) and
  `OpenAiResponsesChatModel` (`spring.ai.openai.chat.api: responses`,
  `HostedTool`); reasoning effort, `max-completion-tokens`, response
  format, strict tools off by default (2.0.1), images, audio, embeddings,
  moderation, decision. A second compatible endpoint with `mutate()`.
  Groq through `base-url: https://api.groq.com/openai/v1`, tested on
  recorded answers.
- **Google GenAI on the Interactions API**: `POST /v1beta/interactions`
  (`x-goog-api-key`; no `Api-Revision`, which Google ignores since the
  legacy schema went on 8 June 2026 and a browser's preflight refuses),
  snake_case, steps and their SSE
  events; **`store: false` by default** (nothing kept on Google's servers
  unless asked); thinking level, response format, tools. Embeddings on
  `embedContent` / `batchEmbedContents`. Not possible yet: Vertex AI (the
  Interactions API is not there), explicit context caching, batch.
- **Ollama**: `/api/chat`, `/api/embed`, the pull strategy, `think`,
  `format` / output schema, decision.
- **Mistral AI**: chat, embeddings, moderation (2.0.1's categories).
- **DeepSeek**: chat with its reasoning content.

### When a provider's API changes (documented, every level tested)

1. Properties: `base-url`, a group default header
   (`spring.http.serviceclient.anthropic.default-header.anthropic-version`).
2. An interceptor on the group (`RestClientHttpServiceGroupConfigurer`).
3. A `@Primary` bean of the provider's interface that delegates to the
   generated one (`@Qualifier('anthropicApi')`) and fixes one method.
4. An own `ChatModel` bean: the starter's backs off
   (`@ConditionalOnMissingBean`).

Added fields are ignored and unknown blocks become `UnknownPart`, so most
changes break nothing.

## 10. Local models (the application's adapters)

Nothing of an on-device engine is a dependency of ours. What the starter
gives so that an adapter over any engine (OS models such as Apple
Intelligence or Gemini Nano, model files such as Gemma) is small:

- `LocalChatModel` base: `capabilities` (`ModelCapabilities`: context
  window, images, tools, JSON schema), `readiness` (available / preparing
  with progress / unavailable with the reason), `prepare(ProgressSink)` and
  `release()`, one generation at a time, `generate(Prompt)` as a stream.
- `StreamAggregatingChatModel` (`call` from `stream`), `SnapshotsToDeltas`
  for engines that stream whole snapshots, `BatchingEmbeddingModel`.
- The capabilities are used: an image sent to a model without vision, or
  tools to one that calls none, fails at once; A2UI picks the compact
  format and prunes the catalog for small windows. `jsonSchema` only
  describes the adapter: `entity<T>()` hands a schema to options that take
  one (`StructuredOutputChatOptions`, with `useProviderStructuredOutput()`)
  and puts the format in the prompt otherwise.
- Contract tests for an application's `ChatModel` and `EmbeddingModel`,
  and a docs section with two complete adapters (an OS model, a model
  file).
- Model files stay the engine library's business; an adapter hands it the
  asset name. `AssetResource.nativeLocation()` (Flutter starter, see
  [spring_boot_starter_flutter_ai.md](spring_boot_starter_flutter_ai.md))
  serves engines that only open a path.

## 11. Configuration

- `spring.ai.model.*` (list or one value or `none`), `spring.ai.retry.*`
  on core's retries, `spring.ai.chat.client.*`, `spring.ai.tools.*`,
  `spring.ai.<provider>.*` with `chat.model` required.
- The provider's host is an allowed address of the transport (closed by
  default) because the configuration names it.

## 12. Observability

Spring AI's names: `spring.ai.chat.client`, `spring.ai.advisor`,
`gen_ai.client.operation`, `spring.ai.tool` (`execute_tool`),
`db.vector.client.operation`; `gen_ai.client.token.usage` with
`gen_ai_token_type` in the actuator's metrics. The text of prompts,
completions, tool arguments and results is never logged or traced unless
switched on (`spring.ai.chat.observations.log-prompt`, …, all `false`).
An application's own `ChatModel` gets the same through a decorator.

## 13. Tests

`MockChatModel` and `MockEmbeddingModel` (scripted text, tool calls,
streams), recorded provider answers on `MockHttpTransport` (no network,
no keys), the contract tests above; both `springBootTest(...)` and the
`@SpringBootTest` class in the docs.

## 14. Documentation on the site

Written from this plan section by section, each with detailed examples in
both approaches (programmatic and declarative): chat models and
messages; `ChatClient`; advisors; tools; structured output; sessions;
embeddings, vector stores, RAG and ETL (with an own `VectorStore` and an
own PDF `DocumentReader`); other models; each provider; local models (two
adapters); several providers and picking the main one; when a provider's
API changes (the four levels); configuration and the build switches;
keys in client builds; observability; tests; MCP. "Differs from Spring"
notes wherever it does.

## Order of work

1. Spike: the starter's own `@HttpExchange` interfaces generated per
   provider module, and a build with one provider holding no code of the
   others (the size test above).
2. Core (1–3) and Anthropic, with the mocks.
3. Tools (the generator part) and structured output.
4. OpenAI (both models, Groq), Google GenAI, Ollama, Mistral, DeepSeek.
5. Sessions.
6. Embeddings, the vector store API, RAG, ETL, the tokenizer.
7. Images, audio, moderation, decision, evaluation.
8. MCP: the server, then the client ([spring_ai_mcp.md](spring_ai_mcp.md)).
9. Local-model support (10), observability, the key warnings, the docs.

## Status (29 November 2026, nothing committed)

Built and tested in `spring_boot_starter_ai` (359 tests): the core (1–3);
the providers Anthropic, OpenAI (Chat Completions, the Responses API in
its own module by `spring.ai.openai.chat.api`, Groq; embeddings, images,
transcription, speech, moderation, the Decisions API), Google GenAI on
the Interactions API (`v1`) with its embeddings, Ollama (NDJSON stream,
pulls only by `init.pull-model-strategy`) with embeddings and decisions
on System One (`/v1/systemone`), Mistral AI with embeddings and
moderation, DeepSeek; tools with the 2.1 confirmation design (a
paused reply, `ToolCallDecisions` run through
`ToolCallingManager.executeToolCalls`, `ToolCallConfirmationPolicy`,
`spring.ai.tools.*`), the tool loop's hooks, tool search; structured
output; sessions (`spring.ai.session.*`, in memory and on JDBC:
PostgreSQL, SQLite); embeddings, batching, the vector store API, RAG with
the decision post-processors, ETL; the tokenizer; decisions, evaluators,
the image / audio / moderation APIs; `LocalChatModel` and the model
contracts; `SafeGuardAdvisor`, `SimpleLoggerAdvisor`; `spring.ai.retry.*`
on every model; key warnings in client builds; Spring AI 2.1's
observations (content off, no cost without handlers).
`AssetResource.nativeLocation()` in the Flutter starter.

Next: the A2UI starter. Built since: the System One provider
(`spring.ai.systemone.*`), the MCP server and client
([spring_ai_mcp.md](spring_ai_mcp.md)); 403 tests.

Parity review against Spring AI 2.1.0's sources (29 November 2026, all
found fixed, 580+ tests): the MCP server keeps its clients' tools
(`expose-mcp-client-tools`), filters as Spring's grammar with a depth of
100 and its in-memory evaluation; OpenAI's Responses API on
`spring.ai.openai.responses.*` (always stateless with the encrypted
reasoning, hosted tools, tool choice), Chat Completions with every option,
files, audio, Microsoft Foundry and GitHub Models, rate limits; Anthropic's
prompt caching, citations, web search, skills, tool choice, rate limits;
Google GenAI's image, transcription and speech models, Search grounding;
Mistral OCR; the ChatClient's specs, advisor order, structured output by
the context, `StructuredOutputValidationAdvisor`, the tool loop's stream,
errors and results as Spring's; RAG modules; response text cleaners,
prompt templates, tool argument augmentation, tool results as parts,
the Lucene (BM25 in Dart) and decision tool indexes, ETL types; MCP
modern naming, `ToolContextToMcpMetaConverter`, properties, annotation
attributes, client handlers. Not portable: Google's explicit context
cache (the Interactions API has none), Azure credentials. The MCP modern
client scopes and multi round-trip requests came in 0.11.1 (an
`AsyncToolCallbackProvider` that `ChatClient` awaits for each request,
where Spring's getter blocks).

Decided (29 November 2026): the JDBC session repository stays in the
starter with the data starter (its module measured at 129 KB of an
Anthropic-only build of 1.8 MB, the AI starter's own 79 KB; the price of
the convenience); Mistral's `safe_prompt` stays off, as in Mistral and
Spring; no typed NDJSON stream in the framework for now (Ollama reads its
lines itself). Without a chat model the application starts (an
embeddings or MCP-only application); a `ChatClientBuilder` injected then
fails naming `spring.ai.model.chat`.

Not ported, on purpose: the deprecated `ChatMemory` and its advisors
(sessions replace them), the Redis semantic cache (Redis is after 1.0).

## Differs from Spring (to say in the docs)

One starter for all providers; `spring.ai.model.*` lists; `chat.model`
required; no tokenizer unless named (`spring.ai.tokenizer.encoding`, not
in Spring AI; a store batches 64 documents without a strategy); `@Tool` methods may return a `Future`; no StringTemplate
syntax; Gemini on the Interactions API only (no Vertex yet); key warnings
in client builds; local models through the application's adapters.

## Verified details (Spring AI 2.1 reference, 28 November 2026)

- **Sessions:** `DefaultSessionService.builder()` (`sessionRepository`,
  `defaultTimeToLive` 60 days, `allowSystemMessages` false); immutable
  `Session` (id, createdAt, expiresAt, metadata; `SessionAttributes`);
  `SessionEvent` (types open, `MESSAGE` and `COMPACTION` well known,
  synthetic events); `SessionRepository` (`findEvents`, `searchEvents`,
  `appendEvents` with an expected version, `saveIfAbsent`,
  `findByMetadata`, `delete`, `deleteExpiredSessions`);
  `InMemorySessionRepository`; `JdbcSessionRepository` (tables
  `AI_SESSION`, `AI_SESSION_INDEX`, `AI_SESSION_EVENT`; Spring has
  PostgreSQL, MySQL, SQL Server, H2 dialects; here PostgreSQL and SQLite
  through the data starter); properties `spring.ai.session.*`
  (`time-to-live` 60d, `allow-system-messages`, `repository.jdbc.*`).
  `SessionAdvisors.builder(service)` (`compaction(trigger, strategy)`,
  `asyncCompaction`, `sessionIdInToolContext`, `memory(...)`) builds
  `SessionTurnAdvisor` (`highestPrecedence + 200`, once per call, outside
  the tool loop) and `SessionMemoryAdvisor` (`highestPrecedence + 1000`,
  every model call, inside the loop); context key
  `chat_memory_conversation_id` (= `MemoryAdvisor.CONVERSATION_ID`).
  Compaction: `TurnCountTrigger(n)`, `TokenCountTrigger`,
  `CompositeCompactionTrigger.anyOf`, `WindowCompactionStrategy`
  (`lastEvents(20)` default, `lastTurns`, `tokenBudget`, a summarizer:
  `ChatModelSummarizer`, overlap 2). `SessionRecallTools`: the tool
  `conversation_search` (`query`, `match` any/all, `page`; page size 10,
  text 1000). `EventFilter`, `EventQuery`.
- **Tool call confirmation (2.1, the `v2.1.0` source and the reference
  page):** the check is in the `ToolCallingManager`; a reply with a call
  that needs confirmation runs nothing, the `ToolCallingAdvisor` returns
  it with the keys waiting under the response metadata
  `spring.ai.tool-calls-awaiting-decision`, the application runs the
  reply through `executeToolCalls(prompt, reply, decisions)` (a decision
  for every call; an allowed call needs the prompt's tool) and asks
  again with the results. Keys are the call's id, or `#` and its
  position. The limits' finish reason is `toolCallLimitExceeded`; the
  calls run before a limit are in `partialToolResponses`.
- **Tool search:** `ToolSearchToolCallingAdvisor` extends the tool loop;
  only the tool `toolSearchTool` is sent first, matches are added for the
  next round; indexes regex (default), vector, decision, Lucene (BM25 in
  Dart: scores of long texts differ a little);
  `spring.ai.chat.client.tool-search-advisor.*` (`enabled` false,
  `max-results`, eviction LRU 1000 sessions).
- **Decision:** `DecisionModel.call(DecisionPrompt)` with `YesNoQuestion`,
  `ChoiceQuestion`, `ScoreQuestion`; `DecisionResponse` (`getYesNo`,
  `getChoice`, `getScore`, refusals). OpenAI's is a separate Decisions
  API (`spring.ai.openai.decision.*`), Ollama's `/v1/systemone`.
  `DecisionDocumentReranker` (`decision.rerank.score`),
  `DecisionDocumentFilter` (four questions, its policy thresholds).
- **RAG:** `MultiQueryExpander` includes the original query by default;
  `ContextualQueryAugmenter.allowEmptyContext` false. Every default
  template checked word for word against the `v2.1.0` source (`gh api`).
- **ETL (the `v2.1.0` source):** `MarkdownDocumentReader` makes a fenced
  code block a document of its own (`category` `code_block`, `lang`)
  unless `includeCodeBlock`, a quote one (`blockquote`) unless
  `includeBlockquote`, keeps inline code (`code_inline`), titles by the
  heading (`title`, `header_N`); `TextSplitter` adds
  `parent_document_id`, `chunk_index`, `total_chunks` and keeps the
  score; `TokenTextSplitter` has `chunkOverlap` (0) and
  `punctuationMarks`; `Document` has a `ContentFormatter`
  (`DefaultContentFormatter`: `{key}: {value}` lines, an empty line, the
  text; excluded embed and inference keys); the enrichers take a
  `ChatModel`; `SummaryMetadataEnricher` adds only the summary types
  given; `EmbeddingModel.getEmbeddingContent` is the text by default;
  stores batch with `TokenCountBatchingStrategy` (8191 tokens, 10 %
  reserve, `MetadataMode.NONE`).
- **Tokenizer:** tiktoken's patterns and files (SHA-256 checked); the
  tokens match jtokkit's reference files for both encodings; a hand
  scanner instead of a `RegExp` (about 25 MB/s compiled, a `RegExp` 1 MB/s);
  only a named encoding is in a build (checked on an AOT binary).

## Checks before building

- `@AssertTrue` on a computed getter: the validator and the introspection
  must see it (the A2UI components use it).
- The parts of the upgrade notes and reference pages not read verbatim on
  28 November (sessions, tool search, Anthropic migration, the Interactions
  streaming deltas) are read before their sections are built.
