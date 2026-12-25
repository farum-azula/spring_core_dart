## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- **Breaking:** `A2uiAgent` and the formats a model writes its surfaces in (`InferenceFormatFactory`, `ExpressFormatFactory`, `DirectJsonFormatFactory`, `CatalogConfig`) moved from `package:spring_boot_starter_ai/a2ui.dart` to a library of their own: add `import 'package:spring_boot_starter_ai/a2ui_agent.dart';`. The rest of A2UI (the catalog's schema, the actions, the functions, the messages, the agent's client, the properties) stays in `a2ui.dart`, which has nothing of `a2ui_agent` and `antlr4` behind it any more, so a package over it is one for WebAssembly on pub.dev.
- **Added:** `A2uiAgent.formatFor(capabilities)`: the format of a model by its window.

## 0.12.5

- **Fixed:** an `@A2uiFunctionMapping` method of a bean behind a proxy of its interfaces only (a `final` or `sealed` class, or a build with `aop_proxies: interfaces`) is not called past the advice of that proxy, which was skipped for a method an interface declares: the call fails with an `AopConfigException` that says what to change. A `@Tool` method and an MCP handler of such a bean, which failed with a `TypeError`, are called on the bean when the proxy advises nothing of them. Advice that matches such a method none of the interfaces declares, which the proxy has no member for, fails the build, or the start when the build cannot read it.
- **Breaking:** `spring.ai.a2ui.catalogs` is a list of locations (`location`, optional `sha256`; a plain value is a location), read through the `ResourceLocations` bean like every location of the configuration: `resources:`, `https://` with the HTTP service group whose base URL it starts with, `github:`, a `ProtocolResolver` bean's prefix. `spring.ai.a2ui.remote-catalogs.allowed-origins` and the `a2uiCatalogAddresses` bean are removed (an address of the configuration is allowed by itself); `remote-catalogs.max-size` stays and limits a document from outside the build. `A2uiCatalogDocuments` takes `List<ResourceLocation>` and `resources:` (`ResourceLocations`); `transport` and `allowedOrigins` are gone. Every catalog is checked before any is read.
- **Breaking:** an A2UI catalog from outside the build stops at `spring.ai.a2ui.remote-catalogs.max-size` (or `spring.remote.max-size`, when smaller) while it is read, not after: the failure is a `ResourceLocationException` naming the property. The `a2uiCatalogDocuments` bean takes the `resourceLocations` bean: a context made without `SpringApplication` or `ApplicationContextRunner` registers `ResourceLocations.of(context, environment)` itself.
- **Added:** an answer that is no A2UI catalog document is asked for again at the next start, not taken from the copy the Flutter starter's cache kept.

## 0.12.4

- **Changed:** A2UI 0.11 (a2ui_core ^0.11.0, a2ui_agent ^0.7.0) with it: the basic catalog's email check says `Please enter a valid email address (e.g. user@example.com).` with code `INVALID_EMAIL`, a v1.0 `createSurface` with a `theme` is accepted and the theme dropped unless validation is strict, and a v1.0 `{"@call": "@index"}` outside a list template is refused when a reply is parsed.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- **Added:** `SupabaseEmbeddingModel`, the embedding model of the Supabase Edge Runtime: gte-small run by `Supabase.ai` in the function itself, with no key and no request outside it, 384 numbers a vector. `spring.ai.model.embedding: supabase` makes it the `supabaseEmbeddingModel` bean and puts its module in the build (no other build has its code); `spring.ai.supabase.embedding.model` (`gte-small`), `mean-pool` (`true`) and `normalize` (`true`) are its defaults, and a request's `SupabaseEmbeddingOptions` go over them. The model opens one `Supabase.ai.Session` when it is made and runs the texts on it one at a time, in order; `dimensions()` is 384 without a call; the usage of a response is the tokens gte-small read. `SupabaseAiSession` is the session's interface: the Edge Runtime's through `dart:js_interop`, or a bean of the application's (a test's).
- The Supabase embedding model fails early and says why. Its bean is `@RequiresCloudPlatform(CloudPlatform.supabase)` and `@ConditionalOnProperty('spring.ai.model.embedding', havingValue: 'supabase')`, so the build of a function for another platform stops before compiling and an application started on another platform fails, both naming `spring.ai.model.embedding=supabase`. Where there is no `Supabase.ai` (the Dart VM, Node.js, a browser), the start fails at the bean with a `StateError` that names the property and says to run the function with `supabase functions serve` (or deploy it) or to choose another provider (`openai`, `ollama`, `mistral`, or `google-genai` by `spring.ai.model.embedding.text`).
- gte-small reads 512 tokens of a text, 510 of them its own, and cuts the rest off without a word. The Supabase embedding model counts each text's tokens exactly and, when a call has texts over the limit, logs one warning (`spring.ai.supabase.embedding`) that says how many were cut and names each by its index or its document's id with its token count, never its text, and says to split them with `TokenTextSplitter` on `TokenEncoding.bertBaseUncased`; the vectors are still returned. `embedDocuments` warns once for all its batches.
- **Added:** `TokenEncoding.bertBaseUncased`, BERT's uncased WordPiece encoding (30,522 tokens), which gte-small reads: Hugging Face's `BertNormalizer`, `BertPreTokenizer` and `WordPiece` written in Dart, with the characters of Unicode 13.0. Its vocabulary (about 340 KB) is in the build only when something names the encoding: `spring.ai.tokenizer.encoding: bert_base_uncased` (which makes the `Tokenizer` and `TokenCountEstimator` beans, a build switch) or the Supabase embedding model. Its tokens are those of a reference port of Hugging Face's pipeline for the 297 texts of `test/tokenizer/bert_base_uncased_encodings.csv` (English, accents, 20 scripts, CJK, emoji, spaces and control characters, and random strings).
- **Added:** `OffsetTokenizer` and `TokenOffset`: a tokenizer that gives each token with the characters it was read from and the word it is a piece of (`encodeWithOffsets`), as Hugging Face's offsets and word ids; `TokenEncoding.bertBaseUncased` is one. `TokenEncoding` is now a sealed class of the byte-pair and WordPiece encodings; its API is the same.
- **Changed:** `TokenTextSplitter` on an `OffsetTokenizer` cuts each chunk from the text itself, between two words, so a chunk keeps the text as written (a WordPiece encoding decodes to lower-case text without accents) and a word is never cut between its pieces; on another tokenizer it decodes the tokens, as before.
- **Breaking:** `AbstractVectorStore.add` hands each batch of documents to the model's `embedDocuments` rather than their texts to `embedAll`, so the model knows the documents (the Supabase embedding model names them by id in its warning). A model of your own that overrides `embedAll` alone is no longer reached through `add`: `embedDocuments` calls the model's `call` with the batch, so override `call` (or `embedDocuments`) too. The vectors are the same for every model of the starter.
- `AiProvider.supabase` (`supabase`), the `gen_ai.system` of the Supabase embedding model's observations.
- Tests: the WordPiece encoding against the reference file, accents, CJK and Hangul, `[UNK]`, offsets and `decode`; `TokenTextSplitter` on it; the Supabase embedding model on a fake session (runs in order, options, usage, `EmbeddingModelContract`, the warning at 511 tokens and not at 510, one warning a call without the text, documents named by id through `embedDocuments` and a vector store), as a bean, its start failures, its build switch and its metadata; the Edge Runtime's session compiled to JavaScript and to WebAssembly on Node.js with a stand-in `Supabase.ai` (`dart test -p node test/supabase_embedding_node_test.dart`).
- Docs: the README's section "Supabase: gte-small in the Edge Runtime", the new rows of the providers, switches, failures and properties tables, and `bert_base_uncased` and offsets in "Tokenizer" and "ETL".
- Docs: the sections "Vector stores" and "Repositories: in memory and JDBC" point to the Supabase starter's vector store and session repository.
- **Added:** A2UI without widgets moves here from spring_boot_starter_flutter_ai, so a server with no Flutter prompts a model with the same components and checks its replies. It is a library of its own, `package:spring_boot_starter_ai/a2ui.dart`, with the A2UI types its API takes and returns: A2UI's agent package brings `antlr4`, which dart2js cannot compile, so the main library leaves it out and a function built to JavaScript compiles with the rest of the starter (the Supabase embedding model's test on Node.js compiles it with dart2js). It is behind the build switch `spring.ai.a2ui.enabled`, off in this starter and on with the Flutter AI starter. It brings `A2uiComponentSchema<T>` (a component over an `@Introspected` class, as the model is told of it), `A2uiCatalogSchema` (the catalog with every check and error text it had, its `document()`, and `validate`, which now also refuses a media URL of an origin not in `spring.ai.a2ui.media.allowed-origins` while the model's answer is checked, and a URL a catalog document marks with `"x-a2ui-url": "media"` or `"link"` of an origin not in `spring.ai.a2ui.media.allowed-origins` or `spring.ai.a2ui.links.allowed-origins`, both empty by default), `A2uiAction`, `A2uiBinding`, `A2uiActionHandler`, `A2uiFunction`, `@A2uiFunctionMapping` and the `spring.ai.a2ui.*` properties. With the switch on, the starter makes the beans `a2uiCatalogSchema` (of every `A2uiComponentSchema`, `A2uiActionHandler` and `A2uiFunction` bean and `@A2uiFunctionMapping` method), `a2uiCatalogDocuments` and `a2uiAgent`.
- **Added:** `A2uiAgent`, the A2UI agent of a server. `reply(A2uiClientMessage, {owner})` takes a client's turn (the user's text, or the renderer's action, errors or function call, with the data model of its surfaces and the ids of the catalogs it draws) and answers an `EventStream<A2uiAgentEvent>`: the model's text as it streams, and each A2UI message once A2UI's state accepted it. At the end of the reply the surfaces are checked against the catalog, and what fails goes back to the model, at most twice in a row. A message that would make a URL of an origin not allowed drawable is held back as it arrives and reported to the model as an error; its surface is sent once corrected. The history is kept in the `SessionService` bean when there is one, else in memory, for the `spring.ai.a2ui.memory.max-conversations` conversations used last (1000) and the last `spring.ai.a2ui.memory.max-turns` turns of each (20; a surface made in a turn let go is forgotten, and the model's update of it goes back to the model as an error); the model is sent its last `spring.ai.a2ui.max-history-turns` turns (10). The agent issues each conversation's id (128 random bits, the `conversation` event that opens the reply to a turn without `conversationId`), and the conversation belongs to the `owner` of its first turn, the authenticated user's name the controller passes (a session's `SessionAttributes.principalName`): an id the agent did not issue, or issued to another owner, is refused with the same failure. The agent imposes no endpoint, path or security otherwise. What a client sends is untrusted: a turn over `spring.ai.a2ui.max-message-size` (64KB, its text, data model and messages) is refused, a message that is no A2UI message is refused without asking the model, and the data model of a surface the agent did not create with `sendDataModel` is not passed on. A failure of the model's provider or of the session store is logged with an error id, and the client's `failure` event carries a fixed text and that `errorId`, never the error's text.
- **Added:** `A2uiAgentClient`, the client of such an agent, an `@HttpExchange` interface of the HTTP service group `a2ui` whose base URL is the group's (`spring.http.serviceclient.a2ui.base-url`). It is in the build and the context only with `spring.ai.a2ui.remote-agent.enabled: true`. A Flutter app hands its `reply` to `A2uiConversation.remote`.
- **Added:** catalogs shared over the network. `spring.ai.a2ui.catalog-url` is where the application publishes its catalog's document, and the catalog's id when `catalog-id` is not set. `spring.ai.a2ui.catalogs` lists other parties' catalog documents, read once at start (`A2uiCatalogDocuments`): a `resources:` location needs no network, and an `https://` URL is read only from an origin of `spring.ai.a2ui.remote-catalogs.allowed-origins`, at most `spring.ai.a2ui.remote-catalogs.max-size` (256KB). A catalog's text goes into the model's system prompt, so a client's inline catalogs are refused unless `spring.ai.a2ui.client-catalogs.enabled` is on (off by default), and then are limited to `spring.ai.a2ui.client-catalogs.max-size` (32KB) each and `spring.ai.a2ui.client-catalogs.max-total-size` (64KB) together. A client that names a catalog the agent does not have is refused, with the ids it has. A location that cannot be read, is of an origin not allowed, is too large or is no catalog document fails the start, naming it and the property to change.
- **Fixed:** the prompt teaches the data model, which neither of A2UI's formats does. `A2uiAgent.dataModelInstructions` always follows the catalogs' prompt, whatever the instructions say: it asks for `sendDataModel` on a surface with inputs in both notations (`"sendDataModel": true` in JSON, `surface("id", sendDataModel=true)` in Express), for each input bound to a path of the surface's data model, and says where the user's values come back (the turn's `metadata.a2uiRendererDataModel`, as A2UI's specification has the renderer send them). Tests check the prompt's text, that a surface written either way is created with `sendDataModel` and that its data model reaches the model, and that the Express signatures of the application's components mark no property `(static)` and an action `(action)`.
- **Fixed:** a component of another catalog that has the name of one of the application's components is no longer checked against the application's component's constraints.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Fix: a background compaction (`asyncCompaction: true`) of `SessionTurnAdvisor` is handed to a `BackgroundWorkTracker` (`SessionAdvisors.of(workTracker:)`, `SessionTurnAdvisor(workTracker:)`; pass the context's bean) instead of being left running, so a function that answers its request does not lose it. Without one nothing changes.

- **Breaking:** a streamed answer of a model (OpenAI, Anthropic, Google GenAI, Mistral AI, DeepSeek and the others read as server-sent events) fails with spring_web_dart's `UnknownContentTypeException` when the server answers with a success that is not `text/event-stream` (a page that answered in the server's place, a proxy's or a captive portal's), where `stream` completed without a word, an answer that never came read as an empty one; the request is sent once.
- **Breaking:** the MCP client fails a request whose answer is not valid UTF-8 with an `McpError` (`parseError`, -32700) naming the request, the size and the place, never the text, where it handed on the answer with its bad bytes replaced, a result that was not the server's: a JSON answer over Streamable HTTP (an error status's body is still read with replacement characters, for its message) and a line on a stdio server's stdout that answers a request waiting (any other such line goes to `onStderr` as before). The MCP server answers a request body that is not valid UTF-8 with a parse error (400), where it read it with replacement characters.
- **Breaking:** a chat model's call fails on a successful answer that is no answer, where it read as nothing. An answer that carries an `error` (OpenAI's and DeepSeek's Chat Completions, the Responses API, Mistral AI, Anthropic, Google GenAI's interactions, Ollama) fails with the provider's exception, as the same error in a stream does: a `TransientAiException`, which the `retryTemplate` tries again, for OpenAI's `server_error`, `rate_limit_exceeded` and `service_unavailable`, Anthropic's `overloaded_error`, `rate_limit_error`, `api_error` and `timeout_error`, Google's transient codes and every Ollama error; else a `NonTransientAiException` (`error: quota`). An answer without the field the model reads (`choices`, `output`, `content`, `steps` of an interaction that did not fail, Ollama's `message`) is a `NonTransientAiException` that names the call, the status, the content type and the size, never the body (`The OpenAI chat completion answered 200 without choices (content type [application/json], 2 bytes)`); OpenAI, DeepSeek and Mistral AI read it as a response without generations, the Responses API and Google GenAI as one generation without parts, Ollama as a generation without text, and Anthropic failed to decode it. A field that is there and empty is read as Spring AI reads it, with one warning that never holds the prompt (`No choices returned for the OpenAI chat completion of <model>`): OpenAI and Anthropic give a response without generations, DeepSeek and Mistral AI one with the answer's metadata, the Responses API one generation without parts, Google GenAI one generation that carries the interaction's end. A prompt Google blocked stays a generation of the kind `filtered`, no error. A streamed Mistral AI chunk that carries an `error` fails the stream, where it was skipped.
- **Breaking:** the other calls fail on a successful answer without what they read, with the same `NonTransientAiException` (the call, the status, the content type and the size, never the body): OpenAI's and Mistral AI's moderation without `results` (an error in their place among them: no verdict is no verdict of "not flagged", where it was a response without results); OpenAI's speech that is JSON, text or no bytes (Spring AI returns empty audio for no bytes); OpenAI's transcription that is a page, JSON for a text format, or JSON without `text` (a page was the transcript); Gemini's image generation, speech and transcription without `candidates`, unless Google blocked the prompt (`promptFeedback.blockReason`), which stays no images, `StateError: Gemini-TTS response contains no audio data` and an empty text, as Spring AI reads it; Ollama's model list without `models` (where `when-missing` pulled the model again and a deletion was skipped) and System One's `listModels()`.
- **Breaking:** the HTTP clients of these calls answer a `ResponseEntity`, so that a model reads the status and the headers: `DeepSeekApi.chatCompletions` and `prefixCompletions`, `OpenAiApi.responses`, `MistralAiApi.chatCompletions`, `GoogleGenAiApi.createInteraction`, `OllamaApi.chat`, `OllamaModelsApi.listModels`, `OpenAiModerationApi.moderations`, `MistralAiModerationApi.moderate`, `OpenAiAudioSpeechApi.speech`, `OpenAiAudioTranscriptionApi.transcriptions`, the `generateContent` of `GoogleGenAiImageApi`, `GoogleGenAiTextToSpeechApi` and `GoogleGenAiTranscriptionApi`, and `SystemOneApi.listModels`. The fields an answer may lack are nullable, without a default: `OpenAiChatCompletion.choices`, `OpenAiResponse.output`, `MistralAiChatCompletion.choices`, `AnthropicMessage.id` and `content`, `AnthropicError.type` and `message`, `GoogleGenAiInteraction.steps`, `GeminiGenerateContentResponse.candidates`, `OpenAiModerationResponse.results`, `MistralAiModerationResponse.results`, `OpenAiTranscription.text`, `OllamaListModelResponse.models` and `SystemOneModelList.models`. New: `OpenAiChatCompletion.error`, `MistralAiChatCompletion.error` and `MistralAiChatCompletionChunk.error` (`MistralAiError`), `AnthropicMessage.error`, `GoogleGenAiInteraction.error`, `GeminiGenerateContentResponse.promptFeedback` (`GeminiPromptFeedback`).
- **Fixed:** the MCP client reads a listen stream only from a `text/event-stream` answer: a listen request answered `200` with anything else (a page that answered in the server's place) was decoded as server-sent events, so its lines could reach the client as the server's notifications. With `protocol: modern` (2026-07-28, Streamable HTTP, "Sending Messages": a request is answered with `application/json` or `text/event-stream`, and the client reads both) a JSON answer is the JSON-RPC answer that ends `subscriptions/listen` at once (an error refused it: a warning; a result: an info); any other answer, in either protocol (2025-03-26 to 2025-11-25, "Listening for Messages from the Server": the `GET` is answered with `text/event-stream` or `405`), is a warning naming the status and the content type, never the body, its body read and left up to `max-message-size`; then nothing listens.
- **Security:** the MCP client's `McpError` for an HTTP answer that is no JSON-RPC message names the status, the server, the method, the size and the content type (`HTTP 200 from the MCP server at <url>: its answer to tools/list is no JSON-RPC answer (5120 bytes, text/html)`), where it quoted up to 200 characters of the body, which reached the logs and, as a tool's failure, the model.

- **Fixed:** `spring.ai.model.decision` takes a list, as `spring.ai.model.chat` does: `[systemone, openai]` (or `systemone,openai`) gives the `systemOneDecisionModel` and `openAiDecisionModel` beans side by side, each with its own server, key and model. System One's run-time condition compared the whole value with `systemone`, so a list left System One out while the build had put it in. With two decision models, a bean that injects one (tool search's `DecisionToolIndex`) needs one marked `@Primary()`, or the start fails naming them; the README shows both models injected by name and a primary chosen.
- **Added:** `ConversationText`: a `Prompt` written for an engine that takes one text and the system's instructions apart (an operating system's model called once per answer, most model files). `instructionsOf(prompt)` is the system text; `textOf(prompt)` the rest as one text: one user message alone as it was, with earlier turns every message in order, the model's answers after `Your previous answer:` and the tools' results after `The tools answered:` (the lines and the separator are the constructor's). An A2UI conversation correcting a model's answer, or a session's history, reaches such an engine with it.
- Docs: the `LocalChatModel` adapter of the README and of its dartdoc handed the engine `prompt.userMessage` alone, which drops the system text and every earlier turn (a model asked to correct its answer saw the error without the answer); it hands the whole conversation with `ConversationText`, and `generate`'s dartdoc says the prompt is the whole conversation.
- Docs: the examples and the messages of a missing model name current models: `gpt-6.1-terra` (`gpt-5-mini` shuts down on 11 December 2026), `gpt-image-2.6-sunburst` (`gpt-image-2` shuts down on 10 February 2027), `gpt-audio-1.5` (`gpt-audio` shuts down on 20 January 2027) and `mistral-large-4-0` (Mistral Medium 3.5 retires on 30 April 2027). `tts-1`, `tts-1-hd` and `gpt-4o-mini-tts` shut down on 6 January 2027 with no successor on `/audio/speech` (`gpt-realtime-2.1-mini` is on the Realtime API only): the README and `OpenAiAudioSpeechProperties` say so, and `OpenAiAudioSpeechModel` then speaks with a server that keeps the endpoint.
- **Changed:** `ChatModelContract` checks that a `LocalChatModel` gets the whole conversation: asked for three code words, one in the system text, one two turns before and one in the question, its answer names the first two. An adapter that hands its engine the last user message alone, or a fake engine whose answer is fixed, now reports `the earlier turns of a prompt did not reach the model` and `the system text of a prompt did not reach the model`.

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- Fix: `LocalChatModel` and `MockChatModel` are observed: their tokens reach the meters and handlers. Each call and each listen of a stream is a `gen_ai.client.operation` observation (provider `local` / `mock`), as the providers' models make, a call once (no longer a stream gathered by `StreamAggregatingChatModel`): in the `observationRegistry:` the constructor is given; else, for a bean, in the context's `ObservationRegistry`, which the model takes itself through `BeanFactoryAware` and finds at its first call; else in none, which costs nothing. A singleton registered by hand (`registerSingleton`) gets no callback: give it `observationRegistry:`. `MockChatModel.respondStream` takes `usage:`, on its last response, as a provider's stream ends.
- **Breaking:** `LocalChatModel`'s constructor takes named parameters, `LocalChatModel({ModelReadiness readiness = const ModelPreparing(), ObservationRegistry? observationRegistry})`; the first readiness was positional (`super(const ModelAvailable())` is now `super(readiness: const ModelAvailable())`). `LocalChatModel` implements `ChatModel` and `BeanFactoryAware` rather than mixing `StreamAggregatingChatModel` in.
- Fix: the Responses API's strict function tools (`strict: true`) have their schemas made strict, as Chat Completions' are (`openAiStrictToolSchema`); they were sent as they were, which OpenAI refuses for a schema that is not closed.
- `spring.ai.deepseek.chat.tool-choice` (`auto`, `none`, `required`); DeepSeek's tool choice is sent only with tools, which DeepSeek needs.
- `spring.ai.mistralai.embedding.dimensions`, sent as `output_dimension` and answered by `dimensions()`.
- **Breaking:** `OpenAiChatOptions.reasoningSummary` is removed: Chat Completions has no such parameter, so it was never sent (the Responses API's `OpenAiResponsesChatOptions.reasoningSummary` stays).
- Fix: the `@McpSampling` and `@McpElicitation` methods answer the input requests of a 2026-07-28 connection too (`protocol: modern`); they were left out with a warning written before the client fulfilled multi round-trip requests.
- Fix: the prompts of `MultiQueryExpander` and `ContextualQueryAugmenter` say `Query variants:` and `Query: {query}`, as Spring AI's; the rename of the class `Query` to `RagQuery` (Spring Data's `@Query` has the name) had reached their text, which goes to the model.
- Docs: the README is a guide: a quick start on a local Ollama, then a section per feature (why, examples written both ways, what fails, the properties, a link to the site's page), every example checked by the analyzer. The dartdoc's examples are complete (no `...`, no names defined nowhere), and its statements that the code contradicted are corrected (`entity` retries up to 3 more times; Microsoft Foundry reads only `MICROSOFT_FOUNDRY_API_KEY`; an `OpenAiConnectionDetails` bean replaces the properties; `OpenAiChatOptions` on the Responses model reads only the portable values; and others).
- Docs: the README's "How many tokens were spent" (under Observations) replaces the text-only "The token usage metric": one answer's usage; a stream's, in its last response (with tools, every round added up), and what each provider sends (OpenAI's Chat Completions asks with `stream_options.include_usage` unless `spring.ai.openai.chat.stream-options.include-usage` is `false`; DeepSeek and Mistral AI are asked nothing; a stream cancelled or failed before its end has no usage and is not counted); every call in an `ObservationHandler` (a tool loop once per round), also on a model made in code with its own `ObservationRegistry`; the totals with a `SimpleAiMeterRegistry` bean and `count('gen_ai.client.token.usage', tags)`, by provider and model; an `AiMeterRegistry` of your own; a `ChatModel` written from scratch run in `ChatModelObservations`; a test of both forms on `MockChatModel`. The usage subsection links to it.
- The request states of input-required results without `spring.ai.mcp.server.modern.request-state-secret` are sealed with one key for the process, derived from `IsolateInfo.processSecret`: with a pool of server isolates (`server.isolates.count`) each isolate drew a key of its own, so a retry that reached another isolate than the one that sealed its state was refused (`-32602`). A keyless `McpHmacRequestStateCodec` takes that key. On a cloud platform (`CloudPlatform`, detected or `spring.main.cloud-platform`), where an application usually runs as replicas, a `modern` HTTP server without the secret warns when it starts, naming the platform and the environment variable. The HTTP transport is an `IsolateLocalState`: with a pool, the warning names the sessions of the earlier revisions (`protocol: streamable`, kept in the isolate that opened them: another isolate answers `404`) and the `subscriptions/listen` streams (`protocol: modern`: a notification raised in one isolate reaches only its own streams); the stateless protocol keeps nothing.
- **Breaking:** the ids of documents are made by a `DocumentIdGenerator` (`RandomDocumentIdGenerator`, the default, and `Sha256DocumentIdGenerator`); they were `IdGenerator`, `RandomIdGenerator` and `Sha256IdGenerator`, the names spring_core_dart now gives Spring Framework's `IdGenerator` (UUIDs for any purpose). Spring AI's `IdGenerator` of `org.springframework.ai.document.id` is the same as before. `Document(idGenerator:)` keeps its name.
- **Security:** a Streamable HTTP session belongs to the user who opened it (the request's principal, which the security starter's chain sets): a `POST`, `GET` or `DELETE` with its `Mcp-Session-Id` from another user, or from none, is `404`, as for an unknown session (the MCP specification, "Security Best Practices"). Before, anyone holding a session id could post to the session, read its `GET` stream (the session's notifications and the server's requests to its client) and end it. Method security on MCP methods is now tested with the security starter (its `test/mcp_security_test.dart`): `@PreAuthorize`, `@Secured` and JSR-250 on `@McpTool`, `@McpResource` and `@McpPrompt` methods meet the user of the request in every protocol; a denied tool call is a tool result with `isError` (`Access Denied`), a denied read or prompt the JSON-RPC error `-32603` `Internal error`; on stdio nobody is signed in, so a secured method is always denied.
- The MCP server's modules are only where a server can run (`ModulePlatform.native`): a browser build has none of their code. A browser build with `spring.ai.mcp.server.enabled: true` stops its start naming the property (`springBootStarterAiMcpServerBrowserAutoConfiguration`), where an HTTP server did nothing, silently (a browser page listens on no port; stdio already failed).
- Anthropic's structured output (`entity<T>(useProviderStructuredOutput: true)`, `AnthropicChatOptions.outputSchema`) closes every object of the schema it sends (`additionalProperties: false` unless it says otherwise): the API refused a schema whose objects did not say so (found by the live test against the Messages API).
- `test/live/anthropic_live_test.dart`: the starter against Anthropic's Messages API with a key (`ANTHROPIC_LIVE`, `ANTHROPIC_API_KEY`).
- **Breaking:** MCP multi round-trip requests of the 2026-07-28
  revision (SEP-2322), on both sides. A tool's, resource's or prompt's
  handler may answer with an `McpInputRequiredResult` (input requests:
  `McpInputRequest.elicit`, `.createMessage`, `.listRoots`, and a
  state), so the handlers of `McpToolSpecification`,
  `McpResourceSpecification`, `McpResourceTemplateSpecification` and
  `McpPromptSpecification` now return `McpCallToolOutcome`,
  `McpReadResourceOutcome` and `McpGetPromptOutcome` (the result types
  implement them; an `@McpTool`, `@McpResource` or `@McpPrompt` method
  may return them). The server checks the input requests against the
  client's capabilities (`-32021`), seals the state with an
  `McpRequestStateCodec` (`McpHmacRequestStateCodec`: HMAC-SHA-256 bound
  to the method, the tool, resource or prompt, a digest of the arguments,
  the transport's principal and an expiry), refuses a retry whose state
  does not open (`-32602`) and marks a retry's read not to be kept; in a
  session of an earlier revision it fulfils the input itself, asking the
  client (`McpServer.maxInputRounds`, 10). `McpRequestContext` has
  `inputResponses`, `requestState`, `elicitResult`,
  `createMessageResult`, `listRootsResult`, `withInput`. New properties
  `spring.ai.mcp.server.modern.request-state-secret` (at least 32 bytes,
  or the startup stops; none: a random key of the process, with a
  warning when it first seals) and `request-state-ttl` (10 minutes), and
  an `McpRequestStateCodec` bean replaces the codec. The 2026-07-28
  client answers input requests with its elicitation, sampling and roots
  handlers and asks again with the answers and the state as it came, at
  most `McpClient.maxInputRounds` times (10); an input request without a
  handler, `input_required` on another method or connection, and an
  unknown `resultType` are `McpError`s.
- **Breaking:** the client scopes of the 2026-07-28 connections, as
  Spring AI 2.1's: `spring.ai.mcp.client.streamable-http.connections.*
  .client-scope` (`per-request`, the default: a new client each time the
  tools are resolved, the `McpClientCustomizer` beans run for each;
  `shared`; `custom`, with an `McpModernClientScope` bean, or the startup
  stops), `McpModernConnection` and `McpClients.modernConnections`. Their
  tools are resolved for each request: `McpModernToolCallbackProvider`
  takes `McpModernConnection`s (was `McpClient`s) and, with
  `McpToolCallbackProvider`, implements the new `AsyncToolCallbackProvider`
  (`resolveToolCallbacks()`, which `ChatClient.tools(...)` and
  `defaultTools(...)` await each time a request runs); their
  `toolCallbacks` give a 2026-07-28 connection's tools only when a
  listing is kept (a `public` one with a `ttlMs`, or a shared client's).
  A listing is kept as the server's `ttlMs` and `cacheScope` allow
  (`McpClient.listToolListing()`, `McpToolListing`), dropped when a
  listening connection hears its tools changed. A 2026-07-28 connection
  is no longer listed at startup, and a 2026-07-28 `McpClient` sends no
  `server/discover` before its first request (only `initialize()` does);
  a listening connection opens its stream at startup. The transports of
  one connection share an `McpToolParamHeaders`. Two tools of one name
  between a request's tools and a provider's are found when the request
  runs.
- **Breaking:** Anthropic's web search is sent as `web_search_20260318`
  (`AnthropicTool.webSearchType`, was `web_search_20260209`), with the new
  `allowed-callers` (`AnthropicWebSearchTool.allowedCallers`, such as
  `['direct']` for a model without programmatic tool calling, Claude
  Haiku 4.5, and for Zero Data Retention); the hosts that take each
  version are documented.
- **Breaking:** Agent Skills requests no longer send the
  `anthropic-beta` values `skills-2025-10-02`, `code-execution-2025-08-25`
  and `files-api-2025-04-14`: Skills, the Files API and the code
  execution are out of beta on the Claude API (August 2026);
  `AnthropicChatModel.requestHeaders` gives the options' headers. A host
  that still needs a beta gets it from `http-headers`.
- **Breaking:** Google GenAI's chat model sends no `Api-Revision` header
  (`googleGenAiApiRevisionInUse` removed): Google ignores it since the
  legacy schema went (8 June 2026), and a browser's preflight that names
  it is refused (`403`), so Gemini chat works from a Flutter web build.
- **Breaking:** a session's compaction and window no longer replay
  Anthropic thinking blocks whose earlier history changed (a 400 on the
  models with preserved thinking): `CompactionBoundary.project` marks the
  events it carries over (`SessionEvent.metadataCarriedOver`,
  `isCarriedOver`; the log is unchanged), and `SessionMemoryAdvisor`
  marks those messages, and every message a window kept after cutting
  older events, `AssistantMessage.historyChanged`
  (`historyChangedKey`, `withHistoryChanged()`); Anthropic's request
  leaves their thinking out, the other providers send it.
- `OpenAiConnectionDetails` (Spring AI 2.1.0): an application bean whose
  base URL and key every OpenAI model reads before
  `spring.ai.openai.base-url` and `api-key` (a model's own still win).
- OpenAI: the documentation of `spring.ai.openai.chat.api` names the
  models that call tools only on the Responses API (`gpt-6-astra`,
  `gpt-6.1-sol`, `gpt-6.1-terra`, `gpt-6.2-astra`, `gpt-6.2-sol`; OpenAI
  documents no error to map).
- The examples name current models: `gpt-transcribe` (`whisper-1` and
  the `gpt-4o-*-transcribe` models shut down on 26 February 2027),
  `gemini-3.1-flash-image`, `gemini-3.8-flash-tts`.
- The 2026-07-28 revision deprecates roots, sampling and logging
  (removed at the earliest in the first revision on or after
  2027-07-28): documented at `@McpSampling`, `@McpLogging`, the roots
  handlers and the server's `log`.

## 0.11.0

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
