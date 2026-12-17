# spring_boot_starter_ai

Spring AI for Dart. This starter brings the API of **Spring AI 2.1** to
[`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart): a
`ChatClient` that talks to a language model, tools the model can call,
answers read as Dart classes (structured output), retrieval-augmented
generation (RAG), conversations that are remembered (sessions), MCP
servers and clients, and many model providers (OpenAI, Anthropic, Google
GenAI, Ollama, Mistral AI, DeepSeek and every server that speaks OpenAI's
API) in one package.

It is for Dart and Flutter developers who want to add a model to an
application the way Spring developers do: inject a builder, describe a
request, get the answer. It runs on the Dart VM, in AOT executables, in
Flutter apps and on the web. You do not need to know Spring AI: every
section below starts with what the feature is for.

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

> **Tested live on Ollama only, so far.** The other providers (OpenAI,
> Anthropic, Google GenAI, Mistral AI, DeepSeek and the rest) are tested
> against their APIs' requests and responses, not yet against the real
> services. The plan, section by section:
> [roadmap/spring_ai.md](../../../roadmap/spring_ai.md).

**Documentation:** [farum-azula.org/components/spring-boot-starter-ai](https://farum-azula.org/components/spring-boot-starter-ai)

## Contents

- [Install](#install)
- [Quick start](#quick-start)
- [Framework basics used below](#framework-basics-used-below)
- The chat: [ChatClient](#chatclient),
  [Messages, templates and media](#messages-templates-and-media),
  [Advisors](#advisors), [Chat options](#chat-options)
- Models: [Chat models and choosing a provider](#chat-models-and-choosing-a-provider),
  [Anthropic](#anthropic), [OpenAI](#openai), [Google GenAI](#google-genai),
  [Ollama](#ollama), [Mistral AI](#mistral-ai), [DeepSeek](#deepseek),
  [OpenAI-compatible servers](#openai-compatible-servers),
  [Local models](#local-models)
- Keys: [API keys](#api-keys), [Outgoing addresses](#outgoing-addresses)
- The model calls your code: [Tools](#tools),
  [Structured output](#structured-output)
- Retrieval: [Embeddings](#embeddings), [Vector stores](#vector-stores),
  [RAG](#rag), [ETL](#etl), [Tokenizer](#tokenizer)
- Conversations: [Sessions](#sessions)
- MCP: [MCP server](#mcp-server), [MCP client](#mcp-client)
- Interfaces the model writes: [A2UI](#a2ui)
- More models: [Decisions](#decisions), [Evaluators](#evaluators),
  [Images, audio and moderation](#images-audio-and-moderation)
- Running it: [Observations, logging and retries](#observations-logging-and-retries),
  [Testing](#testing), [Secure defaults](#secure-defaults),
  [Differences from Spring AI](#differences-from-spring-ai)
- [Examples](#examples) and [Documentation](#documentation)

## Install

Add the starter, and the generator as a development dependency:

```yaml
# pubspec.yaml
dependencies:
  spring_boot_starter_ai: ^0.12.1

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.1
```

For tests, add `spring_boot_starter_test` and `test` to
`dev_dependencies` as well (see [Testing](#testing)).

One import gives you everything:
`package:spring_boot_starter_ai/spring_boot_starter_ai.dart` exports the
starter and, through the RestClient starter, `spring_boot_dart`,
`spring_core_dart`, `spring_web_dart` and the logging starter, so
`@Service()`, `@Bean()`, `@Log()` and `ApplicationRunner` come with it.
The test support is `package:spring_boot_starter_ai/testing.dart`, and
A2UI is `package:spring_boot_starter_ai/a2ui.dart` ([A2UI](#a2ui)). The
starter is found automatically: listing it in `pubspec.yaml` is enough.

Then, after every change to your beans or to `application.yml`, run the
generator:

```sh
dart run build_runner build
```

Dart has no runtime reflection, so the work Spring does when a Java
application starts is done here at build time.
`spring_core_dart_generator` reads your package (`lib/` and the directory
of your `main`) and writes `spring_gen/main.spring.dart` next to your
`main` file (for `bin/main.dart`, `bin/spring_gen/main.spring.dart`). It
contains:

- the definitions of your beans and how to create them;
- the JSON Schemas of your `@Tool` methods and `@Introspected` classes,
  which the model is shown (see [Tools](#tools) and
  [Structured output](#structured-output));
- the files of `lib/resources/`, embedded, so `application.yml` and
  `resources:` locations work on every platform;
- the auto-configuration of the starters you depend on, with only the
  modules your `application.yml` switches on (see
  [Chat models and choosing a provider](#chat-models-and-choosing-a-provider));
- `springApplication`, `runApplication(args)` and
  `runApplicationAsync(args)`, which start the application.

For a test file with a `@SpringBootTest()` class it writes
`test/spring_gen/<name>.test.spring.dart` too.

## Quick start

A complete application that asks a model on your own machine one
question. It uses [Ollama](https://ollama.com), which runs models
locally, so no account or key is needed.

**1. Get the model.** Install Ollama, then:

```sh
ollama serve              # if it is not running already
ollama pull qwen3:1.7b    # a small model that runs on a laptop
```

**2. Create the package.** For example with `dart create -t console
library_app`; rename its `bin/library_app.dart` to `bin/main.dart` and
put the dependencies of [Install](#install) in its `pubspec.yaml`. The
layout:

```text
library_app/
  pubspec.yaml
  bin/main.dart                  # the application
  lib/resources/application.yml  # its configuration
```

**3. Configure the model.** The framework reads its configuration from
`lib/resources/application.yml` (the classpath, as `src/main/resources`
in a Java project):

```yaml
# lib/resources/application.yml
spring:
  main:
    banner-mode: off               # no banner at start
  ai:
    model:
      chat: ollama                 # the provider in the build: no other one's code
    ollama:
      base-url: http://localhost:11434   # the default
      chat:
        model: qwen3:1.7b          # required: no provider has a default model
        think: false               # a small model answers faster without thinking first
```

`spring.ai.model.chat` is read by the generator: it decides which
provider's code goes into your build. `spring.ai.ollama.chat.model` is
read when the application runs.

**4. Write the application.** A bean receives a `ChatClientBuilder` (the
Dart name of Spring AI's `ChatClient.Builder`), builds a client, and asks
the model; `main` starts the application, takes the bean and calls it:

```dart
// bin/main.dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import 'spring_gen/main.spring.dart'; // written by `dart run build_runner build`

/// Recommends books. A bean: the framework creates it and passes in a
/// ChatClientBuilder that is already set up from `spring.ai.*`.
@Service()
class Librarian {
  Librarian(ChatClientBuilder builder)
    : chat = builder
          .defaultSystem('You are a librarian. Answer in one sentence.')
          .build();

  final ChatClient chat;

  /// Sends one question and returns the model's whole answer.
  Future<String?> recommend(String mood) => chat
      .prompt()
      .user('Recommend a book for a {mood} evening.', params: {'mood': mood})
      .call()
      .content();
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await runApplicationAsync(args); // config, beans, models
  final librarian = context.getBean<Librarian>();
  print(await librarian.recommend('rainy'));
  await context.closeAsync();
}
```

`@Service()` marks a bean: the generator finds the class, and the
framework creates it once, passing a new `ChatClientBuilder` to its
constructor. `runApplicationAsync` reads `application.yml`, creates the
beans (the Ollama chat model among them) and returns the running
application. Code that should run at start can also be a bean that
implements `ApplicationRunner`, as in
[example/example.dart](example/example.dart); such a runner also runs
in tests that start the application (see [Testing](#testing)).

**5. Generate and run.**

```sh
dart run build_runner build   # writes bin/spring_gen/main.spring.dart
dart run bin/main.dart
```

It prints one sentence, such as a recommendation of a novel for a rainy
evening. If it fails instead:

| Message | Cause |
|---|---|
| `No Ollama model: set spring.ai.ollama.chat.model (such as qwen3:8b) or the prompt's model option` | `spring.ai.ollama.chat.model` is missing; it fails on the first call, not at start |
| `No ChatModel bean for the ChatClientBuilder: name a provider in spring.ai.model.chat (such as anthropic), or define a ChatModel bean` | `spring.ai.model.chat` is missing, or `build_runner` was not run again after it was added |
| `NonTransientAiException: HTTP 404 - ` and Ollama's error that the model is not found | The model is not pulled: `ollama pull qwen3:1.7b` (nothing is downloaded unless asked, see [Ollama](#ollama)) |
| A `ResourceAccessException` | Ollama is not running at `base-url` |

**The same call in code.** A provider's model (`OllamaChatModel` here) is
made by the framework from the properties, on an HTTP client the
generator writes, so it is always a bean. Everything above it can be
made in code instead of with annotations: take the `ChatModel` bean from
the context and build the client and the prompt yourself.

```dart
// bin/main.dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await runApplicationAsync(args);
  final chatModel = context.getBean<ChatModel>(); // OllamaChatModel

  final response = await ChatClient.create(chatModel)
      .promptOf(
        Prompt([
          SystemMessage('You are a librarian. Answer in one sentence.'),
          UserMessage('Recommend a book for a rainy evening.'),
        ], options: const ChatOptions(temperature: 0)),
      )
      .call()
      .chatResponse();

  print(response?.text);
  print('${response?.metadata.usage.totalTokens} tokens');
  await context.closeAsync();
}
```

`ChatClient.create(model)` is a client with no defaults: it carries none
of the application's customizers and no observations. The builder bean
of the first version is the usual way.
`Prompt`, `SystemMessage`, `UserMessage` and `ChatOptions` are explained
in [Messages, templates and media](#messages-templates-and-media) and
[Chat options](#chat-options).

To use another provider, change two lines of `application.yml` and run
`build_runner` again:

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: anthropic
    anthropic:
      api-key: ${ANTHROPIC_API_KEY}   # read from the environment
      chat:
        model: claude-sonnet-5-5
```

The Dart code does not change. Every provider and its properties are in
[Chat models and choosing a provider](#chat-models-and-choosing-a-provider).

## Framework basics used below

The sections below use a few words and annotations of `spring_boot_dart`
(Spring Boot for Dart). Its own README explains them in full; this is
enough to read on.

| Term | Meaning |
|---|---|
| Bean | An object the framework creates and passes to the constructors that ask for its type (dependency injection). A class becomes a bean with `@Component()`, `@Service()` or `@Configuration()`; a method of a `@Configuration()` class marked `@Bean()` returns one. The starter's own beans (a chat model, the `ChatClientBuilder`) are replaced by a bean of yours of the same type |
| `@Order(n)`, `@Primary()`, `@Qualifier('name')` | Order beans of one type (lowest first); pick the bean injected when there are several; inject the bean of that name |
| Prototype | A bean created anew for every injection (the `ChatClientBuilder`); the others are created once |
| `@Value('...')` | Injects a property or a resource |
| `Resource`, `resources:` | A file the application reads; `resources:prompts/a.st` is a file of `lib/resources/`, embedded in the build |
| `ObjectMapper`, `@Introspected()` | The JSON mapper of `spring_core_dart`; a class marked `@Introspected()` gets its JSON reading and writing and its JSON Schema written by the generator |
| `@ConfigurationProperties('prefix')` | A class whose fields are filled from the properties under `prefix` |
| Profile | A named set of settings chosen when the application starts (`--spring.profiles.active=test`): `application-test.yml` is read on top of `application.yml`, and beans marked `@Profile(['test'])` are created |
| Build switch | A property the generator reads from `application.yml` (without a profile) to decide which modules are compiled in |
| `ApplicationRunner` | A bean whose `run` is called once the application has started |
| `@Log()`, `SpringLog` | A logger for a class (`log.info(...)`, generated into the `spring_gen/log.spring.dart` its library imports), or one made by hand (`SpringLog('name')`), configured with `logging.level.*` |
| Observation | A measurement of an operation (its time, its tags) that handlers turn into logs, metrics or traces |

**Declaratively** means with annotations, beans and properties, the way
an application usually writes it; **programmatically** means the same
objects made in code. Most sections show both. Several examples come
from the AI guide, an application in the repository with a chapter per
feature (see [Examples](#examples)).

## ChatClient

A model's own API is a list of messages and a bag of settings, and each
provider writes them differently. An application wants more: a system
text set once (the instructions the model follows), a user text with
values filled in, earlier messages, tools, documents found for the
question, and the answer as text, as a stream, or as a Dart class.
`ChatClient` puts all of that into one chain of calls. It is Spring AI's
`ChatClient`: a fluent API over a `ChatModel` (the provider's model, see
[Chat models](#chat-models-and-choosing-a-provider)).

A client has **defaults**, set once on its builder, and every
**request** starts from them: `prompt()` begins a request, `call()` runs
it once and `stream()` streams it.

### Getting a client

Declaratively, a bean asks for a `ChatClientBuilder` in its constructor.
The starter's `chatClientBuilder` bean is a **prototype**: each injection
gets a new builder, so the defaults one bean sets never reach another.
Each builder is made on the main `ChatModel` and comes set up:

- every `ChatClientBuilderCustomizer` bean has been applied, in their
  `@Order`;
- it reads answers with the application's `ObjectMapper`, which knows
  its `@Introspected` classes (for `entity<T>()`);
- it runs the tool loop with the `toolCallingAdvisor` bean (see
  [Tools](#tools)), unless `spring.ai.chat.client.tool-calling.enabled:
  false`;
- its calls are observed in the context's `ObservationRegistry` (see
  [Observations](#observations-logging-and-retries)).

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class Librarian {
  Librarian(ChatClientBuilder builder)
    : chat = builder
          .defaultSystem('You are a librarian. Answer in two short sentences.')
          .defaultOptions(const ChatOptions(temperature: 0.2))
          .build();

  final ChatClient chat;

  /// The whole answer, once the model has finished.
  Future<String?> recommend(String mood) => chat
      .prompt()
      .user('Recommend a book for a {mood} evening.', params: {'mood': mood})
      .call()
      .content();

  /// The same answer, piece by piece, as the model writes it.
  Stream<String> recommendStreaming(String mood) =>
      chat.prompt('Recommend a book for a $mood evening.').stream().content();
}
```

Programmatically, `ChatClient.create(chatModel)` is a client with no
defaults, and `ChatClient.builder(chatModel, observationRegistry: ...,
chatClientObservationConvention: ..., advisorObservationConvention: ...)`
is a builder made by hand. Neither carries the application's customizers
unless you apply them (below).

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class QuickAnswer {
  QuickAnswer(this.chatModel);

  final ChatModel chatModel;

  Future<ChatResponse?> ask(String question) => ChatClient.create(chatModel)
      .promptOf(
        Prompt([
          SystemMessage('You answer in one sentence.'),
          UserMessage(question),
        ], options: const ChatOptions(temperature: 0, maxTokens: 200)),
      )
      .call()
      .chatResponse();
}
```

### Changing every builder: customizers

A `ChatClientBuilderCustomizer` bean changes every builder the starter
gives out: a default advisor, a default system text, tools every client
has. As a function:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class ChatConfiguration {
  /// Every client logs its requests and answers (see Advisors).
  @Bean()
  ChatClientBuilderCustomizer logged() => ChatClientBuilderCustomizer.of(
    (builder) => builder.defaultAdvisors([const SimpleLoggerAdvisor()]),
  );
}
```

Or as a class, ordered among the others with `@Order`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Order(10)
class LibraryVoice implements ChatClientBuilderCustomizer {
  @override
  void customize(ChatClientBuilder builder) =>
      builder.defaultSystem('You work at the city library.');
}
```

For a client of another model than the main one (an application with
several providers), the `ChatClientBuilderConfigurer` bean applies the
same customizers to a builder made by hand:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class LocalChatConfiguration {
  @Bean()
  ChatClient localChat(
    ChatClientBuilderConfigurer configurer,
    @Qualifier('ollamaChatModel') ChatModel model,
  ) => configurer.configure(ChatClient.builder(model)).build();
}
```

### The builder's defaults

What every request of the client starts from:

| Method | Sets |
|---|---|
| `defaultSystem(text, {params, metadata})` | The system text; `params` fill its placeholders, `metadata` stays with the message |
| `defaultSystemResource(resource, {encoding, params, metadata})` | The system text from a `Resource`, read when the first request runs (`utf8` by default) |
| `defaultUser(text, {params, media, metadata})` | The user text of every request that gives none, with files (`media`) |
| `defaultUserResource(resource, {encoding, params, media, metadata})` | The same from a `Resource` |
| `defaultAdvisors(advisors, {params})` | Advisors of every request; `params` go into the advisors' context |
| `defaultOptions(options)` | The options of every request; a request's own options are merged over them |
| `defaultTools(tools)` | Tools of every request: `ToolCallback`s, `ToolCallbackProvider`s (an `AsyncToolCallbackProvider` is resolved again for each request), or beans with `@Tool` methods |
| `defaultToolContext(values)` | Values given to every tool call, never sent to the model |
| `defaultTemplateRenderer(renderer)` | What fills the placeholders (`StTemplateRenderer` by default) |
| `toolCallingAdvisor(advisor)` | The advisor that runs the tool loop; `null` registers none, so the tool calls a model asks for come back unrun |
| `objectMapper(mapper)` | What `entity<T>()` reads answers with (a new `ObjectMapper()` unless set; the bean sets the application's) |
| `apply(configure)` | Runs a function on the builder (what a customizer does) |
| `clone()` | A copy of the builder |
| `build()` | The client |

`client.mutate()` gives a builder holding a client's defaults, for a
client that differs a little. Continuing the `Librarian` class above:

```dart
final terse = chat.mutate().defaultSystem('Answer in one word.').build();
```

A resource's text is read once, when the first request runs, and every
later call of the client uses the text read first. A resource that
cannot be read fails the call (and is read again by the next one).

### A request

`prompt()` starts a request from the client's defaults; `prompt(text)`
adds `text` as a user message; `promptOf(prompt)` starts from a
`Prompt`'s messages and options.

| Method | Does |
|---|---|
| `system(text, {params, metadata})` | The system text, replacing the default; empty text keeps the default. `params` and `metadata` are added to the default's |
| `systemResource(resource, {encoding, params, metadata})` | The system text from a `Resource`, read when the request runs |
| `user(text, {params, media, metadata})` | The user text, replacing the default; empty text keeps it. `params`, `media` and `metadata` are added to the default's |
| `userResource(resource, {encoding, params, media, metadata})` | The user text from a `Resource` |
| `messages(messages)` | Messages before the user text: a conversation so far |
| `advisors(advisors, {params})` | More advisors, after the client's; `params` go into their context |
| `options(options)` | Options of this request, merged over the client's |
| `tools(tools)` | Tools of this request, with the client's; two tools of one name are a `StateError` |
| `toolContext(values)` | Values for the tool calls of this request, with the client's |
| `templateRenderer(renderer)` | What fills the placeholders of this request |
| `call()` | The request run once: a `CallResponseSpec` |
| `stream()` | The request streamed: a `StreamResponseSpec` |

The model gets, in order: the system message (if there is system text),
the messages (those of `prompt(text)` and `messages(...)`), and the user
message (if there is user text or a file). `prompt(text)` with blank
text is an `ArgumentError`. `metadata` stays with the message for the
application (an id, a time) and is never sent to the model.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String?> nextBook(ChatClient chat) => chat
    .prompt()
    .system(
      'You recommend {genre} books.',
      params: {'genre': 'science fiction'},
    )
    .messages([
      UserMessage('I liked Dune.'),
      AssistantMessage.text('Then try Hyperion.'),
    ])
    .user('And after that?', metadata: {'turn': 3})
    .options(const ChatOptions(maxTokens: 300))
    .call()
    .content();
```

Dart has no overloads, so Spring AI's `user(u -> u.text(...).param(...))`
is `user(text, params:, media:)`, `prompt(Prompt)` is `promptOf`, and
`system(Resource)` / `user(Resource)` are `systemResource` /
`userResource`.

### Templates and params

The system and user text are templates when `params` are given: `{name}`
is replaced by the value of `name` (a `null` value by nothing). Without
`params` the text goes to the model as it is, braces included. The text
of `prompt(text)` is a message, never a template.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String?> booksAbout(ChatClient chat) => chat
    .prompt()
    .user(
      'Five books about {topic}, for {reader}.',
      params: {'topic': 'the sea', 'reader': 'a ten-year-old'},
    )
    .call()
    .content();
```

- `\{` and `\}` are a literal `{` and `}`.
- A placeholder that no value fills is a `StateError` naming it, or stays
  as it is with `StTemplateRenderer(validation: TemplateValidation.keep)`.
- For a text full of braces, such as JSON, use other delimiters:
  `defaultTemplateRenderer(const StTemplateRenderer(start: '<', end:
  '>'))`, then write `<topic>`.
- `NoOpTemplateRenderer` changes nothing.

Templates on their own (`PromptTemplate`) are in
[Messages, templates and media](#messages-templates-and-media).

### Reading the answer

`call()` runs nothing yet: one of these methods runs the request through
the advisors and the model.

| `call()` then | Gives |
|---|---|
| `content()` | The text of the answer, or `null` |
| `chatResponse()` | The model's `ChatResponse`, or `null` when an advisor answered without the model |
| `chatClientResponse()` | A `ChatClientResponse`: the response and the advisors' context |
| `entity<T>({type, validateSchema, useProviderStructuredOutput})` | The answer as a value of `T` (see [Structured output](#structured-output)) |
| `entityWith(converter, {validateSchema, useProviderStructuredOutput})` | The answer as a `StructuredOutputConverter` reads it |
| `responseEntity<T>(...)` | A `ChatResponseEntity<T>`: the `response` and the `entity` |
| `responseEntityWith(converter, ...)` | The same with a converter |

`stream()` runs when the stream is listened to:

| `stream()` then | Gives |
|---|---|
| `content()` | The text as it is written, piece by piece (empty pieces left out) |
| `chatResponse()` | The model's responses, each with what is new; the last one has the finish reason and the usage |
| `chatClientResponse()` | The same with the advisors' context |

```dart
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> tellAStory(ChatClient chat) async {
  final pieces = chat.prompt('Tell a short story.').stream().content();
  await for (final piece in pieces) {
    stdout.write(piece); // each piece as soon as the model writes it
  }
}
```

A stream that the caller stops listening to cancels the model's HTTP
request at once (see [Advisors](#advisors)). A stream is never retried.

### The response, its finish reason and usage

A `ChatResponse` holds the generations (one, unless several were asked
for) and the metadata of the whole response:

| `ChatResponse` | |
|---|---|
| `results` / `result` | The generations / the first one, or `null` |
| `text` | The first generation's text, empty when there is none |
| `hasToolCalls` | Whether a generation asks for tool calls |
| `hasFinishReasonCategory(category)` | Whether a generation ended for a reason of that category |
| `metadata` | A `ChatResponseMetadata`: `id`, `model` (as the provider names it), `usage`, `rateLimit`, `values` |

A `Generation` has its `output`, an `AssistantMessage` (`text`,
`reasoning`, `toolCalls`, `media`, `parts`), and its `metadata`: the
provider's own `finishReason` (such as `end_turn`, `stop` or `length`;
`null` before the end of a stream), the same reason for every provider
as a `category`, and other `values` (OpenAI's `logprobs`, ...).

| `FinishReasonCategory` | When |
|---|---|
| `completed` | The model finished (`stop`, `end_turn`, a stop sequence) |
| `truncated` | Cut at the token limit or the context window (`length`, `max_tokens`) |
| `toolCall` | The model stopped to call tools |
| `filtered` | A safety filter or a refusal stopped it (`content_filter`, `safety`, `refusal`, a guard's refusal) |
| `other` | Another reason the provider gave |
| `unspecified` | No reason (a streamed piece before the end) |

`Usage` counts tokens (the units a model reads and writes; a provider
bills by them): `promptTokens` (cached ones included),
`completionTokens` (reasoning included), `totalTokens`,
`cacheReadInputTokens` and `cacheWriteInputTokens` (`null` when the
provider does not say), and `nativeUsage`, the provider's own object.
The usage of a call that ran tools is every round of the tool loop added
up. A stream's usage is in its last response. Streams, every call and
the totals: [How many tokens were spent](#how-many-tokens-were-spent).

`rateLimit` is an `AiRateLimit` (`requestsLimit`, `requestsRemaining`,
`requestsReset`, `tokensLimit`, `tokensRemaining`, `tokensReset`, each
`null` when not reported; `AiRateLimit.empty` when none). OpenAI's and
Anthropic's whole answers fill it from their headers; Anthropic's is an
`AnthropicRateLimit` with the input and output tokens on their own.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> essay(ChatClient chat) async {
  final response = await chat
      .prompt('A long essay on whales.')
      .call()
      .chatResponse();
  if (response == null) return; // an advisor answered without the model

  if (response.hasFinishReasonCategory(FinishReasonCategory.truncated)) {
    print('Cut at the token limit: ask for less, or raise maxTokens.');
  }
  final usage = response.metadata.usage;
  print('${usage.promptTokens} tokens in, ${usage.completionTokens} out');

  final limit = response.metadata.rateLimit;
  if (!limit.isEmpty) {
    print('${limit.tokensRemaining} tokens left, reset in ${limit.tokensReset}');
  }
  if (limit case final AnthropicRateLimit anthropic) {
    print('${anthropic.outputTokensRemaining} output tokens left');
  }
}
```

### What fails

| Thrown | When |
|---|---|
| `StateError: No ChatModel bean for the ChatClientBuilder: ...` | A `ChatClientBuilder` is injected and no provider is named in `spring.ai.model.chat` (the application itself starts without a chat model) |
| `NonTransientAiException` | The provider answered a 4xx (a wrong key, a model that does not exist, a bad request); not retried |
| `TransientAiException` | A 5xx, or a status of `spring.ai.retry.on-http-codes`, after the retries gave up |
| `NonTransientAiException: The OpenAI chat completion answered 200 without choices (content type [text/html], 5120 bytes)` | A success that is no answer: a page that answered in the provider's place, or a body without the field the model reads (`choices`, `output`, `content`, `steps`, Ollama's `message`). It names the status, the content type and the size, never the body; not retried |
| `NonTransientAiException: error: quota` (or a `TransientAiException`) | A success that carries an `error` (a gateway in front of the provider, say), read as the same error in a stream: a server error, an overload or a rate limit is a `TransientAiException`, retried; anything else a `NonTransientAiException` |
| `ResourceAccessException` | No answer at all, after the retries; also an address that is not allowed (see [Outgoing addresses](#outgoing-addresses)) |
| `GuardrailRefusalException` | `entity<T>()` on an answer a guard refused (`SafeGuardAdvisor`) |
| `ContentFilteredException` | `entity<T>()` on an answer a filter stopped that has no text or cannot be read |
| `StateError` | `entity<T>()` with no answer at all (`The model gave no answer to read as T`); a template placeholder without a value; two tools of one name |
| `ArgumentError` | `prompt(text)` with blank text |

For an error status, both AI exceptions read `HTTP <status> - <body>`
and hold the `RestClientResponseException` as their `cause`, with the
status, the headers and the body; for an `error` in a successful answer,
`<code>: <message>`, with the provider's error as their `cause`.

An answer whose generations are there and empty (`choices: []`, no
content blocks) is no error, as in Spring AI: the response has no
generations (`results` is empty, `text` is `''`; the Responses API and
Google GenAI give one generation without parts), and the model logs one
warning such as `No choices returned for the OpenAI chat completion of
gpt-6.1-terra`, never the prompt. A prompt Google blocked is a generation
of the kind `filtered`. So a caller tells the three apart:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String> reply(ChatClient chat, String question) async {
  try {
    final response = await chat.prompt(question).call().chatResponse();
    if (response == null) return 'An advisor answered without the model.';
    if (response.hasFinishReasonCategory(FinishReasonCategory.filtered)) {
      return 'The question was blocked.';
    }
    return response.text.isEmpty ? 'No answer: ask again.' : response.text;
  } on TransientAiException catch (e) {
    return 'The provider is busy (${e.message}): try again later.';
  } on NonTransientAiException catch (e) {
    return 'The request failed: ${e.message}';
  }
}
```

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.chat.client.enabled` | `true` | Whether the `ChatClientBuilder` bean (with its configurer and the tool loop bean) is made |
| `spring.ai.chat.client.tool-calling.enabled` | `true` | Whether each client runs tools itself |
| `spring.ai.chat.client.tool-calling.advisor-order` | `Ordered.highestPrecedence + 300` | The tool loop's place among the advisors |
| `spring.ai.chat.client.observations.log-prompt` | `false` | Logs the prompts of the client's calls; its code is in the build only when `true` |
| `spring.ai.chat.client.observations.log-completion` | `false` | Logs the answers; the same |

More: [ChatClient](https://farum-azula.org/components/spring-boot-starter-ai/chat-client).

## Messages, templates and media

A chat model is asked a `Prompt`: the messages of a conversation, oldest
first, and the options of the call. Each message holds its content as
**ordered parts** (text, reasoning, tool calls, tool results, files), as
in Spring AI 2.1: one string cannot hold a picture between two sentences,
or the signature a provider needs back with its reasoning. Templates make
a message's text from a text with `{name}` placeholders, written in code
or read from `lib/resources/`.

### Messages and parts

`Message` is a sealed class of four kinds. Each has its `messageType`,
its `parts`, its `metadata` (values for the application, never sent to
the model), `text` (its text parts joined) and `media` (its files).

`SystemMessage(text)` holds instructions for the whole conversation;
`UserMessage(text, {media})` or `UserMessage.parts(parts)` what the user
says, text and files only; `AssistantMessage(parts)` or
`AssistantMessage.text(text)` the model's message (`toolCalls`,
`hasToolCalls`, `reasoning`); `ToolResponseMessage(results)` the results
of the model's last tool calls (`responses`).

| Part | Holds |
|---|---|
| `TextPart(text)` | Text |
| `ReasoningPart(text, {payload})` | What a model thought before it answered (Anthropic's thinking, Gemini's thoughts, OpenAI's reasoning summary, DeepSeek's `reasoning_content`) |
| `ToolCallPart({id, name, arguments, partial, index, payload})` | A call of a tool, the arguments as JSON text; while an answer streams, a `partial` part is not a call yet |
| `ToolResultPart({id, name, result, content, isError, payload, attributes})` | The result of a call: a text `result`, or `content` of text and files |
| `MediaPart(media)` | A file |
| `UnknownPart(type, payload)` | A block of a kind this version does not know, kept so it goes back to the provider as it came |

A `payload` is an `OpaquePayload(provider, value)`: data of one provider
that goes back to it unchanged (another provider leaves it out). So a
model's reasoning goes back with
its signature to Anthropic, Gemini and Mistral AI, as its encrypted item
to OpenAI's Responses API, as `thinking` to Ollama and as
`reasoning_content` to DeepSeek, so a conversation with a thinking model
can go on after a tool call.

```dart
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String> compareCovers(
  ChatModel chatModel,
  Uint8List first,
  Uint8List second,
) async {
  final prompt = Prompt([
    SystemMessage('You describe book covers.'),
    UserMessage.parts([
      const TextPart('Compare the first cover'),
      MediaPart(Media.png(first)),
      const TextPart('with the second'),
      MediaPart(Media.png(second)),
    ]),
  ], options: const ChatOptions(maxTokens: 300));
  final response = await chatModel.call(prompt);
  return response.text;
}
```

With a `ChatClient`, the files are the `media` of the user text:
`chat.prompt().user('What is on this cover?', media:
[Media.png(cover)]).call().content()`.

A tool result may hold files too: `ToolResultPart(id: call.id, name:
call.name, content: [TextPart('The map'), MediaPart(Media.png(map))])`.
Anthropic, OpenAI's Responses API and Gemini send them as files; the
other providers send the result's text.

### Media

`Media` is a file inside a message: `Media.bytes(mimeType, bytes, {name,
id})`, `Media.uri(mimeType, uri, {name, id})` (the provider fetches it),
or `Media.png`, `Media.jpeg`, `Media.pdf`. The application never
downloads an address itself: it goes to the provider, or the request is
refused. Anthropic takes images, PDFs and plain text; OpenAI's Chat
Completions images, PDFs and audio (bytes); its Responses API images and
files, no audio; Google GenAI images, audio, video and documents; Ollama
images as bytes only; Mistral AI images, and documents by address;
DeepSeek images. Media a provider does not take is an `ArgumentError`
when the request is made (`Ollama takes the bytes of an image, not its
address`).

### Prompt

`Prompt(messages, {options})` or `Prompt.text(text, {options})`. It finds
`systemMessage` (the first), `userMessage` (the last),
`lastUserOrToolResponseMessage`, and makes changed copies:
`copyWith({messages, options})`, `augmentSystemMessage(augment)` (an empty
system message put first when there is none) and
`augmentUserMessage(augment)`. The prompt's options are
merged over the model's defaults (see [Chat options](#chat-options)).
`MessageAggregator.aggregate(stream)` gathers a stream of responses into
one, and `MessageAggregator.aggregating(stream, onComplete)` passes each
on and calls `onComplete` with the whole one when the stream ends (not
when it is cancelled).

### Templates

`PromptTemplate` is a text with `{name}` placeholders that becomes a
text, a message or a prompt. It is immutable: `copyWith` gives another.

`PromptTemplate` makes a `UserMessage` (with the media given to
`createMessage(values, media)`), `SystemPromptTemplate` a `SystemMessage`,
`AssistantPromptTemplate` an `AssistantMessage` (an example answer), and
`ChatPromptTemplate(templates)` one message per template, in order.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

void templates() {
  const template = PromptTemplate(
    'Five books about {topic}, {style}.',
    variables: {'style': 'short'}, // used when a call gives none
  );
  print(template.render({'topic': 'space'})); // the text
  print(template.createMessage({'topic': 'space'})); // a UserMessage
  print(template.create({'topic': 'space'})); // a Prompt

  final chat = ChatPromptTemplate([
    const SystemPromptTemplate('You recommend {genre} books.'),
    const PromptTemplate('Something for a {mood} evening'),
  ]);
  print(chat.create({'genre': 'science fiction', 'mood': 'calm'}));
}
```

A value that is a `Resource` is rendered as its text, read
synchronously (a URL or a Flutter asset is a `StateError`: read it
first).

### The renderer

What fills the placeholders is a `TemplateRenderer`. The default,
`StTemplateRenderer({start: '{', end: '}', validation:
TemplateValidation.fail})`, replaces `{name}` (a name is letters, digits,
`_` and `.`, not starting with a digit); `\{` and `\}` are literal
braces. A placeholder no value fills is a `StateError` naming it, or is
kept with `TemplateValidation.keep`; `StTemplateRenderer(start: '<',
end: '>')` leaves the braces of a JSON text alone (`<title>`).
`NoOpTemplateRenderer` changes nothing. Only StringTemplate's
substitution is ported (no conditions or loops), which is all Spring AI's
own templates use.

### Templates from resources

The files of `lib/resources/` are read with `resources:` locations on
every platform. Declaratively, inject the resource with `@Value` and make it the
client's system text, read once when the first request runs:

```text
# lib/resources/prompts/librarian.st
You are a librarian. You recommend {genre} books, two at most.
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class Recommender {
  Recommender(
    ChatClientBuilder builder,
    @Value('resources:prompts/librarian.st') Resource system,
  ) : chat = builder.defaultSystemResource(system).build();

  final ChatClient chat;

  Future<String?> recommend(String genre) => chat
      .prompt()
      .system('', params: {'genre': genre}) // keeps the text, fills {genre}
      .user('Something short')
      .call()
      .content();
}
```

Programmatically, `PromptTemplate.fromResource(resource, {variables,
renderer, encoding})` reads it at once and returns a
`Future<PromptTemplate>` (reading is asynchronous in Dart; an empty text
is an `ArgumentError`). `SystemPromptTemplate.fromResource` and
`AssistantPromptTemplate.fromResource` are the same.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class BookPrompts {
  BookPrompts(this.resources);

  final ResourcePatternResolver resources;

  Future<Prompt> recommendation(String topic) async {
    final template = await PromptTemplate.fromResource(
      resources.getResource('resources:prompts/recommend.st'),
    );
    return template.create({'topic': topic});
  }
}
```

### What fails

An `ArgumentError` for a user message part that is neither text nor a
file, for media a provider does not take, and for an empty template
resource; a `StateError` for a placeholder without a value.

More: [Messages and prompts](https://farum-azula.org/components/spring-boot-starter-ai/messages-and-prompts).

## Advisors

An advisor is something a `ChatClient` call goes through on its way to
the model and back: the tool loop, a memory that adds the conversation, a
retrieval that adds documents, a guard, a logger. Advisors run in order,
like aspects around a method: each one sees the request, passes it on (or
answers itself), and sees the response. Written once and set as a
client's default, an advisor is part of every request. It is Spring AI's
advisor API (`Advisor`, `CallAdvisor`, `StreamAdvisor`, `BaseAdvisor`);
the library hides the core's AOP `Advisor`, so an application that needs
both imports `spring_boot_dart` with a prefix.

### Adding advisors

Declaratively, a customizer bean gives every client the same advisors
(see [ChatClient](#chatclient)):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class AdvisorConfiguration {
  @Bean()
  ChatClientBuilderCustomizer guarded() => ChatClientBuilderCustomizer.of(
    (builder) => builder.defaultAdvisors([
      const SafeGuardAdvisor(['password', 'card number']),
      const SimpleLoggerAdvisor(),
    ]),
  );
}
```

Programmatically, one client gets them with `defaultAdvisors(...)`, and
one request with `advisors(advisors, params: {...})`, the `params` going
into the context the advisors share: `chat.prompt('Is Dune
here?').advisors([const HouseRules()], params: {'branch': 'north'})`
(`HouseRules` is written below).

### The chain and its order

A call's advisors are the client's defaults, then the request's, then the
tool loop when none of them is one. They are sorted by `order`, the
lowest first on the way in and last on the way out; advisors of one order
run the last given first, as in Spring AI. The model is the end of the
chain (`ChatModelCallAdvisor` or `ChatModelStreamAdvisor`, at
`Ordered.lowestPrecedence`).

| Advisor | Default order | |
|---|---|---|
| `SessionTurnAdvisor` | `Ordered.highestPrecedence + 200` | A session's turns (see [Sessions](#sessions)) |
| `ToolCallingAdvisor`, `ToolSearchToolCallingAdvisor` | `Ordered.highestPrecedence + 300` | The tool loop (see [Tools](#tools)) |
| `SessionMemoryAdvisor` | `Ordered.highestPrecedence + 1000` | A session's memory, inside the tool loop |
| `SafeGuardAdvisor`, `SimpleLoggerAdvisor`, `QuestionAnswerAdvisor`, `RetrievalAugmentationAdvisor` | `0` | A guard, a logger, retrieval (see [RAG](#rag)) |
| `StructuredOutputValidationAdvisor` | `Ordered.lowestPrecedence - 2000` | Checks an answer against its schema |

The tool loop's place matters: an advisor with a higher order (inside
the loop) sees every round of tool calls; one with a lower order
(outside) sees the whole loop once. A logger at `0` logs every round. A
chain has one `ToolAdvisor` at most. When a `MemoryAdvisor` runs inside
the loop, the client turns the loop's own history off and the memory
keeps every round. The format instructions of `entity<T>()` are added by
the model's advisor, at the end: a retrieval advisor searches with the
user's own text, a memory keeps it.

### The request, the response and the context

A call in the chain is a `ChatClientRequest` (the `prompt` and a
`context` the advisors share; `copyWith`, `withContext`), its answer a
`ChatClientResponse` (the model's `chatResponse`, `null` when an advisor
answered without the model, and the `context`); both immutable. The
client reads the context keys of `ChatClientAttributes` (the
`entity<T>()` format and schema) and `AdvisorParams`
(`enableNativeStructuredOutput`; `toolCallingAdvisorAutoRegister: false`,
no tool loop for this call).

### SafeGuardAdvisor and SimpleLoggerAdvisor

`SafeGuardAdvisor(sensitiveWords, {failureResponse, order})` answers with
its `failureResponse` instead of the model when a message of the prompt
holds one of the words (case ignored); the model is not called. The
default text is Spring AI's: `I'm unable to respond to that due to
sensitive content. Could we rephrase or discuss something else?`. The
answer's finish reason is `GuardrailRefusal.finishReason`
(`guardrailRefusal`, of the category `filtered`);
`GuardrailRefusal.isRefusal(response)` tells it, `entity<T>()` throws a
`GuardrailRefusalException`, and `responseEntity<T>()` gives no entity.

`SimpleLoggerAdvisor({requestToString, responseToString, order})` logs
each request and its whole response at debug level, in the logger
`spring.ai.chat.client.advisor` (`logging.level.spring.ai.chat.client.advisor:
debug`); on a stream the chunks pass as they come
and the whole response is logged when it ends. Prompts and answers are
in the log, so turn it on only where that may be logged.

### An advisor of your own

`BaseAdvisor` changes the request before the model (`before`) and the
response after it (`after`), for calls and streams alike; on a stream,
`after` runs on the responses that end it (`BaseAdvisor.isFinish`).
`name` is the class's name unless overridden; `order` is yours to give.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Adds the library's rules to the system text of every request.
final class HouseRules extends BaseAdvisor {
  const HouseRules();

  @override
  int get order => 100;

  @override
  ChatClientRequest before(ChatClientRequest request, AdvisorChain chain) {
    final branch = request.context['branch'] ?? 'main';
    return request.copyWith(
      prompt: request.prompt.augmentSystemMessage(
        (system) => system.copyWith(
          text: '${system.text}\nYou answer for the $branch branch.',
        ),
      ),
    );
  }

  @override
  ChatClientResponse after(ChatClientResponse response, AdvisorChain chain) =>
      response;
}
```

For full control implement `CallAdvisor` (and `StreamAdvisor` for
streams): call the rest of the chain with `chain.nextCall(request)`, or
answer yourself. An advisor that runs the rest more than once (a retry,
the tool loop) takes a fresh chain each time with `chain.copy(this)`.
`chain.callAdvisors` and `chain.streamAdvisors` list the chain in order.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Asks once more when the model answers with nothing.
final class AnswerInWords implements CallAdvisor {
  const AnswerInWords();

  @override
  String get name => 'AnswerInWords';

  @override
  int get order => 50;

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    final first = await chain.copy(this).nextCall(request);
    if ((first.chatResponse?.text ?? '').trim().isNotEmpty) {
      return first;
    }
    return chain.copy(this).nextCall(
      request.copyWith(
        prompt: request.prompt.augmentUserMessage(
          (user) => user.copyWith(text: '${user.text}\nAnswer in words.'),
        ),
      ),
    );
  }
}
```

Register it for every client with a customizer bean, as above; for one
client with `defaultAdvisors([const AnswerInWords()])`; for one request
with `advisors([const AnswerInWords()])`.

### Streaming and cancellation

A streamed call goes through the advisors that implement `StreamAdvisor`.
A streamed answer the caller stops listening to cancels the model's
request at once, through the tool loop, the logger, session and
observation advisors and the providers' decoders, not at the model's
next chunk (which may never come while the request keeps running and is
billed). A cancel while the tool loop gathers a round runs none of its
tools.

Your advisor keeps that by transforming the stream it gets, such as
`chain.nextStream(request).map(...)`: `map`, `where`, `expand` and
`handleError` pass a cancel on at once; an `async*` function reading it
with `await for` holds it until its next event.

### What fails

Two `ToolAdvisor`s among a call's advisors are a `StateError: At most one
ToolAdvisor is allowed in the advisor chain, but found 2: [...]`;
`entity<T>()` on a `SafeGuardAdvisor` refusal is a
`GuardrailRefusalException`.

The deprecated `ChatMemory` advisors are not ported: the session
advisors replace them (see [Sessions](#sessions)).

More: [Advisors](https://farum-azula.org/components/spring-boot-starter-ai/advisors).

## Chat options

`ChatOptions` are the settings of a call that every chat model
understands: the model, how long and how random the answer may be, the
tools it may call. Each provider's options (`AnthropicChatOptions`,
`OllamaChatOptions`, ...) add what only that provider has. Most calls
share them (`application.yml`); a call that needs more says so itself.
Options are immutable, set in three places and merged, the most specific
winning.

### The portable options

| Option | |
|---|---|
| `model` | The model, such as `claude-sonnet-5-5` |
| `maxTokens` | The most tokens of the answer |
| `temperature` | How random the answer is, usually 0 to 1 (or 2) |
| `topP` | Nucleus sampling: only the most likely tokens whose probabilities add up to it |
| `topK` | Only the `topK` most likely tokens |
| `stopSequences` | Texts that end the answer |
| `frequencyPenalty`, `presencePenalty` | How much a repeated token, or one that appeared at all, is penalized |
| `toolCallbacks` | The tools the model may call (the client puts its tools here) |
| `toolContext` | Values given to every tool call, never sent to the model |

`null` leaves a value to the model's defaults: an unset value is not
sent. Options are made with their `const` constructor, or with
`ChatOptions.builder()`. `mutate()` gives a builder holding the options;
on a provider's options its `build()` gives that provider's type, its own
settings kept.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

void options() {
  final options = ChatOptions.builder()
      .model('claude-sonnet-5-5')
      .maxTokens(1024)
      .stopSequences(['THE END'])
      .build();
  final shorter = options.mutate().maxTokens(256).build();

  const deep = AnthropicChatOptions(model: 'claude-sonnet-5-5', effort: 'high');
  final brief = deep.mutate().maxTokens(300).build(); // still Anthropic's
  print([shorter, brief]);
}
```

### Where options come from

From the least to the most specific:

1. **The model's defaults**, from `spring.ai.<provider>.chat.*`;
2. **The client's defaults**, `ChatClientBuilder.defaultOptions(...)`;
3. **The request's options**, `options(...)`, or the options of the
   `Prompt` given to `promptOf` or to `chatModel.call`.

Declaratively, the model's defaults are properties:

```yaml
spring:
  ai:
    ollama:
      chat:
        model: qwen3:8b
        temperature: 0.2
        num-ctx: 8192
```

Programmatically, a client's defaults and a request's own options:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class Summaries {
  Summaries(ChatClientBuilder builder, this.chatModel)
    : chat = builder
          .defaultOptions(const OllamaChatOptions(temperature: 0, numCtx: 4096))
          .build();

  final ChatClient chat;
  final ChatModel chatModel;

  /// One call with more room and no thinking.
  Future<String?> longSummary(String title) => chat
      .prompt('A long summary of $title.')
      .options(
        const OllamaChatOptions(
          maxTokens: 2000,
          think: OllamaThinkOption.disabled,
        ),
      )
      .call()
      .content();

  /// The model called directly: its defaults still merge under the prompt's.
  Future<String> lighthouses() async {
    final response = await chatModel.call(
      Prompt.text(
        'Name three lighthouses.',
        options: const ChatOptions(temperature: 1, maxTokens: 120),
      ),
    );
    return response.text;
  }
}
```

The merge (`mergedWith(over)`): a value `over` sets wins and a `null`
keeps the one below; the stop sequences of both, each once; the tools of
both, `over`'s replacing one of the same name; the tool contexts merged,
`over`'s values winning. A provider's options keep their own settings
whatever is below or above them: Anthropic's thinking in a request
reaches Anthropic over a client's portable defaults, which fill what the
request leaves unset.

### Each provider's options

| Options | Not sent (a warning once where noted) | Provider's own structured output |
|---|---|---|
| `AnthropicChatOptions` | `temperature`, `topP`, `topK` (the Messages API version refuses them; warning) | yes |
| `OpenAiChatOptions` | `topK` (a compatible server that has one gets it through `extraBody`) | yes |
| `OpenAiResponsesChatOptions` | `topK`, `stopSequences`, the penalties (warning) | yes |
| `GoogleGenAiChatOptions` | `temperature`, `topP`, `topK`, the penalties (warning) | yes |
| `OllamaChatOptions` | none (`maxTokens` is `num_predict`, `stopSequences` is `stop`) | yes (`format`) |
| `MistralAiChatOptions` | `topK` (warning) | yes |
| `DeepSeekChatOptions` | the penalties, `topK` (warning) | no (JSON mode only) |

A provider's options are read by its own model only; another model reads
their portable settings. Options that take the answer's JSON Schema
implement `StructuredOutputChatOptions` (see
[Structured output](#structured-output)). Each provider's own options
are in its section, from [Anthropic](#anthropic) on.

More: [Chat options](https://farum-azula.org/components/spring-boot-starter-ai/options).

## Chat models and choosing a provider

A **chat model** is the object that talks to one provider's API: it
turns a `Prompt` into that provider's HTTP request and its answer back
into a `ChatResponse`. Each provider has one (`AnthropicChatModel`,
`OpenAiChatModel`, `OllamaChatModel`, ...), and all of them implement
the same interface, `ChatModel`, so everything built on top (the
`ChatClient`, advisors, tools, structured output) works with any of
them.

You choose the providers with `spring.ai.model.chat`, and that choice
is a **build switch**: the generator reads it when `build_runner` runs
and compiles in only the providers it names. Shipping the code of six
providers you never call makes the build larger and the attack surface
wider, and in a Flutter app every byte is downloaded by every user.

### ChatModel

| `ChatModel` | |
|---|---|
| `call(prompt)` | The whole answer: a `Future<ChatResponse>` |
| `stream(prompt)` | The answer as it is written: each `ChatResponse` holds what is new (a piece of text, of reasoning, of a tool call), the last one why it ended and the usage |
| `defaultOptions` | The options a prompt's own options are merged over (see [Chat options](#chat-options)) |

A model runs no tools (as in Spring AI 2.x): when it asks for tool
calls, its answer holds them (`ChatResponse.hasToolCalls`), and the
`ChatClient`'s tool loop runs them and asks again (see [Tools](#tools)).
A call is retried by the `retryTemplate` bean; a stream is never
retried. The `ChatResponse` (generations, finish reason, usage, rate
limits) is described in [ChatClient](#chatclient).

Any bean can take the `ChatModel` and call it directly, without a
client (`await model.call(Prompt([UserMessage('Hello')]))`); the
[DeepSeek](#deepseek) example does.

### The providers

| `spring.ai.model.chat` | Bean | Class | Options | Properties |
|---|---|---|---|---|
| `anthropic` | `anthropicChatModel` | `AnthropicChatModel` | `AnthropicChatOptions` | `spring.ai.anthropic.*` |
| `openai` | `openAiChatModel` | `OpenAiChatModel` (Chat Completions) | `OpenAiChatOptions` | `spring.ai.openai.*`, `.chat.*` |
| `openai` with `spring.ai.openai.chat.api: responses` | `openAiResponsesChatModel` | `OpenAiResponsesChatModel` | `OpenAiResponsesChatOptions` | `spring.ai.openai.*`, `.responses.*` |
| `google-genai` | `googleGenAiChatModel` | `GoogleGenAiChatModel` | `GoogleGenAiChatOptions` | `spring.ai.google.genai.*` |
| `ollama` | `ollamaChatModel` | `OllamaChatModel` | `OllamaChatOptions` | `spring.ai.ollama.*` |
| `mistral` | `mistralAiChatModel` | `MistralAiChatModel` | `MistralAiChatOptions` | `spring.ai.mistralai.*` |
| `deepseek` | `deepSeekChatModel` | `DeepSeekChatModel` | `DeepSeekChatOptions` | `spring.ai.deepseek.*` |

Each provider is an HTTP service client (`@HttpExchange`) of a group of
its own, set from its properties; its API client is a bean too
(`anthropicApi`, `openAiApi`, `ollamaApi`, ...), which an application
may replace with a `@Primary` bean that delegates to it. Every chat
model needs its model name (`spring.ai.<provider>.chat.model`, or the
prompt's `model` option): no provider has a default chat model, so nothing is
billed to a model you did not choose.

### The build switches

The generator reads these properties when `build_runner` runs, from
`application.yml` or `application.properties` **without a profile**,
and compiles in only the modules they name. At run time the same
properties are the modules' conditions. A provider, an API, an encoding
or a feature they do not name is no code (and no data) at all.

| Property | Values | Puts in the build |
|---|---|---|
| `spring.ai.model.chat` | `anthropic`, `openai`, `google-genai`, `ollama`, `mistral`, `deepseek`; one or a list | Each provider's chat model |
| `spring.ai.openai.chat.api` | `chat-completions` (default), `responses` | OpenAI's model on that API only |
| `spring.ai.model.embedding` | `openai`, `ollama`, `mistral`, `supabase` | The embedding model ([Embeddings](#embeddings)) |
| `spring.ai.model.embedding.text` | `google-genai` | Google's text embedding model |
| `spring.ai.model.image` | `openai`, `google-genai` | The image model ([Images, audio and moderation](#images-audio-and-moderation)) |
| `spring.ai.model.audio.transcription` | `openai`, `google-genai` | The transcription model |
| `spring.ai.model.audio.speech` | `openai`, `google-genai` | The speech model |
| `spring.ai.model.moderation` | `openai`, `mistral` | The moderation model |
| `spring.ai.model.decision` | `openai`, `ollama`, `systemone`; one or a list | Each provider's decision model ([Decisions](#decisions)) |
| `spring.ai.model.ocr` | `mistral` | Mistral AI's OCR API |
| `spring.ai.tokenizer.encoding` | `cl100k_base`, `o200k_base`, `bert_base_uncased` | The `Tokenizer` and its data ([Tokenizer](#tokenizer)) |
| `spring.ai.session.enabled` | `true` | The `SessionService` ([Sessions](#sessions)); with `spring.ai.session.repository.jdbc.enabled: true`, the JDBC repository |
| `spring.ai.mcp.server.enabled` | `true` | The MCP server ([MCP server](#mcp-server)); then `spring.ai.mcp.server.stdio: true` for stdin and stdout |
| `spring.ai.mcp.client.enabled` | `true` | The MCP clients ([MCP client](#mcp-client)) |
| `spring.ai.chat.client.tool-search-advisor.enabled` | `true` | Tool search; `tool-index-type: lucene` or `decision` adds that index ([Tools](#tools)) |
| `spring.ai.chat.observations.log-prompt`, `log-completion`, `include-error-logging`; `spring.ai.chat.client.observations.log-prompt`, `log-completion`; `spring.ai.vectorstore.observations.log-query-response` | `true` | The handler that logs that content ([Observations](#observations-logging-and-retries)) |

A switch set only in `application-<profile>.yml`, or in a document
limited by `spring.config.activate.on-profile`, leaves its module out of
the build, with a warning: a profile is chosen when the application
starts, after the build. Name every module you use in the first
document of `application.yml`, and switch off at run time, in the
profiles that do not use them, the ones that act on their own:

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: ollama
    mcp:
      server:
        enabled: true          # in the build
---
spring:
  config:
    activate:
      on-profile: '!mcp-server'
  ai:
    mcp:
      server:
        enabled: false         # off at run time in every other profile
```

### Several models

`spring.ai.model.chat` takes a list; each provider named is a
`ChatModel` bean:

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: [anthropic, ollama]
    anthropic:
      api-key: ${ANTHROPIC_API_KEY}
      chat:
        model: claude-sonnet-5-5
    ollama:
      chat:
        model: qwen3:8b
```

With several chat models, the `ChatClientBuilder` bean is made on the
`@Primary` one; without one, injecting a builder fails with an error
naming the models. Declaratively, build a client per model with the
configurer (it applies the application's customizers), and inject each
one by its name, such as `@Qualifier('localChat') ChatClient chat`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class ChatClients {
  @Bean()
  ChatClient cloudChat(
    ChatClientBuilderConfigurer configurer,
    @Qualifier('anthropicChatModel') ChatModel model,
  ) => configurer.configure(ChatClient.builder(model)).build();

  @Bean()
  ChatClient localChat(
    ChatClientBuilderConfigurer configurer,
    @Qualifier('ollamaChatModel') ChatModel model,
  ) => configurer.configure(ChatClient.builder(model)).build();
}
```

Or make one of them primary, so the builder bean works again: declare
your own bean of that provider's model type with `@Primary()`, made in
code from the provider's API bean and properties
(`OllamaChatModel(api, properties.chat.toOptions(), mapper)`); it
replaces the starter's.

Several models of **one** provider need no more beans: a request names
its model in its options (`.options(const OllamaChatOptions(model:
'qwen3:1.7b'))`).

### A model of your own

Any `ChatModel` bean is a chat model: a local engine, your own backend,
a model in a test. `StreamAggregatingChatModel` writes `call` as the
stream gathered into one response, for an engine that only streams:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class EchoModel with StreamAggregatingChatModel implements ChatModel {
  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Stream<ChatResponse> stream(Prompt prompt) => Stream.value(
    ChatResponse([
      Generation(
        AssistantMessage.text('You said: ${prompt.userMessage?.text}'),
        metadata: const ChatGenerationMetadata(finishReason: 'stop'),
      ),
    ]),
  );
}
```

Without `spring.ai.model.chat`, such a bean is the only chat model and
the builder bean uses it; with a provider too, mark the main one
`@Primary()`. See also [Local models](#local-models).

### What fails

| When | What happens |
|---|---|
| No chat model, and a `ChatClientBuilder` is injected | `StateError: No ChatModel bean for the ChatClientBuilder: ...` (see [ChatClient](#chatclient)). Without a chat model the application itself starts (embeddings alone, an MCP server alone) |
| Several chat models, none `@Primary`, and a builder is injected | The start fails, naming the candidate models |
| A model without a name | Its first call fails, naming the property, such as `No Ollama model: set spring.ai.ollama.chat.model (such as qwen3:8b) or the prompt's model option` |
| A build switch only in a profile's file | Its module is not in the build; the generator warns |

Every `spring.ai.model.*` key defaults to none: nothing is in the build
until named.

More: [Chat models](https://farum-azula.org/components/spring-boot-starter-ai/models).

## Providers

Each provider is switched on by naming it in `spring.ai.model.chat`;
its defaults come from `spring.ai.<provider>.chat.*`, and a request
overrides them with the provider's options class. Every provider
streams, and its calls are retried by `spring.ai.retry.*`.

### Anthropic

Claude on the Messages API (`AnthropicApi`, version `2026-10-21`), as
the `anthropicChatModel` bean. Claude thinks before it answers
(extended thinking), caches long prompts, cites documents, searches the
web and runs Agent Skills; each is an option. The keys are Spring AI's
(`spring.ai.anthropic.timeout`, `custom-headers`, `chat.*`).

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: anthropic
    anthropic:
      api-key: ${ANTHROPIC_API_KEY}
      chat:
        model: claude-sonnet-5-5   # required: there is no default model
        thinking:
          type: adaptive
        output-config:
          effort: medium
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> readingPlan(ChatClient chat) async {
  final answer = await chat
      .prompt('Plan a reading list for a month of science fiction.')
      .options(
        const AnthropicChatOptions(
          thinking: AnthropicThinking.adaptive(display: 'summarized'),
          effort: 'high',
          maxTokens: 8000,
        ),
      )
      .call()
      .chatResponse();
  print(answer?.result?.output.reasoning); // the thinking's summary
  print(answer?.text);
}
```

`AnthropicChatOptions` also has the end user's `metadata`, `toolChoice`,
`outputSchema` (structured output), per-request `httpHeaders`,
`serviceTier` and `inferenceGeo`; `temperature`, `topP` and `topK` are
not sent (this API version refuses them). Images and PDFs go too.
Thinking goes back with its signature, a block of an unknown kind as it
came. A whole answer's rate limits are an `AnthropicRateLimit`.

**Sessions and thinking.** Anthropic binds each thinking block to
everything before it: a block sent back after that changed is refused
with a 400 (Claude Fable 5.2, Mythos 5.1 and 5.2; possibly the other
models with preserved thinking). A session's compaction or window
changes what came before, so those messages are marked
(`AssistantMessage.historyChanged`) and Anthropic's request leaves their
thinking out. See [Sessions](#sessions).

**The prompt cache.** Anthropic keeps what it read of a long prompt for
five minutes (or an hour), so the next request that starts the same way
reads only the rest, sooner and for less. It caches up to the
breakpoints a request places, 4 at most. The strategy is `none` (the
default), `tools-only`, `system-only`, `system-and-tools` or
`conversation-history`; `AnthropicCacheOptions` also sets the time to
live and the shortest content per message type. The tokens read from the
cache are `Usage.cacheReadInputTokens`.

```yaml
spring.ai.anthropic.chat.cache-options:
  strategy: system-and-tools
  message-type-ttl:
    system: one-hour
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

const cached = AnthropicChatOptions(
  cacheOptions: AnthropicCacheOptions(
    strategy: AnthropicCacheStrategy.systemAndTools,
    messageTypeTtl: {MessageType.system: AnthropicCacheTtl.oneHour},
  ),
);
```

**Anthropic's web search** runs on Anthropic's servers, sent as
`web_search_20260318`; its results are in the metadata
`web-search-results`. From `web_search_20260209` on, the search runs
from code the model writes, which filters the results first (dynamic
filtering, `allowed_callers` defaulting to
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
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

const options = AnthropicChatOptions(
  webSearchTool: AnthropicWebSearchTool(allowedCallers: ['direct'], maxUses: 3),
);
```

**Citations and Agent Skills.** `citationDocuments`
(`AnthropicCitationDocument.plainText`, `.pdf`, `.customContent`) are
documents the model cites; the metadata holds `citations`. Agent Skills
make documents in a code execution container, up to 8 a request
(options only): `AnthropicChatOptions(skillContainer:
AnthropicSkillContainer.of(['xlsx', 'reading-report']))`. No
`anthropic-beta` is sent for them: Skills, the Files API and the code
execution are out of beta on the Claude API.

**The key.** `x-api-key`: an `anthropicApiKey` bean, else
`spring.ai.anthropic.api-key`, else `ANTHROPIC_API_KEY`; without one, an OAuth
token in `ANTHROPIC_AUTH_TOKEN` goes as `Authorization: Bearer` with the
`anthropic-beta` OAuth needs (`oauth-2025-04-20`), as Anthropic's SDKs
send them. The variables are read only for `https://api.anthropic.com`
(see [API keys](#api-keys)).

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.anthropic.base-url` | `https://api.anthropic.com` | Else `ANTHROPIC_BASE_URL` |
| `spring.ai.anthropic.timeout` | 60 seconds | Waiting for the server without a byte |
| `spring.ai.anthropic.custom-headers.*` | none | Headers of every call |
| `spring.ai.anthropic.chat.model` | none (required) | Such as `claude-sonnet-5-5` |
| `spring.ai.anthropic.chat.max-tokens` | `4096` | The most tokens of an answer |
| `spring.ai.anthropic.chat.cache-options.strategy` | `none` | Where the cache breakpoints go |
| `spring.ai.anthropic.chat.web-search-tool.*` | none (off) | `allowed-callers`, `allowed-domains`, `max-uses`, `user-location.*` |

More: [Anthropic](https://farum-azula.org/components/spring-boot-starter-ai/providers/anthropic).

### OpenAI

Two chat APIs, on `OpenAiApi`, picked by the build switch
`spring.ai.openai.chat.api`: `chat-completions` (the default,
`OpenAiChatModel`, `spring.ai.openai.chat.*`), which every compatible
server copies, or `responses` (`OpenAiResponsesChatModel`,
`spring.ai.openai.responses.*`). `gpt-6-astra`, `gpt-6.1-sol`,
`gpt-6.1-terra`, `gpt-6.2-astra` and `gpt-6.2-sol` call tools only on
the Responses API; `gpt-6-sol` and `gpt-6-luna` on Chat Completions only
with `reasoning-effort: none`.

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: openai
    openai:
      api-key: ${OPENAI_API_KEY}
      chat:
        api: responses          # or chat-completions, the default
      responses:
        model: gpt-6.1-terra    # chat.model on Chat Completions
        hosted-tools:
          web-search:
            enabled: true
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String?> openingHours(ChatClient chat) => chat
    .prompt('What changed in the city library opening hours this year?')
    .options(
      OpenAiResponsesChatOptions(
        reasoningEffort: 'low',
        hostedTools: [
          const WebSearchTool(allowedDomains: ['library.example']),
          RemoteMcpTool('catalog', serverUrl: 'https://mcp.library.example/mcp'),
        ],
      ),
    )
    .call()
    .content();
```

**Chat Completions** (`OpenAiChatOptions`) takes every option of Spring
AI's: tools with the tool choice and strict schemas, images, audio and
PDFs, reasoning effort, structured output, seed, logit bias, log
probabilities, `n`, audio answers, verbosity, `user`, `metadata`, stream
options, and `extraBody` for a server's own parameters. Earlier
reasoning goes back unless `replay-reasoning-content: false` (which
Groq needs). A whole answer's rate limits are in
`ChatResponseMetadata.rateLimit`.

**The Responses API** is always stateless (`store: false`, the
reasoning's encrypted content asked for and sent back), its first system
message the `instructions`. It takes PDFs and other files, the tool
choice, strict function tools (`strict: true`: each schema made strict,
as for Chat Completions), `include`, `truncation`, `verbosity`,
`metadata` and the tools OpenAI runs on its servers (`WebSearchTool`, `FileSearchTool`,
`CodeInterpreterTool`, `RemoteMcpTool`, `ImageGenerationTool`,
`hosted-tools.*`), whose calls come back as `UnknownPart`s.

**The connection.** Each OpenAI model (chat, Responses, embedding,
image, transcription, speech, moderation, decision) has its own
`base-url`, `api-key`, `timeout`, `custom-headers` and Foundry settings,
each one not set taken from `spring.ai.openai.*`; the address not set,
`AZURE_OPENAI_BASE_URL`, else `OPENAI_BASE_URL`. The key not set,
`OPENAI_API_KEY`, only for OpenAI's own base URL.

**OpenAI connection details.** Declarative, the properties:

```yaml
spring.ai.openai:
  base-url: https://gateway.example/openai/v1
  api-key: ${OPENAI_API_KEY}
```

Programmatic, an `OpenAiConnectionDetails` bean (as Spring AI 2.1's),
read by every OpenAI model in place of `spring.ai.openai.base-url` and
`api-key` (a model's own still win); a `null` leaves it to the
environment, a blank key sends none:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// The company's AI gateway, learned when the application starts.
@Component()
class Gateway {
  Gateway(Environment environment)
    : openAiUrl = environment.getProperty('GATEWAY_OPENAI_URL'),
      openAiKey = environment.getProperty('GATEWAY_TOKEN');

  final String? openAiUrl;
  final String? openAiKey;
}

@Configuration()
class GatewayConfiguration {
  @Bean()
  OpenAiConnectionDetails openAiConnectionDetails(Gateway gateway) =>
      OpenAiConnectionDetails.of(
        baseUrl: gateway.openAiUrl,
        apiKey: gateway.openAiKey,
      );
}
```

**Microsoft Foundry** (Azure OpenAI): `microsoft-foundry: true`, or a
base URL on `openai.azure.com` or `cognitiveservices.azure.com`, a
`microsoft-deployment-name` or a `microsoft-foundry-service-version`
(`2024-10-21` unless set). The key goes as `api-key`
(`MICROSOFT_FOUNDRY_API_KEY` from the environment, never
`OPENAI_API_KEY`). Spring AI's Azure `credential` is not supported: a
key or an `openAiApiKey` bean is. Without a base URL it fails at start:
`Base URL must be provided for Microsoft Foundry`.

**GitHub Models**: `git-hub-models: true` (base URL
`https://models.github.ai/inference`), the key `GITHUB_TOKEN`; it has no
Responses API (`GitHub Models does not support the OpenAI Responses
API` at start).

**Other models**, each built with its selector: `OpenAiEmbeddingModel`
(`/embeddings`, `spring.ai.model.embedding: openai`), `OpenAiImageModel`
(`/images/generations`, `spring.ai.model.image`),
`OpenAiAudioTranscriptionModel` (a multipart upload to
`/audio/transcriptions`, streamed too; `spring.ai.model.audio.transcription`),
`OpenAiAudioSpeechModel` (`/audio/speech`, the bytes or a stream of
them; `spring.ai.model.audio.speech`), `OpenAiModerationModel`
(`/moderations`, `spring.ai.model.moderation`) and `OpenAiDecisionModel`
(the Decisions API, `spring.ai.model.decision`).

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.openai.base-url` | `https://api.openai.com/v1` | With the API's version |
| `spring.ai.openai.api-key` | none | `Authorization: Bearer` (`api-key` on Foundry) |
| `spring.ai.openai.timeout` | 60 seconds | Waiting for the server without a byte |
| `spring.ai.openai.chat.api` | `chat-completions` | Or `responses` (build switch) |
| `spring.ai.openai.chat.model` / `responses.model` | none (required) | Else `spring.ai.openai.model` |
| `spring.ai.openai.chat.store` | none (not sent) | The Responses API always sends `false` |
| `spring.ai.openai.responses.hosted-tools.*.enabled` | `false` | `web-search`, `code-interpreter`, `image-generation` |

More: [OpenAI](https://farum-azula.org/components/spring-boot-starter-ai/providers/openai).

### Google GenAI

Gemini on Google's Interactions API (`GoogleGenAiApi`, on `v1`), as the
`googleGenAiChatModel` bean; Vertex AI is not possible yet. Thoughts go
back with their signatures; thinking level, tools and the tool choice,
Google Search grounding, images, audio, video and PDFs, structured
output (`response-schema` too), safety settings and billing labels are
options. Server-side tools' steps go back as they came and are in the
message metadata `serverSideToolInvocations`; the usage has Google's
counts unless `include-extended-usage-metadata: false`; `store` is
`false` unless asked. Temperature, top-k and top-p are not sent.

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: google-genai
    google:
      genai:
        api-key: ${GEMINI_API_KEY}   # no variable is read unless named here
        chat:
          model: gemini-3.8-flash
          thinking-level: low
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

const grounded = GoogleGenAiChatOptions(
  thinkingLevel: GoogleGenAiThinkingLevel.medium,
  googleSearchRetrieval: true,
  labels: {'team': 'reading-room'},
);
```

No `Api-Revision` header is sent: Google ignores it since the legacy
schema went (8 June 2026), and a browser's preflight that names it is
refused, so a Flutter web build sends only `content-type` and
`x-goog-api-key`.

**Other models.** `GoogleGenAiTextEmbeddingModel` (`embedContent`,
`batchEmbedContents`), built with `spring.ai.model.embedding.text:
google-genai`. On `generateContent` (`v1beta`), each with its selector
naming `google-genai`: `GoogleGenAiImageModel` (the Gemini image models,
`spring.ai.model.image`), `GoogleGenAiTranscriptionModel` (the audio
inline, `spring.ai.model.audio.transcription`) and
`GoogleGenAiTextToSpeechModel` (Gemini-TTS: a voice, a replicated voice
or two speakers, WAV or raw PCM; `spring.ai.model.audio.speech`).

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.google.genai.api-key` | none | Sent as `x-goog-api-key` |
| `spring.ai.google.genai.base-url` | `https://generativelanguage.googleapis.com/v1` | `/interactions` is added. The image, transcription and speech models take their own `base-url` first, then this one when it is set, else `.../v1beta` |
| `spring.ai.google.genai.chat.model` | none (required) | Such as `gemini-3.8-flash` |
| `spring.ai.google.genai.chat.google-search-retrieval` | none (off) | Grounding in Google Search |
| `spring.ai.google.genai.chat.store` | `false` | Whether Google keeps requests and answers |

More: [Google GenAI](https://farum-azula.org/components/spring-boot-starter-ai/providers/google-genai).

### Ollama

[Ollama](https://ollama.com) runs models on your machine (`/api/chat`,
`OllamaApi`), or on Ollama's cloud with `spring.ai.ollama.api-key`; the
bean is `ollamaChatModel`. A local model costs nothing per token and
keeps every prompt on your machine, and it is the provider the starter
is tested live on. Thinking goes back, with `think` levels; tools,
images (bytes only), and the answer's schema as `format` (`json` or a
schema); every runtime option of Spring AI 2.1 (`num_ctx`, `seed`,
`mirostat` and the rest), sent only when set. Its `application.yml` is
the [Quick start](#quick-start)'s; a request's options in code:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

const deepThought = OllamaChatOptions(
  think: OllamaThinkOption.high,
  numCtx: 16384,
);
```

Nothing is downloaded unless asked: the model is pulled at startup only
when `spring.ai.ollama.init.pull-model-strategy` says so (`never`,
`when-missing`, `always`); a failed pull fails the start, and so does a
model list without `models` (`The Ollama model list answered 200 without
models ...`: no list is not a missing model). In code, each model has its
`OllamaModelManager` (`modelManager`: `isModelAvailable`, `pullModel`,
`deleteModel`).

**Other models.** `OllamaEmbeddingModel` (`/api/embed`), built with
`spring.ai.model.embedding: ollama`; `OllamaDecisionModel` on
`/v1/systemone`, the System One protocol (`SystemOneDecisionMapper`),
built with `spring.ai.model.decision: ollama` (see
[Decisions](#decisions)).

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.ollama.base-url` | `http://localhost:11434` | Ollama's cloud is `https://ollama.com` |
| `spring.ai.ollama.chat.model` | none (required) | Such as `qwen3:8b` |
| `spring.ai.ollama.chat.think` | none (the model's) | `true`, `false` or a level |
| `spring.ai.ollama.chat.keep-alive` | none (Ollama's `5m`) | How long the model stays loaded |
| `spring.ai.ollama.init.pull-model-strategy` | `never` | When models are pulled |
| `spring.ai.ollama.init.timeout` | 5 minutes | A pull's wait for its next progress line |

More: [Ollama](https://farum-azula.org/components/spring-boot-starter-ai/providers/ollama).

### Mistral AI

Mistral AI on `/v1/chat/completions` (`MistralAiApi`), as the
`mistralAiChatModel` bean: thinking sent back with its signature, tools
(the application's own too, `chat.tools`) and the tool choice, images
and documents, reasoning effort, the safety prompt (off unless set),
seed, `n`, structured output; chunks of an unknown kind go back as they
came; no `top_k` (Mistral has none). Only what is set is sent.

```yaml
spring:
  ai:
    model:
      chat: mistral
    mistralai:
      api-key: ${MISTRAL_API_KEY}
      base-url: https://api.eu.mistral.ai   # data kept in the EU
      chat:
        model: mistral-large-4-0
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

const careful = MistralAiChatOptions(
  reasoningEffort: 'high',
  toolChoice: MistralAiToolChoice.auto,
  randomSeed: 42,
);
```

**Other models.** `MistralAiEmbeddingModel` (`/v1/embeddings`, `float`
or `base64`; `spring.ai.model.embedding: mistral`),
`MistralAiModerationModel` (`/v1/moderations`;
`spring.ai.model.moderation: mistral`) and `MistralOcrApi` (`/v1/ocr`,
the bean `mistralOcrApi`: Markdown per page, the images found;
`spring.ai.mistralai.ocr.*`, built with `spring.ai.model.ocr: mistral`).
Keys: `spring.ai.mistralai.api-key` (or `chat.api-key`); the base URL
`https://api.mistral.ai` by default.

More: [Mistral AI](https://farum-azula.org/components/spring-boot-starter-ai/providers/mistral-ai).

### DeepSeek

DeepSeek in OpenAI's format (`DeepSeekApi`), as the `deepSeekChatModel`
bean. `reasoning_content` is read back and sent back (DeepSeek needs it
after a tool call); thinking and its effort, tools (the application's
own too) and the tool choice, images, JSON mode and log probabilities
are options (the tool choice also a property, `chat.tool-choice`:
`auto`, `none` or `required`, sent only with tools); the penalties and
top-k are not sent. Chat prefix
completion (DeepSeek's beta) goes to `/beta` for a last
`AssistantMessage` marked `DeepSeekChatModel.prefixMetadataKey`; both
paths are properties (`chat.completions-path`, `chat.beta-prefix-path`).

```yaml
spring:
  ai:
    model:
      chat: deepseek
    deepseek:
      api-key: ${DEEPSEEK_API_KEY}   # base-url: https://api.deepseek.com
      chat:
        model: deepseek-flash
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String> quickSort(DeepSeekChatModel model) async {
  final response = await model.call(
    Prompt([
      UserMessage('Write a quick sort in Python.'),
      AssistantMessage.text(
        'def quick_sort(items):',
        metadata: {DeepSeekChatModel.prefixMetadataKey: true},
      ),
    ], options: const DeepSeekChatOptions(thinking: DeepSeekThinking.disabled)),
  );
  return response.text;
}
```

More: [DeepSeek](https://farum-azula.org/components/spring-boot-starter-ai/providers/deepseek).

### OpenAI-compatible servers

Groq, LM Studio, vLLM, Ollama's `/v1`, Docker Model Runner or a
company's gateway: each is the `openai` provider with its `base-url`
(with the API's version), the same model, options and tools. The
environment's `OPENAI_API_KEY` never goes there: set its key by hand.

```yaml
spring:
  ai:
    model:
      chat: openai
    openai:
      base-url: https://api.groq.com/openai/v1
      api-key: ${GROQ_API_KEY}
      chat:
        model: qwen/qwen3.6-27b
        replay-reasoning-content: false  # Groq refuses reasoning_content
        extra-body:
          reasoning_format: parsed       # a Groq parameter
```

LM Studio is `base-url: http://localhost:1234/v1` with no key. A
server's own parameters go through `extra-body` (or
`OpenAiChatOptions(extraBody: {'top_k': 40})`). Each OpenAI model has
its own address (`spring.ai.openai.embedding.base-url`, ...).

More: [Compatible servers](https://farum-azula.org/components/spring-boot-starter-ai/providers/compatible).

## Local models

A model can run on the user's device: a model of the operating system,
or a model file the app ships. No engine is a dependency of the starter:
the adapter is your own, a few dozen lines on `LocalChatModel`, and as a
`ChatModel` bean everything else works on it.

`LocalChatModel` gives an adapter what an on-device engine needs:

- **capabilities** (`ModelCapabilities`: `contextWindow`,
  `maxOutputTokens`, `images`, `tools`, `jsonSchema`; the last three
  `false` unless said);
- **readiness** (`ModelAvailable()`, `ModelPreparing([progress])`,
  `ModelUnavailable(reason)`), each change also on `readinessChanges`,
  so a screen can show a download or the reason;
- **`prepare([progress])` and `release()`**: load the model (a file, an
  OS model), telling a `ProgressSink` how far (0 to 1), and free it;
- **one generation at a time**: `stream` queues the generations, and a
  stream takes its turn when it is listened to, so a stream nobody
  listens to holds up no other; `call` is the stream gathered;
- **a prompt it cannot take refused at once**, before the engine runs;
- **observations** as the providers' models make (provider `local`): a
  `Usage` on the last response of `generate` reaches the meters
  ([How many tokens were spent](#how-many-tokens-were-spent)).

`SnapshotsToDeltas` turns an engine that writes growing snapshots of its
answer (`He`, `Hello`, `Hello wor`) into the deltas a `ChatModel` streams
(`He`, `llo`, ` wor`); a snapshot that rewrites the text gives what
follows the part both share.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Stands for an engine package's API: it loads a model file and writes
/// its answer to one text, with the system's instructions apart, as
/// growing snapshots. It keeps no history between calls.
abstract interface class TextEngine {
  Future<void> load(String path, {ProgressSink? onProgress});
  Stream<String> snapshots(String prompt, {String? instructions});
  Future<void> unload();
}

@Component()
class OnDeviceChatModel extends LocalChatModel {
  OnDeviceChatModel(this._engine); // ModelPreparing until prepared

  final TextEngine _engine;

  @override
  ModelCapabilities get capabilities =>
      const ModelCapabilities(contextWindow: 8192);

  @override
  Future<void> prepare([ProgressSink? progress]) async {
    readiness = const ModelPreparing();
    await _engine.load('assets/models/small.task', onProgress: progress);
    readiness = const ModelAvailable();
  }

  @override
  Future<void> release() => _engine.unload();

  @override
  Stream<ChatResponse> generate(Prompt prompt) {
    // The whole conversation as one text, the system text apart.
    const conversation = ConversationText();
    return _engine
        .snapshots(
          conversation.textOf(prompt),
          instructions: conversation.instructionsOf(prompt),
        )
        .transform(const SnapshotsToDeltas())
        .map(
          (delta) => ChatResponse([Generation(AssistantMessage.text(delta))]),
        );
  }
}
```

**The whole conversation.** `generate` gets the whole `Prompt`: the
system text, the earlier turns a session or an A2UI conversation adds,
the model's own answers, and the errors it is asked to correct. An
engine called once per answer (an operating system's model, most model
files) keeps no history, so hand it the conversation, never
`prompt.userMessage` alone: that drops the system text and every earlier
turn, and a model asked to correct its answer sees the error without the
answer. `ConversationText` writes it for such an engine:
`instructionsOf(prompt)` is the system text, `textOf(prompt)` the rest as
one text (one user message alone as it was; with earlier turns, every
message in order, the model's answers after `Your previous answer:`, the
tools' results after `The tools answered:`):

```text
Show a card of the note.

Your previous answer:
<a2ui>card(title=</a2ui>

PARSE_ERROR at line 1, column 18
```

The lines and the separator are the constructor's (`previousAnswer:`,
`toolResults:`, `separator:`). An engine that takes the messages with
their roles, or keeps a session of turns itself, reads `prompt.messages`
instead.

The engine itself is a bean of yours (`TextEngine` above). With no
provider in `spring.ai.model.chat`, the adapter is the application's
chat model and the `ChatClientBuilder` bean is built on it; with a
provider too, mark the one the builder should use `@Primary()`. The same
without beans, continuing the class above:

```dart
Future<void> offline(TextEngine engine) async {
  final model = OnDeviceChatModel(engine);
  await model.prepare((progress) => print('${(progress * 100).round()}%'));
  final chat = ChatClient.builder(model).build();
  print(await chat.prompt('A short sea story?').call().content());
  await model.release();
}
```

For another backend that runs many generations at once (your company's
server), implement `ChatModel` with `StreamAggregatingChatModel` instead
(see [A model of your own](#chat-models-and-choosing-a-provider)). An
on-device embedding engine is a `BatchingEmbeddingModel` bean (one
method, `embedBatch`; see [Embeddings](#embeddings)).

### Testing an adapter

`ChatModelContract` and `EmbeddingModelContract`, in
`package:spring_boot_starter_ai/testing.dart`, check on a real call what
everything built on models expects: `call` answers a generation and no
half-written tool call, `stream` gives text where `call` does, the usage
is not negative, a `LocalChatModel` without `images` refuses an
image at once, and a `LocalChatModel` gets the whole conversation (asked
for three code words, one in the system text, one two turns before and
one in the question, it names the first two: an adapter that hands its
engine `prompt.userMessage` alone names only the last). `ChatModelContract.violations(model, prompt: ...)` lists
the broken rules instead of failing (the prompt is `Say hello in one
word.` unless given). Continuing the class above:

```dart
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

void contractTests(TextEngine engine) {
  test('the adapter keeps the ChatModel contract', () async {
    final model = OnDeviceChatModel(engine);
    await model.prepare();
    await ChatModelContract.verify(model);
    await model.release();
  });
}
```

### What fails

`stream` and `call` throw when they are called, not inside the stream:

| When | Error |
|---|---|
| `readiness` is `ModelUnavailable` | `StateError: The model is not available here: <reason>` |
| `readiness` is `ModelPreparing` | `StateError: The model is not ready: prepare() it first` |
| A message has an image and `capabilities.images` is `false` | `ArgumentError: The model does not see images` |
| The options have tools and `capabilities.tools` is `false` | `ArgumentError: The model does not call tools` |

More: [Local models](https://farum-azula.org/components/spring-boot-starter-ai/local-models).

## API keys

A hosted provider needs an **API key**, a secret that bills every
request to your account. A key in a property is fine on your server; a
key the user types into an app, or a token your server refreshes,
changes while the application runs and must be read on each request.
And a key meant for OpenAI must never reach another server because a
base URL was changed for a proxy or a test.

For each request, a provider's key comes from the first of:

1. **The `ApiKey` bean** named after the provider, asked for on every
   request (a `Future` is awaited; `null` or empty sends none). It gives
   the key of **every** model of that provider (`openAiApiKey` serves
   OpenAI's chat, embedding, image, audio, moderation and decision
   models alike).
2. **The property**: the model's own key when the provider has one
   (`spring.ai.openai.chat.api-key`, `spring.ai.mistralai.chat.api-key`,
   ...), else the provider's `api-key`, fixed.
3. **The environment**, for OpenAI (with Microsoft Foundry and GitHub
   Models) and Anthropic only, under the rule below.

| Provider | Bean | Property | Sent as |
|---|---|---|---|
| Anthropic | `anthropicApiKey` | `spring.ai.anthropic.api-key` | `x-api-key` |
| OpenAI and compatible servers | `openAiApiKey` | `spring.ai.openai.api-key`, each model's `api-key` | `Authorization: Bearer` (`api-key` on Microsoft Foundry) |
| Google GenAI | `googleGenAiApiKey` | `spring.ai.google.genai.api-key` | `x-goog-api-key` |
| Ollama (its cloud) | `ollamaApiKey` | `spring.ai.ollama.api-key` | `Authorization: Bearer` |
| Mistral AI | `mistralAiApiKey` | `spring.ai.mistralai.api-key`, `.chat.api-key` | `Authorization: Bearer` |
| DeepSeek | `deepSeekApiKey` | `spring.ai.deepseek.api-key`, `.chat.api-key` | `Authorization: Bearer` |
| System One | `systemOneApiKey` | `spring.ai.systemone.api-key` | `Authorization: Bearer` |

### A key that changes

Declaratively, a bean named after the provider. `ApiKey.of(() => ...)`
is asked for on each request; `SimpleApiKey(key)` never changes;
`NoopApiKey()` sends none (a local Ollama). In a Flutter app, a key the
user entered is kept with `SecretTemplate` of
`spring_boot_starter_flutter_security` (the Keychain, the Keystore) and
read there; here a bean of the application holds it:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// The key the user typed in the settings screen.
@Component()
class UserKeys {
  String? openAi;
}

@Configuration()
class AiKeys {
  @Bean()
  ApiKey openAiApiKey(UserKeys keys) => ApiKey.of(() => keys.openAi);
}
```

Programmatically, `ApiKeys.applyTo(builder, bean, fromProperties,
{header, prefix})` is what each provider does with its client builder:
the bean's key on each request, else the fixed key, else none (`header`
is `authorization` and `prefix` `Bearer ` by default). Continuing the
`UserKeys` class above:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

void sendKeys(RestClientBuilder builder, UserKeys keys) {
  ApiKeys.applyTo(builder, ApiKey.of(() => keys.openAi), null);
}
```

### Keys from the environment

When no key is set, a few providers read one from the environment, as
Spring AI's do, but **only for their own host over `https`**:

| Provider | Variables, in order | Sent only to |
|---|---|---|
| OpenAI | `OPENAI_API_KEY` | `https://api.openai.com` |
| Microsoft Foundry | `MICROSOFT_FOUNDRY_API_KEY` | `https://*.openai.azure.com`, `https://*.cognitiveservices.azure.com` |
| GitHub Models | `GITHUB_TOKEN` | `https://models.github.ai` |
| Anthropic | `ANTHROPIC_API_KEY`, then `ANTHROPIC_AUTH_TOKEN` (an OAuth token, as `Authorization: Bearer`) | `https://api.anthropic.com` |

Another base URL (a proxy, Groq, a server of a test, any `http://`) gets
the key of its `api-key` property or bean only, so write the variable
out for it:

```yaml
spring:
  ai:
    anthropic:
      base-url: https://ai-gateway.library.example
      api-key: ${ANTHROPIC_API_KEY}   # sent to the gateway because you said so
```

An address from the environment (`ANTHROPIC_BASE_URL`,
`AZURE_OPENAI_BASE_URL`, `OPENAI_BASE_URL`) that is not the provider's own gets no key from it
either. Microsoft Foundry does not fall back to `OPENAI_API_KEY`.
Google GenAI, Ollama,
Mistral AI, DeepSeek and System One read no variable: their key is the
property's (which may be `${...}`) or the bean's. Spring AI sends the
environment's key to any base URL, and an `OPENAI_API_KEY` to Microsoft
Foundry too; this difference is deliberate.

### Keys in client apps

A key inside a Flutter app can be read out of it by whoever has the app.
So in a Flutter build every AI key that is set is warned about once at
start (the `aiApiKeyStartup` bean, logger `spring.ai`), saying what
whoever has the app can do with it. For Anthropic's key:

```text
spring.ai.anthropic.api-key ships in this application: whoever has the app can call Anthropic's API on your account: every request is billed to you, up to the account's limits, and the files and message batches of its workspace can be read and deleted
```

The keys checked are those of every provider module in the build, and
any other property under `spring.ai` whose name ends in `api-key`.
Nothing is refused (an admin app may hold its own key); an app for
everyone calls its own server, which holds the key, or uses a key each
user enters through an `ApiKey` bean. On a server nothing is checked. A
module of your own adds its keys with an `AiApiKeyContributor` bean:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@ConfigurationProperties('weather')
class WeatherProperties {
  String? apiKey;
}

@Configuration()
class WeatherKeys {
  @Bean()
  AiApiKeyContributor weatherKeys(WeatherProperties weather) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'weather.api-key',
          weather.apiKey,
          consequence: 'whoever has the app can query the weather service',
        ),
      ]);
}
```

### Masking

The `RestClient`'s request log (`web.client.RestClient` at `trace`)
writes `***` for `Authorization`, `x-goog-api-key`, `api-key` and any
header whose name looks secret; the Flutter debug panel masks the same
headers and secret-looking properties (one rule,
`SecretNames.looksSecret`). Prompts and answers are logged only when you
turn a content logger on.

More: [API keys](https://farum-azula.org/components/spring-boot-starter-ai/api-keys).

## Outgoing addresses

Every provider calls its API through the RestClient starter's
`httpTransport`, which calls **only the addresses allowed** and denies
every other one before anything is sent. An AI application calls URLs
that come from outside more than most (a document to summarize, a tool
that fetches a page, an MCP server a user named); with every address
closed until allowed, a model or a prompt cannot make your server call
its own network or the cloud's metadata service.

You do not list the providers' addresses yourself: each provider module
in the build allows its own base URL, as **its host on its port**
(443 for `https`, 80 for `http`, or the port written), through an
`AllowedAddressesContributor` bean (`anthropicAddresses`,
`openAiAddresses`, `ollamaAddresses`, and one per other model, such as
`openAiEmbeddingAddresses`). Enabling Ollama allows `localhost:11434`,
not every port of `localhost`. A provider you did not name opens
nothing; the address is the one the provider actually calls, also when
it comes from the environment (`ANTHROPIC_BASE_URL`,
`AZURE_OPENAI_BASE_URL`, `OPENAI_BASE_URL`).
The MCP client's HTTP connections are allowed the same way, each
connection's host on its port.

A host name opens only its **public** addresses: loopback, private
networks, link-local addresses and cloud metadata are opened only by an
address or a block that holds them.

| Base URL | Allowed as it is? |
|---|---|
| `https://api.openai.com/v1` | Yes: a public host |
| `http://localhost:11434` | Yes: `localhost` may resolve to loopback, on that port only |
| `http://192.168.1.20:11434` | Yes: the address itself is the entry |
| `http://models.library.internal:11434`, resolving to `10.20.3.4` | No: add `10.20.0.0/16` (or the address) to `spring.http.clients.allowed-addresses` |

```yaml
# lib/resources/application.yml
spring:
  ai:
    ollama:
      base-url: http://models.library.internal:11434
  http:
    clients:
      allowed-addresses:
        - 10.20.0.0/16   # where models.library.internal resolves
```

On `dart:io` the transport connects only to an address it checked, so
a DNS answer cannot swap a public address for a private one; in a
browser only the URL's host is checked.

Files at an address in a message are never downloaded by the
application: the address goes to the provider, which fetches it, or the
request is refused (Ollama takes bytes only). OpenAI's hosted tools and
Anthropic's web search run on the provider's servers, not through your
transport. Your own tools that call other services use a `RestClient`
of the builder bean, under the same list. Programmatically, a
contributor of yours adds entries computed in code:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@ConfigurationProperties('weather')
class WeatherProperties {
  String baseUrl = 'https://api.weather.example';
}

@Configuration()
class WeatherAddresses {
  @Bean()
  AllowedAddressesContributor weatherAddress(WeatherProperties weather) =>
      AllowedAddressesContributor.of([weather.baseUrl]);
}
```

### What fails

A denied call fails with a `ResourceAccessException` whose cause, a
`FilteredHostException`, names the host, the reason and the property to
set. In tests, a `MockHttpTransport` replaces the transport, and its
addresses are not checked.

More: [Outgoing addresses](https://farum-azula.org/components/spring-boot-starter-ai/outgoing-addresses).

## Tools

A model knows what it was trained on, not what is on your shelf today. A
**tool** is your code that a model may call: the model is told each
tool's name, what it does and the JSON Schema of its arguments, and when
it needs one it answers with a tool call instead of text. The model never
runs anything itself: the client's `ToolCallingAdvisor` (the **tool
loop**) runs the calls, sends their results back and asks the model
again, within limits, and waits for a person where a call needs one.

### @Tool methods and FunctionToolCallback

Declaratively, a tool is a `@Tool` method of a bean, and the bean is
given to the request (`tools([...])`) or to the client
(`defaultTools([...])`). A parameter of type `ToolContext` receives
values the application gives the call, which the model never sees.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class LibraryTools {
  final _shelf = {'Dune': true, 'Solaris': false};

  @Tool(description: 'Whether a book is on the shelf now, by its title')
  bool isAvailable(@ToolParam(description: 'The book title') String title) =>
      _shelf[title] ?? false;

  /// The reader comes from the tool context, never from the model.
  @Tool(description: 'Lend a book that is on the shelf to the reader')
  Future<String> lend(String title, ToolContext context) async {
    final reader = context.values['reader'];
    _shelf[title] = false;
    return 'Lent "$title" to $reader for three weeks';
  }
}

@Service()
class Desk {
  Desk(ChatClientBuilder builder, LibraryTools tools)
    : chat = builder
          .defaultSystem('You are the library assistant. Act with the tools.')
          .defaultTools([tools])
          .build();

  final ChatClient chat;

  Future<String?> ask(String question, {required String reader}) => chat
      .prompt(question)
      .toolContext({'reader': reader}) // for the tools only
      .call()
      .content();
}
```

`@Tool` works on beans only. Dart has no reflection: the generator lists
the methods of your beans at build time and writes each tool's schema and
call (Spring AI's `ToolCallbacks.from` reads any object by reflection).
An object that is no bean gives its tools as `FunctionToolCallback`s, the
programmatic way:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

final openingHours = FunctionToolCallback<Map<String, Object?>, String>(
  name: 'openingHours',
  description: 'The opening hours of the library on a day of the week',
  inputSchema: const {
    'type': 'object',
    'properties': {
      'day': {'type': 'string', 'description': 'The day, in English'},
    },
    'required': ['day'],
  },
  function: (input, context) =>
      input['day'] == 'Sunday' ? 'Closed' : 'From 9:00 to 18:00',
);

// chat.prompt('Open on Monday?').tools([openingHours])
```

`@Tool(name:, description:, returnDirect:, requiresConfirmation:,
resultConverter:)`: `name` (unique in a request) and `description` (what
the model reads to decide) default to the method's name; `returnDirect`
sends the result straight to the caller; `requiresConfirmation` waits
for a person (below); `resultConverter` turns the result into text (JSON
by default). The schema comes from each parameter's type, nullability, default,
`@ToolParam(description:, required:)` and validation constraints
(`@Length`, `@Min`, ...): a parameter is required unless it has a
default, is nullable, or says `required: false`. A required argument the
model left out is a `FormatException` told to the model (`The tool
"lend" needs the argument "title"`). The result, or a `Future` of it, is
written as JSON with the application's `ObjectMapper`; `void` answers
`"Done"`.

`FunctionToolCallback<I, O>` takes `function: (I input, ToolContext?
context)`, and without `inputSchema` uses the schema of the
`@Introspected` class `I`; `metadata:` is a
`ToolMetadata(returnDirect:, requiresConfirmation:)`. `tools([...])`
takes `ToolCallback`s, `ToolCallbackProvider`s (an
`AsyncToolCallbackProvider`, such as the MCP clients' tools, is resolved
again for each request) and beans with `@Tool` methods. A model is
offered only the tools of its request.

### The tool loop

The `toolCallingAdvisor` bean runs in every call at
`Ordered.highestPrecedence + 300`: while the model answers with tool
calls, it runs them through the `ToolCallingManager` bean and asks again;
the answer is the model's last, with the usage of every round added up.

- **`returnDirect`**: a round whose tools are all `returnDirect` ends the
  loop; their results are the answer (finish reason `returnDirect`,
  metadata `toolId` and `toolName`).
- **Which answers it runs**: a `ToolExecutionEligibilityChecker` bean
  decides (`ToolExecutionEligibilityChecker.of((response) => ...)`); the
  default runs whole calls of an answer not cut at the token limit.
- **Turning it off**: `spring.ai.chat.client.tool-calling.enabled:
  false`, `toolCallingAdvisor(null)` on a builder, or
  `AdvisorParams.toolCallingAdvisorAutoRegister: false` for one call; the
  answer then holds the calls, unrun. `toolCallingManager.executeToolCalls(prompt,
  response)` runs them yourself (`conversationHistory`, `returnDirect`).
- **Hooks**: a loop of your own extends `ToolCallingAdvisor` and
  overrides `doInitializeLoop`, `doBeforeCall`, `doAfterCall`,
  `doFinalizeLoop`, `doGetNextInstructionsForToolCall` and their stream
  twins; make it the `ToolCallingAdvisor` bean.

The calls of an answer cut at the token limit are not run (the last one
may be cut too): the cut answer goes to the caller, and a cut call sent
back later has `{}` as its arguments for Anthropic, Ollama and Google
GenAI. Raise `maxTokens` for answers that call many tools.

### Limits

A turn (everything since the last user message) may call each tool 40
times and all tools 150 times:

```yaml
spring:
  ai:
    tools:
      limits:
        max-calls-per-tool-default: 10
        max-calls-per-tool:
          isAvailable: 30      # its own limit; -1: none of its own
        excluded-tools: [openingHours]   # no limit of its own, still counted
        max-total-tool-calls: 50
        on-limit-exceeded: return-error-response   # or throw (the default)
```

With `throw`, the loop ends with an answer saying which limit was
exceeded (`Tool call limit (10) exceeded for tool 'isAvailable'`), finish
reason `toolCallLimitExceeded`, the round's earlier results in the
metadata `partialToolResponses`. With `return-error-response` the call is
not run and the model is told (`... No further calls to this tool are
allowed in this turn.`); a call over a limit it was already told of ends
the loop as `throw` does (Spring AI's loop asks such a model forever).
Programmatically, the limits are the manager's, given to the loop:
`builder.toolCallingAdvisor(const ToolCallingAdvisor(manager:
DefaultToolCallingManager(maxCallsPerToolDefault: 10, onLimitExceeded:
ToolCallLimitBehavior.returnErrorResponse)))` (`null` is unlimited,
`throw` is `ToolCallLimitBehavior.throw_`).

### Confirmation by a person

A call that needs a person's confirmation does not run: the loop stops
and the answer (a **paused reply**) holds the waiting calls. Calls wait
for tools marked `@Tool(requiresConfirmation: true)`, tools named in
`spring.ai.tools.confirmation.tools` (tools you do not own, an MCP
server's), and calls a `ToolCallConfirmationPolicy` bean names, such as
`ToolCallConfirmationPolicy((call, metadata) => call.name == 'lend' &&
call.arguments.contains('copies'))`.

`ToolCallConfirmationPolicy.fromToolMetadata`, `.forTools(names)`,
`.none` and `policy.or(other)` build policies in code.
`spring.ai.tools.confirmation.enabled: false` leaves out the flag only
(with a warning): only where nobody can confirm, such as tests. The
application asks the person, then runs the paused reply with a decision
for **every** call and asks the model again. Continuing `LibraryTools`:

```dart
Future<String?> lendWithConsent(
  ChatClient chat,
  ToolCallingManager toolCallingManager,
  LibraryTools libraryTools,
  Future<bool> Function(List<String> waiting) askTheLibrarian,
) async {
  final prompt = Prompt(
    [UserMessage('Lend me five copies of Dune.')],
    options: ChatOptions(toolCallbacks: ToolCallbacks.from([libraryTools])),
  );
  final reply = await chat.promptOf(prompt).call().chatResponse();
  if (!ToolCallDecisions.isAwaitingDecision(reply)) {
    return reply?.text;
  }
  final waiting = ToolCallDecisions.awaitingDecision(reply); // call keys
  final keys = ToolCallDecisions.toolCallKeys(reply!.result!.output);
  final confirmed = await askTheLibrarian(waiting);
  final result = await toolCallingManager.executeToolCalls(
    prompt,
    reply,
    ToolCallDecisions([
      for (final key in keys)
        if (!waiting.contains(key) || confirmed)
          ToolCallDecision.allow(key)
        else
          ToolCallDecision.deny(key, 'The librarian said no.'),
    ]),
  );
  return chat
      .prompt()
      .messages(result.conversationHistory)
      .tools([libraryTools])
      .call()
      .content();
}
```

A denied call answers the model with its message (`The user did not
allow this tool call.` unless given). The application's MCP server does
not offer a tool that requires confirmation unless
`expose-tools-requiring-confirmation: true` (see [MCP server](#mcp-server)).

### When a tool fails

A failed call becomes a message for the model, so it may try another
way. The `DefaultToolExecutionExceptionProcessor` bean sends an
`Exception`'s message without its type (`Exception: no stock` is `no
stock`; one without a text is `Exception occurred in tool: <name>
(<type>)`), not marked as an error, as Spring AI does; an `Error` (a bug)
fails the call, and so does every failure with
`spring.ai.tools.throw-exception-on-error: true`. In code, a bean
`DefaultToolExecutionExceptionProcessor(rethrowIf: (error) => error is
LibraryClosedException)` rethrows the failures it picks.

A call of a tool the request lacks is a `StateError` (`No ToolCallback
found for tool name: ...`), unless
`spring.ai.tools.resolution.fallback.enabled: true` looks it up among the
`ToolCallback` and `ToolCallbackProvider` beans (never the MCP servers').

### Augmented arguments

`AugmentedToolCallback<T>` (one tool) and
`AugmentedToolCallbackProvider<T>` (a provider, a bean with `@Tool`
methods or a tool) ask the model for more than the tool's own arguments:
the properties of an `@Introspected` class `T`, described with
`@JsonPropertyDescription` (`@ToolParam` is for `@Tool` methods), which
`argumentConsumer` receives before the tool runs and which are then taken
out (`removeExtraArgumentsAfterProcessing`); `ToolInputSchemaAugmenter`
adds them to the schema. For example, a class `Reasoning` with one
`innerThought` field: `chat.prompt('Is Dune on the
shelf?').tools([AugmentedToolCallbackProvider<Reasoning>(libraryTools,
mapper: mapper, argumentConsumer: (event) =>
print(event.arguments?.innerThought))])`, where `mapper` is the
application's `ObjectMapper`.

### Tool search

Hundreds of tool definitions make a large prompt and worse choices. `ToolSearchToolCallingAdvisor` sends the model
only `toolSearchTool` at first, then the tools its searches found,
indexed per session:

```yaml
spring:
  ai:
    chat:
      client:
        tool-search-advisor:
          enabled: true            # a build switch: tool search is in the build
          tool-index-type: lucene  # regex (default), lucene, vector or decision
          max-results: 5
```

`RegexToolIndex` finds tools by words; `LuceneToolIndex` scores them with
BM25 (written in Dart, without Lucene: the same words and scores, lengths
exact where Lucene rounds them; hits under `lucene.min-score-threshold`,
0.25, dropped); `VectorToolIndex` by meaning on the `VectorStore` bean;
`DecisionToolIndex` asks the `DecisionModel` bean, which may pick none.
`lucene` and `decision` are in the build only when `tool-index-type`
names them. The session is the advisor param
`SessionMemoryAdvisor.sessionIdContextKey` (see [Sessions](#sessions); a call without it is a
`StateError`); indexes are evicted by `LruEvictionStrategy`,
`TtlEvictionStrategy`, `CompositeEvictionStrategy`, `AlwaysEvictStrategy`
or `NeverEvictStrategy`. Programmatically:
`builder.toolCallingAdvisor(ToolSearchToolCallingAdvisor(toolIndex:
LuceneToolIndex(), maxResults: 5))`.

### What fails

`tools([...])` with an object that is no bean with `@Tool` methods is an
`ArgumentError` (`is no ToolCallback, ToolCallbackProvider or bean with
@Tool methods`); so are decisions that do not cover a paused reply's
calls exactly.

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.tools.limits.max-calls-per-tool-default` | `40` | Calls of one tool in a turn (`-1`: no limit) |
| `spring.ai.tools.limits.max-calls-per-tool.*` | none | Limits of the tools named (`-1`: none of its own) |
| `spring.ai.tools.limits.excluded-tools` | none | Tools without a limit of their own |
| `spring.ai.tools.limits.max-total-tool-calls` | `150` | Calls of all tools in a turn |
| `spring.ai.tools.limits.on-limit-exceeded` | `throw` | `throw` or `return-error-response` |
| `spring.ai.tools.confirmation.enabled` | `true` | Tools marked `requiresConfirmation` wait for a person |
| `spring.ai.tools.confirmation.tools` | none | Tools whose calls always wait |
| `spring.ai.tools.throw-exception-on-error` | `false` | A failing tool fails the call |
| `spring.ai.tools.resolution.fallback.enabled` | `false` | A model may call a tool bean its request lacks |
| `spring.ai.chat.client.tool-search-advisor.enabled` | `false` | Build switch: tool search |
| `spring.ai.chat.client.tool-search-advisor.tool-index-type` | `regex` | `regex`, `lucene`, `vector` or `decision` |

More: [Tools](https://farum-azula.org/components/spring-boot-starter-ai/tools).

## Structured output

An answer that is text has to be parsed, and a model writes JSON with a
sentence before it, a code fence around it, or a field missing.
**Structured output** means reading the answer as a Dart value:
`entity<T>()` tells the model the JSON Schema of `T` (a description of
the exact shape of the JSON), cleans what the model writes around the
value, and reads it with the application's `ObjectMapper`. The schema is
written at build time from your `@Introspected` class, without
reflection.

### `entity<T>()`

Mark the class `@Introspected()` and describe it for the model with
`@JsonClassDescription` and `@JsonPropertyDescription`; validation
constraints become schema keywords (`@Length`, `@Min`, `@Max`,
`@NotBlank`, `@Matches`, `@Email`, ...), the required constructor
parameters become `required`, nested `@Introspected` classes go into
`$defs` (draft 2020-12).

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Introspected()
@JsonClassDescription('A published book')
class Book {
  const Book({
    required this.title,
    required this.author,
    required this.year,
    required this.genres,
  });

  @JsonPropertyDescription('The title, as printed on the cover')
  final String title;

  @JsonPropertyDescription("The author's full name")
  final String author;

  @JsonPropertyDescription('The year of the first edition')
  final int year;

  @JsonPropertyDescription('One to three genres, in lower case')
  @Length(min: 1, max: 3)
  final List<String> genres;
}

@Service()
class BookFacts {
  BookFacts(ChatClientBuilder builder) : chat = builder.build();

  final ChatClient chat;

  /// One book, checked against its schema and asked again when it does
  /// not fit.
  Future<Book> describe(String title) => chat
      .prompt('The novel $title.')
      .call()
      .entity<Book>(validateSchema: true);

  /// A generic type needs its full TypeInfo.
  Future<List<Book>> classics() => chat
      .prompt('Two classic science fiction novels.')
      .call()
      .entity<List<Book>>(type: const ListType(ClassType<Book>()));
}
```

`entity<T>()` builds a `BeanOutputConverter<T>` with the client's
`ObjectMapper`; its format instructions (with the schema) are added to
the user message at the end of the advisor chain, and the answer is
cleaned and read. `ListType`,
`SetType` and `MapType` describe collections the same way.
`responseEntity<T>()` gives the model's response too (its usage), with no
entity (`null`) for a refusal or a filtered answer instead of an
exception.

### validateSchema

With `validateSchema: true`, a `StructuredOutputValidationAdvisor` checks
the cleaned answer against the schema; an answer that does not fit goes
back to the model with the violations added to the user message, up to 3
more times, the usage of every attempt added up. It sits inside the tool
loop, so a round that calls tools is not checked; refusals and filtered
answers are not asked again. For a stricter check, add the advisor yourself:
`StructuredOutputValidationAdvisor(BeanOutputConverter<Book>(mapper).jsonSchema,
maxRepeatAttempts: 5)` in `advisors([...])`.

### The provider's own structured output

With `useProviderStructuredOutput: true`, a model whose options implement
`StructuredOutputChatOptions` is given the schema itself instead of the
instructions in the prompt; another model gets the instructions as
usual. For a whole request: `advisors([], params:
AdvisorParams.enableNativeStructuredOutput)`.

The schema goes to Anthropic's `output_config.format`, OpenAI's
`response_format` (Chat Completions; strict when the schema is closed) or
`text.format` (Responses API), Google GenAI's `response_format`, Ollama's
`format` and Mistral AI's strict `json_schema` format; DeepSeek has JSON
mode only, so its instructions stay in the prompt.

Each provider also takes a schema of its own in its options or
properties (`spring.ai.anthropic.chat.output-config.format.schema`,
`spring.ai.google.genai.chat.response-schema`, `spring.ai.ollama.chat.format`,
`spring.ai.mistralai.chat.response-format.schema`), for answers that are
always JSON; the schema of `entity<T>()` wins over them.

### Converters

Programmatically, a `StructuredOutputConverter<T>` gives the format
instructions (`format`), the schema (`jsonSchema`, `null` for a format
that is not JSON) and reads the text (`convert`); `entityWith(converter)`
and `responseEntityWith(converter)` take any.

| Converter | Reads the answer as |
|---|---|
| `BeanOutputConverter<T>(mapper, {type, textCleaner})` | A value of `T`, with its schema (what `entity<T>()` uses) |
| `MapOutputConverter({textCleaner})` | A JSON object, `Map<String, Object?>` |
| `ListOutputConverter({textCleaner})` | A list of comma-separated texts |

A converter works with a `ChatModel` directly too: put its format in the
prompt, read the text. Continuing the `Book` class above:

```dart
Future<void> converters(
  ChatClient chat,
  ChatModel chatModel,
  ObjectMapper mapper,
) async {
  final facts = await chat
      .prompt('Three facts about the author of Dune, as a JSON object.')
      .call()
      .entityWith(const MapOutputConverter());
  final titles = await chat
      .prompt('Five novels by Jane Austen.')
      .call()
      .entityWith(const ListOutputConverter());

  final converter = BeanOutputConverter<Book>(mapper);
  final response = await chatModel.call(
    Prompt.text('The novel Dune.\n${converter.format}'),
  );
  final dune = converter.convert(response.text);
  print([facts, titles, dune.title]);
}
```

### Text cleaners

Each converter cleans the answer before reading it, with
`BeanOutputConverter.defaultTextCleaner` unless given another: spaces
trimmed, reasoning tags removed, a code fence removed, spaces trimmed
again. `validateSchema` checks the text this cleaner produced.

| Cleaner | Removes |
|---|---|
| `WhitespaceCleaner()` | The spaces and line breaks around the text |
| `ThinkingTagCleaner.defaults()` | `<thinking>`, `<think>`, `<reasoning>`, a thinking code block and a `<!-- thinking: -->` comment |
| `ThinkingTagCleaner({patterns, useDefaultPatterns})` | The default patterns and yours, or only yours |
| `MarkdownCodeBlockCleaner()` | A code fence around the whole text |
| `CompositeResponseTextCleaner(cleaners)` | Each cleaner in order |

A text with no `<` and no backtick passes `ThinkingTagCleaner` at once,
so it costs nothing for models that write no tags. A tag of your model's
own: `ThinkingTagCleaner(patterns:
[ThinkingTagCleaner.pattern(r'(?s)<plan>.*?</plan>\s*')])`, given to a
converter as `textCleaner:`.

### What fails

| Thrown | When |
|---|---|
| `GuardrailRefusalException` | A guard refused the prompt (`SafeGuardAdvisor`) |
| `ContentFilteredException` | A filter stopped the answer and it has no text, or one that cannot be read (its `finishReason` says why) |
| `StateError: The model gave no answer to read as Book` | No answer at all (Spring AI returns `null`) |
| The `ObjectMapper`'s exception | Text that is not the JSON of `T` |

A class without `@Introspected()` has no schema or reader written for
it: make every class you read with `entity<T>()` introspected.

More: [Structured output](https://farum-azula.org/components/spring-boot-starter-ai/structured-output).

## Embeddings

An **embedding** is a list of numbers (a **vector**) that stands for the
meaning of a text: texts of close meaning get vectors that point in close
directions, so "a desert planet" and "a world of sand" end up near each
other though they share no word. An **embedding model** computes them.
They let an application search by meaning: a
[vector store](#vector-stores) compares them, [RAG](#rag) finds the
documents for a question with them, and tool search finds tools.

`EmbeddingModel` is Spring AI's API. Each provider that has an embedding
model gives a bean of it when `spring.ai.model.embedding` names it;
Anthropic and DeepSeek have none.

### A first embedding

Name the provider and its model (an Ollama embedding model is pulled
like a chat model: `ollama pull nomic-embed-text`):

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      embedding: ollama          # the build switch: no other provider's code
    ollama:
      embedding:
        model: nomic-embed-text  # required: there is no default model
```

Declaratively, a bean receives the `EmbeddingModel`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class BookSimilarity {
  BookSimilarity(this.embeddings);

  final EmbeddingModel embeddings;

  /// 1 for the same meaning, about 0 for unrelated texts.
  Future<double> closeness(String a, String b) async {
    final [first, second] = await embeddings.embedAll([a, b]);
    return cosineSimilarity(first, second);
  }
}
```

Programmatically, a request carries texts and options of its own
(merged over the model's defaults; another provider's options keep only
`model` and `dimensions`), and the response has the usage:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> describe(EmbeddingModel embeddings) async {
  final response = await embeddings.call(
    EmbeddingRequest([
      'Dune',
      'The Left Hand of Darkness',
    ], options: const OpenAiEmbeddingOptions(dimensions: 256)),
  );
  for (final embedding in response.results) {
    print('${embedding.index}: ${embedding.output.length} numbers');
  }
  print('${response.usage.promptTokens} tokens, model ${response.model}');
}
```

`EmbeddingModel` also has `embedAll(texts)` (one `Float32List` per
text, in order), `embed(text)` (one `Float32List`),
`embedForResponse(texts)`, `embedDocument(document)` (of its
`embeddingContent`, below), `embedDocuments(documents, batchingStrategy:,
options:)` (in a `BatchingStrategy`'s batches) and `dimensions()` (the
configured length, a known model's, or one vector of `'Test String'`
asked for once, as in Spring AI).

### The providers

`spring.ai.model.embedding` is read when `build_runner` runs: a provider
it does not name is no code at all. Google's model is named by
`spring.ai.model.embedding.text`, as in Spring AI (in YAML,
`embedding: {text: google-genai}`; YAML cannot hold both forms at once,
so an application with both writes them in `application.properties`).

| Provider | Switch | Class | Endpoint |
|---|---|---|---|
| OpenAI and compatible servers | `embedding: openai` | `OpenAiEmbeddingModel` | `/embeddings` (`float`, or `base64` read as little-endian floats) |
| Ollama | `embedding: ollama` | `OllamaEmbeddingModel` | `/api/embed` |
| Mistral AI | `embedding: mistral` | `MistralAiEmbeddingModel` | `/v1/embeddings`, `float` or `base64` |
| Google GenAI | `embedding.text: google-genai` | `GoogleGenAiTextEmbeddingModel` | `embedContent`, `batchEmbedContents` for several; no Vertex AI yet |
| Supabase Edge Runtime | `embedding: supabase` | `SupabaseEmbeddingModel` | `Supabase.ai.Session('gte-small')` in the function itself ([below](#supabase-gte-small-in-the-edge-runtime)) |

A bean of the same class of your own replaces the starter's. Calls are
retried (`spring.ai.retry.*`) and observed; the base URL joins the
[allowed outgoing addresses](#outgoing-addresses). The model is required
(Spring AI's OpenAI default is `text-embedding-ada-002`). A model with
other defaults is made in code on the provider's HTTP client bean, which
keeps the properties' base URL and key: for example
`OpenAiEmbeddingModel(api, const OpenAiEmbeddingOptions(model:
'text-embedding-3-small', dimensions: 256))` on the `OpenAiEmbeddingApi`
bean (likewise `OllamaEmbeddingApi`, `MistralAiEmbeddingApi`,
`GoogleGenAiEmbeddingApi`).

### Supabase: gte-small in the Edge Runtime

A Supabase Edge Function has an embedding model of its own: the Edge
Runtime runs gte-small through `Supabase.ai`, in the function, with no
key, no request outside it and no cost per token. Its vectors have 384
numbers. `spring.ai.model.embedding: supabase` makes it the
`supabaseEmbeddingModel` bean (`SupabaseEmbeddingModel`), for a function
built by `spring_boot_starter_edge` with `--platform supabase` and run by
`supabase functions serve` or deployed:

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      embedding: supabase   # the build switch; nothing else to set
```

A bean receives it as any `EmbeddingModel` ([A first
embedding](#a-first-embedding)). Programmatically, in a function:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> describe() async {
  final model = SupabaseEmbeddingModel();
  final vector = await model.embed('A harbour town by the sea');
  print('${vector.length} numbers'); // 384
}
```

The model opens one session (`new Supabase.ai.Session('gte-small')`)
when it is made and runs the texts on it one at a time, in order
(`session.run(text, {mean_pool: true, normalize: true})`); `dimensions()`
is 384 without a call. A request's `SupabaseEmbeddingOptions` (`meanPool`,
`normalize`) go over the properties'; another model than the session's
is an `ArgumentError`. A `SupabaseAiSession` bean of your own (a test's)
replaces the Edge Runtime's session.

**512 tokens.** gte-small reads the first 512 tokens of a text, 510 of
them its own (with `[CLS]` and `[SEP]`), and drops the rest without a
word. The model counts every text exactly, with gte-small's own
WordPiece encoding (`TokenEncoding.bertBaseUncased`,
[Tokenizer](#tokenizer)), and when a call has texts over the limit it
logs one warning (logger `spring.ai.supabase.embedding`), naming each by
its index or its document's id, never its text; their vectors are still
returned:

```text
2 of 40 texts are over the 510 tokens gte-small reads, which cuts the rest off: document chapter-3 (812 tokens), document chapter-9 (530 tokens). Split them with TokenTextSplitter(tokenizer: TokenEncoding.bertBaseUncased, chunkSize: 510), so all of each is in its vector.
```

Split documents before they are embedded, with the same encoding, so
every piece is read whole (pieces are cut between words and keep the
text as written):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> load(VectorStore store, List<Document> chapters) async {
  final pieces = await TokenTextSplitter(
    tokenizer: TokenEncoding.bertBaseUncased,
    chunkSize: 510,
  ).transform(chapters);
  await store.add(pieces);
}
```

The usage of a response is the tokens gte-small read (at most 512 a
text). With the Supabase starter's `SupabaseVectorStore` (pgvector) the
store's `dimensions` is 384
([Supabase starter](https://pub.dev/packages/spring_boot_starter_supabase#vector-store-supabasevectorstore)).

**Only on Supabase.** The bean is
`@RequiresCloudPlatform(CloudPlatform.supabase)`: the build of a
function for another platform (`--platform cloudflare`) stops before
compiling, and an application started on another platform fails, both
naming `spring.ai.model.embedding=supabase`. Where there is no
`Supabase.ai` (the Dart VM, Node.js, a browser) the start fails at the
bean, saying to run the function with `supabase functions serve` or to
choose another provider. The Edge Runtime itself logs, once a worker,
that Supabase considers deprecating its built-in ONNX inference, which
runs this model.

### What of a document is embedded

OpenAI's and Mistral AI's models embed a document's metadata (as
`key: value` lines) and text, with the entries their `metadata-mode`
allows (`embed`, as in Spring AI); Ollama's and Google's embed the text
alone. `MetadataMode` is `all`, `embed` (all but the formatter's
`excludedEmbedMetadataKeys`), `inference` or `none`: a key such as
`source` can stay out of the vector and still be filtered on
([ETL](#etl)'s `ContentFormatTransformer`).

### Batching

A provider takes a limited number of tokens per request, so
`embedDocuments` and a vector store's `add` cut documents into the
batches of a `BatchingStrategy`. `TokenCountBatchingStrategy` (Spring
AI's) makes batches of at most `maxInputTokenCount` (8191) less
`reservePercentage` (0.1), 7372 tokens, counted with `metadataMode`
`none`. Its counter is given, so a tokenizer's data is only in builds
that name one ([Tokenizer](#tokenizer)). Without a strategy a vector
store asks for 64 documents at a time.

Declaratively, on the `TokenCountEstimator` bean that
`spring.ai.tokenizer.encoding: cl100k_base` makes:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class CatalogConfiguration {
  @Bean()
  BatchingStrategy batchingStrategy(TokenCountEstimator estimator) =>
      TokenCountBatchingStrategy(estimator, maxInputTokenCount: 8000);

  @Bean()
  VectorStore catalog(EmbeddingModel model, BatchingStrategy batching) =>
      SimpleVectorStore(model, batchingStrategy: batching);
}
```

Programmatically:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> embedBooks(EmbeddingModel embeddings, List<Document> books) async {
  final vectors = await embeddings.embedDocuments(
    books,
    batchingStrategy: TokenCountBatchingStrategy(
      TokenizerTokenCountEstimator(TokenEncoding.cl100kBase),
      reservePercentage: 0.05,
    ),
  );
  print('${vectors.length} vectors');
}
```

### A model of your own

An on-device engine or another provider is a bean of `EmbeddingModel`;
`BatchingEmbeddingModel` makes it one method, `embedBatch(texts)`. A
model of media documents (images, video) implements
`DocumentEmbeddingModel` (`call(DocumentEmbeddingRequest)`,
`dimensions()`); no provider here has one. `EmbeddingModelContract`
checks an adapter ([Testing](#testing), [Local models](#local-models)).

### What fails

| Thrown | When |
|---|---|
| `StateError: No Ollama embedding model: set spring.ai.ollama.embedding.model (such as embeddinggemma) or the request's model option` | No model set (each provider names its property); on the first call |
| `StateError: 3 documents, 2 vectors` | A batch's answer has another number of vectors |
| `CloudPlatformRequirementException: ... 'supabaseEmbeddingModel' ... runs only on supabase ... it is in the context by @ConditionalOnProperty (spring.ai.model.embedding=supabase)` | At the start, `embedding: supabase` on another platform (the edge build stops the same way) |
| `StateError: Supabase.ai is not in the Dart VM: the Supabase embedding model (spring.ai.model.embedding: supabase) runs gte-small in the Supabase Edge Runtime only. ...` | At the start, `embedding: supabase` outside the Edge Runtime (in JavaScript: `not in this JavaScript runtime`) |
| `ArgumentError: The document <id> is <n> tokens, over the <max> of a batch` | A document over a batch alone: split it ([ETL](#etl)) |
| `ArgumentError` | A strategy's `maxInputTokenCount` of 0 or less, or `reservePercentage` outside 0 to below 1; `cosineSimilarity` of unequal lengths or a zero vector |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.model.embedding` (`.text` for Google) | none | The provider in the build |
| `spring.ai.openai.embedding.model` | none (required) | Such as `text-embedding-3-small`; also `dimensions`, `encoding-format`, `user`, and `base-url`, `api-key` over `spring.ai.openai.*` |
| `spring.ai.openai.embedding.metadata-mode` | `embed` | The metadata a document is embedded with (Mistral AI's too) |
| `spring.ai.ollama.embedding.model` | none (required) | Such as `nomic-embed-text`; also `truncate`, `keep-alive` (Ollama's defaults) |
| `spring.ai.mistralai.embedding.model` | none (required) | Such as `mistral-embed`; also `encoding-format`, and `dimensions` (sent as `output_dimension`, for models that take it, such as `codestral-embed`) |
| `spring.ai.google.genai.embedding.text.model` | none (required) | Such as `gemini-embedding-001`; also `task-type`, `title`, `dimensions`, `auto-truncate` (unsent unless set) |
| `spring.ai.supabase.embedding.model` | `gte-small` | The model of `Supabase.ai.Session`: the Edge Runtime has gte-small |
| `spring.ai.supabase.embedding.mean-pool` | `true` | A text's vector is the mean of its tokens' (`mean_pool`); `false` gives every token's vector, one after another |
| `spring.ai.supabase.embedding.normalize` | `true` | The vector is scaled to a length of 1 (`normalize`) |

More: [Embeddings](https://farum-azula.org/components/spring-boot-starter-ai/embeddings).

## Vector stores

A **vector store** keeps documents together with their vectors and finds
those whose meaning is closest to a query: a search embeds the query
with the store's [embedding model](#embeddings) and compares it with
every document's vector. A **document** is a piece of text (a page, a
paragraph, a product description) with an id and **metadata**, values
about it such as its genre or source, which a filter can read.

`VectorStore` is Spring AI's API. The starter ships `SimpleVectorStore`
(in memory) and `AbstractVectorStore`, the base of a store of your own
on a database. No store is made by a property: a store is a bean the
application declares. On Supabase, `spring_boot_starter_supabase` makes
one by its properties (`spring.ai.vectorstore.supabase.*`: pgvector with
an HNSW index, filters run in the database; its README's "Vector store:
`SupabaseVectorStore`").

### A store and a search

Declaratively, a `@Bean()` method makes the store on the
`EmbeddingModel` bean (configured as in [Embeddings](#embeddings)), and
a service fills and searches it:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class CatalogConfiguration {
  @Bean()
  VectorStore catalog(EmbeddingModel embeddingModel) =>
      SimpleVectorStore(embeddingModel);
}

@Service()
class Catalog {
  Catalog(this.store);

  final VectorStore store;

  Future<void> stock() => store.add([
    Document(
      'Dune: a desert planet, its spice and its sandworms.',
      id: 'dune',
      metadata: {'genre': 'sf', 'year': 1965},
    ),
    Document(
      'Moby-Dick: a whaling ship hunts a white whale.',
      id: 'moby-dick',
      metadata: {'genre': 'classic', 'year': 1851},
    ),
  ]);

  /// At most 3 documents scoring 0.5 or more, the closest first.
  Future<List<Document>> about(String topic) => store.similaritySearch(
    SearchRequest(query: topic, topK: 3, similarityThreshold: 0.5),
  );
}
```

Programmatically, the same store is made in code on any embedding model:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> searchOnce(EmbeddingModel embeddings) async {
  final store = SimpleVectorStore(embeddings);
  await store.add([Document('Dune: a desert planet.', id: 'dune')]);
  final found = await store.similaritySearch(
    const SearchRequest(query: 'sand', topK: 1),
  );
  print('${found.single.id}: ${found.single.score}');
}
```

| `VectorStore` | |
|---|---|
| `add(documents)` / `write(documents)` | Embeds and stores, in the store's `BatchingStrategy` batches (64 a call without one) |
| `upsert(embeddedDocuments)` | Adds or replaces documents with known vectors (`EmbeddedDocument(document, vector)`) |
| `delete(ids)` / `deleteWhere(filter)` | Removes by id / by a metadata filter |
| `similaritySearch(request)` | The closest first, each with its `score` and metadata `distance` (1 - score) |
| `similaritySearchByVector(vector, request)` | The same for a vector computed elsewhere |

`SearchRequest` holds `query`, `topK` (4), `similarityThreshold` (0 to
1, default 0) and `filterExpression`. A `Document`'s `id` is a random
UUID unless given; with `idGenerator: const Sha256DocumentIdGenerator()`
the same contents give the same id, so adding it again replaces it.

### SimpleVectorStore: saved as Spring AI saves it

`SimpleVectorStore` compares the query with every document by cosine
similarity: for tests and small sets (a few thousand documents); its
documents go with the process unless saved. It saves **Spring AI's JSON**
(the documents by id, each with `id`, `text`, `metadata`, `embedding`;
no media or formatter), so a file a Java application saved loads here
and back: `save(FileSystemResource)` (not on the web), `load(Resource)`
(a file, an embedded resource, a URL), and `contentAsJson()` /
`loadJson(json)` for where there are no files.

Declaratively, loaded at start from a file embedded in the build
(`lib/resources/catalog-vectors.json`):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class VectorsConfiguration {
  @Bean()
  SimpleVectorStore catalog(EmbeddingModel embeddingModel) =>
      SimpleVectorStore(embeddingModel);
}

@Component()
class CatalogLoader implements ApplicationRunner {
  CatalogLoader(
    this.store,
    @Value('resources:catalog-vectors.json') this.vectors,
  );

  final SimpleVectorStore store;
  final Resource vectors;

  @override
  Future<void> run(ApplicationArguments args) => store.load(vectors);
}
```

Programmatically, `await store.save(FileSystemResource('vectors.json'))`
and `await store.load(FileSystemResource('vectors.json'))` wherever the
application decides; on the web, keep `store.contentAsJson()` in the
app's storage and give it back with `loadJson`.

### Metadata filters

A filter keeps the documents whose metadata passes it. It is data, never
code: a SQL store turns it into a query with parameters. Write it as text
in Spring AI's grammar, or build it in code:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

final FilterExpression fromText = const FilterExpressionTextParser().parse(
  "genre IN ['sf', 'classic'] AND year >= 1900 AND shelf != 'archive'",
);

const b = FilterExpressionBuilder();
final FilterExpression built = b.and(
  b.isIn('genre', ['sf', 'classic']),
  b.and(b.gte('year', 1900), b.ne('shelf', 'archive')),
);

final recent = SearchRequest(query: 'space opera', filterExpression: built);
```

The grammar: `==`, `!=`, `>`, `>=`, `<`, `<=`, `IN [...]`, `NIN`/`NOT IN`,
`IS NULL`, `IS NOT NULL`, `AND` (`&&`), `OR` (`||`), `NOT` (`!`),
parentheses, an optional leading `WHERE`; keys plain, dotted or quoted;
quoted strings, numbers, `true`, `false`. `AND` binds tighter than `OR`,
and `NOT` takes everything to the end of its parentheses, as in Spring
AI. The builder's `isIn` and `notIn` are Spring AI's `in` and `nin` (`in`
is a Dart keyword). In memory (`filterMatches`) a missing key is less
than any value, and values of kinds that cannot be compared are an
`ArgumentError`.

For a SQL store, `SqlFilterExpressionConverter` writes the `WHERE` clause
with the values always as parameters (Spring AI's converters mostly
write them into the SQL); a subclass says how a key is read and how a
parameter is written, and `checkKey` lets only plain names into the SQL:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

final class SqliteFilters extends SqlFilterExpressionConverter {
  const SqliteFilters();

  @override
  String keyReference(String key) => "json_extract(metadata, '\$.$key')";

  @override
  String placeholder(int index) => '?';
}

void printWhere() {
  final (where, parameters) = const SqliteFilters().convert(
    const FilterExpressionTextParser().parse("genre == 'sf' AND year >= 1960"),
  );
  // json_extract(metadata, '$.genre') = ?
  //   AND json_extract(metadata, '$.year') >= ?
  print(where);
  print(parameters); // [sf, 1960]
}
```

### A store of your own

`AbstractVectorStore` is a store written as `doUpsert`, `doDelete`,
`doSearch` (and `doDeleteWhere`, else an `UnsupportedError`); it embeds
in its strategy's batches (64 a call by default) and observes each
operation. A complete store on the `JdbcTemplate` of the data starter
(`spring_boot_starter_data`), with the `SqliteFilters` above, is on the
[Vector stores](https://farum-azula.org/components/spring-boot-starter-ai/vector-stores)
page.

### What fails

| Thrown | When |
|---|---|
| `ArgumentError` | A negative `topK`, a threshold outside 0 to 1; a given vector empty or with a NaN or an infinity; vectors of unequal lengths (`Vectors of 768 and 1024 dimensions`) or of zeros; incomparable filter values; a SQL key not a plain name |
| `FormatException` | A filter text that is not a filter (with its place) or deeper than 100 levels; `loadJson` of another shape (the documents stay) |
| `UnsupportedError` | `save` on the web; `deleteWhere` on a store that cannot |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.vectorstore.observations.log-query-response` | `false` | Logs what a search found (maybe private); a build switch, warned about at start |

A store given an `ObservationRegistry` observes each operation as
`db.vector.client.operation` ([Observations](#observations-logging-and-retries)).

More: [Vector stores](https://farum-azula.org/components/spring-boot-starter-ai/vector-stores).

## RAG

A model knows only what it was trained on: not your handbook, your
catalog or yesterday's prices. **Retrieval-augmented generation (RAG)**
fixes that without retraining: before the model is called, the documents
closest to the question are found in a [vector store](#vector-stores)
and put into the user message, and the model is told to answer from
them. Filling the store is [ETL](#etl)'s part.

Two advisors do it, as in Spring AI (an **advisor** wraps the model
call; see [Advisors](#advisors)), for `call()` and `stream()` alike:

- `QuestionAnswerAdvisor`: one search with the user's text, the
  documents added by a template;
- `RetrievalAugmentationAdvisor`: retrieval in replaceable modules: the
  question rewritten, expanded into several, searched, joined, reranked
  or filtered, then put into the message.

Both use Spring AI's prompt templates. The starter adds no RAG advisor
to the clients by itself.

### QuestionAnswerAdvisor

The `rag` chapter of [example/ai_guide](../../../example/ai_guide/README.md)
stores a handbook (see [ETL](#etl)) and asks with this advisor. With
`spring.ai.model.chat: ollama` and `spring.ai.model.embedding: ollama`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class KnowledgeConfiguration {
  @Bean()
  VectorStore handbookStore(EmbeddingModel embeddingModel) =>
      SimpleVectorStore(embeddingModel);
}

@Service()
class LibraryDesk {
  LibraryDesk(ChatClientBuilder builder, VectorStore store)
    : chat = builder
          .defaultAdvisors([
            QuestionAnswerAdvisor(
              store,
              searchRequest: const SearchRequest(topK: 2),
            ),
          ])
          .build();

  final ChatClient chat;

  Future<String?> ask(String question) =>
      chat.prompt(question).call().content();
}
```

`ask('How long can I keep a book?')` searches the store with the user's
text (the `searchRequest`, default 4 documents, with its query
replaced), and replaces the user text with `promptTemplate` filled in:
`{query}` is the question, `{question_answer_context}` the documents'
texts, one a line (files stay). The default template, Spring AI's, tells
the model to answer from the context or say it cannot. `order` is 0.

The documents used are in the response's metadata (and in every chunk of
a stream):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> showSources(ChatClient chat) async {
  final response = await chat
      .prompt('Which novels are set in a desert?')
      .call()
      .chatResponse();
  final used =
      response?.metadata.values[QuestionAnswerAdvisor.retrievedDocumentsKey]
          as List<Document>?;
  for (final document in used ?? const <Document>[]) {
    print('${document.id} ${document.score}');
  }
}
```

### RetrievalAugmentationAdvisor

The same chapter's programmatic part: the question rewritten for the
search, and only the handbook's documents searched.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String?> owed(ChatClientBuilder builder, VectorStore store) {
  final rag = RetrievalAugmentationAdvisor(
    queryTransformers: [RewriteQueryTransformer(builder.build())],
    documentRetriever: VectorStoreDocumentRetriever(
      store,
      topK: 2,
      filterExpression: (_) => const FilterExpressionTextParser().parse(
        "collection == 'handbook'",
      ),
    ),
  );
  return builder
      .build()
      .prompt('Hi! I returned a book four days late, what do I owe?')
      .advisors([rag])
      .call()
      .content();
}
```

On each request a `RagQuery` (the user text, the prompt's messages as
`history`, the advisor context) goes through the **transformers**, the
**expander** (several queries), the **retriever** (all queries at once),
the **joiner**, the **post-processors**, and the **augmenter**, which
writes the original question with the documents into the user message:
rewritten queries serve the search only. The documents go into the
response's metadata under `RetrievalAugmentationAdvisor.documentContextKey`.

| Module | Default | Ships |
|---|---|---|
| `queryTransformers` | none | `RewriteQueryTransformer(chatClient)`, `CompressionQueryTransformer(chatClient)` (a follow-up made standalone from the history), `TranslationQueryTransformer(chatClient, targetLanguage:)` |
| `queryExpander` | none | `MultiQueryExpander(chatClient, numberOfQueries: 3, includeOriginal: true)` |
| `documentRetriever` | required | `VectorStoreDocumentRetriever(store, topK: 4, similarityThreshold: 0, filterExpression:)` (a function of the query) |
| `documentJoiner` | `ConcatenationDocumentJoiner()` | Each document once, the highest score first |
| `documentPostProcessors` | none | `DecisionDocumentReranker`, `DecisionDocumentFilter` ([Decisions](#decisions)) |
| `queryAugmenter` | `ContextualQueryAugmenter()` | Spring AI's template; with no document (and `allowEmptyContext: false`) the model is told the question is outside its knowledge base |

Each step is an interface (`QueryTransformer`, `QueryExpander`,
`DocumentRetriever`, ...): a retriever over a search engine is a class
with `retrieve(RagQuery)`. Give the transformers a client without the
RAG advisor, or every rewrite retrieves again.

### Filters per request

A filter limits the documents by their metadata at three levels: for
every search of an advisor (the `searchRequest`'s filter, or the
retriever's `filterExpression`), for each query (the retriever's function
reads `query.context`), and for one request, by an advisor param that
replaces the advisor's own filter:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String?> northBranch(ChatClient chat) => chat
    .prompt('What does a late return cost?')
    .advisors(
      [],
      params: {
        QuestionAnswerAdvisor.filterExpressionKey: "branch == 'north'",
        VectorStoreDocumentRetriever.filterExpressionKey:
            const FilterExpressionBuilder().eq('branch', 'north'),
      },
    )
    .call()
    .content();
```

The value is a `FilterExpression` or its text (blank keeps the
advisor's). Text is parsed as data, never run, but a filter a user writes
whole can widen what they see: build it from their values with
`FilterExpressionBuilder`. With [Sessions](#sessions) the session
advisor runs first, so `history` holds the conversation and the session
keeps the question as the user wrote it.

### What fails

| Thrown | When |
|---|---|
| `ArgumentError` | A `ContextualQueryAugmenter` template without both `{context}` and `{query}`, when it is used |
| `FormatException` | A filter param's text that is not a filter |

A question the store has nothing for is not an error: the default
augmenter has the model say it cannot answer.

### Properties

None: the advisors are objects, made in code or in `@Bean()` methods.

More: [RAG](https://farum-azula.org/components/spring-boot-starter-ai/rag).

## ETL

Before documents can be searched they must be read, cut into pieces a
model and a store can take, and written into a store: **ETL** (extract,
transform, load), as Spring AI calls it. A long text is split into
**chunks** (a few hundred tokens each) because a search should find the
paragraph that answers, and an embedding model has an input limit.

A `DocumentReader` has `read()`, a `DocumentTransformer`
`transform(documents)`, a `DocumentWriter` `write(documents)`, all
asynchronous (a reader reads a `Resource`: a file, an embedded resource,
a URL). A `VectorStore` is a `DocumentWriter`.

### A pipeline

The `rag` chapter of the AI guide reads its handbook, splits it by
tokens and stores the chunks. Declaratively, the pieces are beans: the
`Tokenizer` bean comes from `spring.ai.tokenizer.encoding: cl100k_base`
(see [Tokenizer](#tokenizer)) and `resources:handbook.md` is
`lib/resources/handbook.md`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class HandbookLoader {
  HandbookLoader(
    this.store,
    this.tokenizer,
    @Value('resources:handbook.md') this.handbook,
  );

  final VectorStore store;
  final Tokenizer tokenizer;
  final Resource handbook;

  Future<void> load() async {
    final documents = await TextReader(
      handbook,
      customMetadata: {'collection': 'handbook'},
    ).read();
    final chunks = await TokenTextSplitter(
      tokenizer: tokenizer,
      chunkSize: 60,
      minChunkSizeChars: 50,
    ).transform(documents);
    await store.write(chunks);
  }
}
```

The chapter's runner calls `load()` at start. Programmatically, the same
steps with every object made in code, and the store saved so the next
start loads the vectors instead of embedding the documents again:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<SimpleVectorStore> ingest(EmbeddingModel embeddings) async {
  final store = SimpleVectorStore(
    embeddings,
    batchingStrategy: TokenCountBatchingStrategy(
      TokenizerTokenCountEstimator(TokenEncoding.cl100kBase),
    ),
  );
  final read = await TextReader(
    FileSystemResource('handbook.txt'),
    customMetadata: {'collection': 'handbook'},
  ).read();
  final pieces = await TokenTextSplitter(
    tokenizer: TokenEncoding.cl100kBase,
    chunkSize: 300,
  ).transform(read);
  await store.write(pieces);
  await store.save(FileSystemResource('handbook-vectors.json'));
  return store;
}
```

### Readers

| Reader | Reads |
|---|---|
| `TextReader(resource, {encoding: utf8, customMetadata})` | One document of the whole text; metadata `charset` and `source` (the file name or URI) |
| `JsonReader(resource, {jsonKeysToUse, metadataGenerator})` | A document per object of an array (`readAt` an RFC 6901 pointer): a `key: value` line per key used; an object without them is its JSON (Spring AI writes Java's map text) |
| `MarkdownDocumentReader(resource, {horizontalRuleCreateDocument, includeCodeBlock, includeBlockquote, additionalMetadata})` | A document per heading (metadata `title`, `category` `header_1`..`header_6`); code blocks and quotes apart unless included; `.all(resources)` |

`MarkdownDocumentReader` joins paragraphs with a space (Spring AI glues
them). There is no PDF, Tika or HTML reader: a reader is a class of your
own with `read()`, for example on Mistral AI's OCR (each page as
Markdown, see [Images, audio and moderation](#images-audio-and-moderation)).
`ExtractedTextFormatter.format(pageText, pageNumber)` tidies page text:
blank lines collapsed, top and bottom lines (a running header, a page
number) deleted after the first pages, `leftAlignment`.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// The JSON: {"shelf": {"books": [{"title": "Dune", "summary": "Spice"}]}}
/// A JsonMetadataGenerator (metadataGenerator:) adds metadata per object.
Future<List<Document>> readBooks(Resource catalog) =>
    JsonReader(catalog, jsonKeysToUse: ['title', 'summary'])
        .readAt('/shelf/books');
```

### Transformers

`TokenTextSplitter` splits documents into chunks of `chunkSize` tokens,
cut after a sentence's end where it can. These are Spring AI's defaults;
the tokenizer is given (`TokenEncoding.cl100kBase`, `o200kBase`,
`bertBaseUncased`, the `Tokenizer` bean, or a model's own) instead of
built in. A chunk is its tokens decoded; with an `OffsetTokenizer`
(`bertBaseUncased`, whose decoded text is lower-case and without
accents) it is cut from the text itself, between two words, so it keeps
the text as written:

| Argument | Default | Meaning |
|---|---|---|
| `tokenizer` | required | What counts the tokens |
| `chunkSize` | `800` | The tokens of a chunk |
| `chunkOverlap` | `0` | The tokens a chunk shares with the one before it |
| `minChunkSizeChars` | `350` | The characters a chunk has before it may be cut at a punctuation mark |
| `minChunkLengthToEmbed` | `5` | Chunks of this many characters or fewer are dropped |
| `maxNumChunks` | `10000` | The most chunks of one document; the rest is one more chunk |
| `keepSeparator` | `true` | Whether new lines stay (`false` makes them spaces) |
| `punctuationMarks` | `['.', '?', '!', '\n']` | Where a chunk may be cut |

Every chunk keeps its document's metadata, gets `parent_document_id`,
`chunk_index`, `total_chunks` and a new id. A splitter of your own
extends `TextSplitter` with `splitText(text)`.

| Transformer | Does |
|---|---|
| `ContentFormatTransformer(formatter)` | Gives documents a `DefaultContentFormatter` (`metadataTemplate`, `textTemplate`, `excludedEmbedMetadataKeys`, `excludedInferenceMetadataKeys`; see [Embeddings](#embeddings)) |
| `KeywordMetadataEnricher(chatModel, keywordCount)` | Adds the keywords a chat model picks as `excerpt_keywords` (Spring AI's prompt; `.withTemplate` for your own) |
| `SummaryMetadataEnricher(chatModel, [SummaryType.previous, SummaryType.current, SummaryType.next])` | Adds the model's summaries of each document and its neighbours: `section_summary`, `prev_section_summary`, `next_section_summary` |

Both enrichers make one model call per document: enrich before
splitting, or only what needs it.

### Writers

`store.write(documents)` embeds and stores them.
`FileDocumentWriter('pages.txt', withDocumentMarkers: true).write(docs)`
writes documents into a text file, each after a line
`### Doc: <index>, pages:[<first>,<last>]` when asked (from the metadata
`page_number` and `end_page_number`); `metadataMode` and `append` are its
other options. It needs files: not on the web.

### What fails

| Thrown | When |
|---|---|
| `ArgumentError` | At the first split: `chunkSize` or `maxNumChunks` of 0 or less, `chunkOverlap` negative or not below `chunkSize`, a negative minimum, no punctuation marks. A JSON pointer naming nothing; a keyword count below 1; a blank file name |
| `FormatException` | A JSON array item that is not an object |
| `UnsupportedError` | `FileDocumentWriter` on the web |

### Properties

None of their own; `spring.ai.tokenizer.encoding` makes the `Tokenizer`
bean ([Tokenizer](#tokenizer)).

More: [ETL](https://farum-azula.org/components/spring-boot-starter-ai/etl).

## Tokenizer

A model reads **tokens**, not characters: pieces of words of a few bytes
each, which providers also bill by. Counting them decides how a text is
split for a store ([ETL](#etl)), how many documents go into one
embedding request ([Embeddings](#embeddings)), and when a conversation
is compacted ([Sessions](#sessions)).

The starter has OpenAI's two current byte-pair encodings, written in
Dart: `cl100k_base` (GPT-4 and GPT-3.5, and Spring AI's default) and
`o200k_base` (GPT-4o and later). They give the same tokens as tiktoken
for every text of jtokkit's reference files, on the VM, in AOT, in
Flutter and on the web, at about 25 MB of text a second compiled (the
starter's `benchmark/tokenizer_benchmark.dart`).

It also has BERT's uncased WordPiece encoding, `bert_base_uncased`
(30,522 tokens), which gte-small reads, the
[Supabase Edge Runtime's](#supabase-gte-small-in-the-edge-runtime)
embedding model: the text cleaned, CJK characters apart, accents
stripped, lower-cased, cut at spaces and punctuation, each word the
longest pieces of the vocabulary (`una`, `##ffa`, `##ble`) or `[UNK]`.
Its tokens are those of Hugging Face's tokenizers (without the `[CLS]`
and `[SEP]` a model adds), with the characters of Unicode 13.0. Its
`decode` gives the text lower-case, so it is an `OffsetTokenizer` too:
`encodeWithOffsets(text)` gives each token with the characters it was
read from and the word it is a piece of, and `TokenTextSplitter` cuts
the text itself.

### Counting tokens

Declaratively, `spring.ai.tokenizer.encoding` makes a `Tokenizer` bean
(the `TokenEncoding`) and a `TokenCountEstimator` bean that counts with
it:

```yaml
# lib/resources/application.yml
spring:
  ai:
    tokenizer:
      encoding: cl100k_base   # a build switch: this encoding's data is in the build
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class PromptBudget {
  PromptBudget(this.tokens);

  final TokenCountEstimator tokens;

  bool fits(String text, {int budget = 4000}) =>
      tokens.estimate(text) <= budget;
}
```

Programmatically, without the property:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

void count() {
  const text = 'Dune is a novel by Frank Herbert.';
  final tokens = TokenEncoding.cl100kBase.encode(text);
  print(tokens.length);
  print(TokenEncoding.cl100kBase.decode(tokens)); // the text again

  final estimator = TokenizerTokenCountEstimator(TokenEncoding.o200kBase);
  print(
    estimator.estimateMessages([
      SystemMessage('You recommend books.'),
      UserMessage('Something like Dune, but shorter.'),
    ]),
  );
}
```

`Tokenizer` is `encode` and `decode`; `TokenEncoding` adds its `name`
and `special` tokens. `TokenCountEstimator` counts a text (0 for
`null`), a message (its text and each file's MIME type and URI or base64
bytes) or messages. It is an estimate: providers add tokens of their own;
the response's `Usage` is what a call really used.

### Build switch and data

`spring.ai.tokenizer.encoding` (not in Spring AI) is read when
`build_runner` runs: the encoding it names is in the build (about 1 MB of
data for `cl100k_base`, 2 MB for `o200k_base`, 340 KB for
`bert_base_uncased`, decoded on first use) and the others are not;
without it, none is (the Supabase embedding model counts with
`bert_base_uncased`, so its data is in that build). Naming an encoding in code
(`TokenEncoding.cl100kBase`) also puts its data in the build. Both beans
are `@ConditionalOnMissingBean()`: a `Tokenizer` bean of your own (a
local model's vocabulary) replaces the encoding, and the estimator
counts with it.

| Takes tokens | How | Without one |
|---|---|---|
| `TokenTextSplitter` | `tokenizer:` (required) | — |
| `TokenCountBatchingStrategy` | a `TokenCountEstimator` (required) | a vector store batches 64 documents a call |
| `TokenCountTrigger`, `WindowCompactionStrategy` | an estimator (optional) | `cl100k_base`, as in Spring AI: its data is then in the build of an application that leaves the estimator out |

### Safe on any input

A special token's text inside a text (`<|endoftext|>` a user typed) is
read as ordinary text, so it cannot slip a control token into a count;
jtokkit, which Spring AI uses, throws there. A piece over 500 bytes (a
long run of letters, a base64 blob) is merged with a heap, as jtokkit's
`TokenEncoderLarge` does, in time in proportion to its length, not its
square: 320,000 letters take 86 ms instead of 23 s, same tokens.

### What fails

| Thrown | When |
|---|---|
| `ArgumentError: ... not a token of cl100k_base` | `decode` of an id that is no token of the encoding (bytes cut in the middle of a character are replaced, not refused) |
| The start fails: no `Tokenizer` (or `TokenCountEstimator`) bean | A bean asks for one and `spring.ai.tokenizer.encoding` is not set, or is set only in a profile's file, which the build does not read |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.tokenizer.encoding` | none | `cl100k_base`, `o200k_base` or `bert_base_uncased`: the encoding whose `tokenizer` and `tokenCountEstimator` beans are made; a build switch |

More: [Tokenizer](https://farum-azula.org/components/spring-boot-starter-ai/tokenizer).

## Sessions

A model remembers nothing between calls: every request must carry the
conversation it should know. A **session** keeps that conversation for
the application as a **log of events** (the messages, plus what the
framework or the application adds), and the session **advisors** put the
history into each prompt and write each turn into the log. Sessions are
Spring AI 2.1's replacement for the deprecated `ChatMemory`, which is not
ported.

### A conversation remembered

The AI guide's `sessions` chapter: a build switch, and a repository bean
saying where sessions are kept (here in memory):

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: ollama
    session:
      enabled: true      # the build switch: the sessions' module is in the build
      time-to-live: 1d   # how long a conversation is kept (default 60d)
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class SessionConfiguration {
  @Bean()
  SessionRepository sessionRepository() => InMemorySessionRepository();
}

@Service()
class Assistant {
  Assistant(ChatClientBuilder builder, SessionService sessions)
    : chat = builder
          .defaultSystem('You are a friendly librarian. Answer briefly.')
          .defaultAdvisors([SessionMemoryAdvisor(sessions)])
          .build();

  final ChatClient chat;

  /// Every request names its session.
  Future<String?> say(String sessionId, String text) => chat
      .prompt(text)
      .advisors([], params: SessionAdvisors.session(sessionId))
      .call()
      .content();
}
```

After `say('ann', 'Hi, my name is Ann.')`, `say('ann', 'What is my
name?')` answers Ann. Programmatically, without the property or beans:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<String?> askBob(ChatModel chatModel) {
  final sessions = DefaultSessionService(InMemorySessionRepository());
  final chat = ChatClient.builder(
    chatModel,
  ).defaultAdvisors([SessionMemoryAdvisor(sessions)]).build();
  return chat
      .prompt('What is my name?')
      .advisors([], params: SessionAdvisors.session('bob'))
      .call()
      .content();
}
```

`SessionAdvisors.session(id)` is the param `chat_memory_conversation_id`
(Spring AI's key); the session is made on its first request. Derive the
id from the authenticated user, never from an unchecked request value: a
user who can name another's id reads that conversation.

### The advisors

`SessionAdvisors.of(service, ...)` gives both advisors in their places:

| Advisor | Order | Does |
|---|---|---|
| `SessionMemoryAdvisor(service, {eventFilter, messageFilter})` | `highestPrecedence + 1000`, inside the tool loop | Puts the session's active view into the prompt, writes the new user message or tool results, then the answer (every tool round) |
| `SessionTurnAdvisor(service, {compactionTrigger, compactionStrategy, asyncCompaction, sessionIdInToolContext})` | `highestPrecedence + 200`, outside the tool loop | Answers tool calls an earlier request left unanswered, writes the results of a loop that ended without the model (`returnDirect`, a limit), compacts after the turn, puts the session id into the tool context |

`SessionMemoryAdvisor` alone remembers. `messageFilter` decides what is
written (`MessageFilter.skipEmptyMessages`; tool calls always). A request
narrows its history with the param `eventFilterContextKey`, an
`EventFilter` such as `EventFilter.lastN(10)`.

### SessionService and the log

`SessionService` (`DefaultSessionService(repository, {defaultTimeToLive:
60 days, allowSystemMessages: false})`) creates, finds and deletes
sessions, appends `SessionEvent`s to the log (which only grows) and
reads it (`getEvents`, `getMessages`, `getActiveMessages`,
`searchEvents`); every method returns a `Future`.
`appendEvents(sessionId, events, expectedVersion)` appends only while
the log is still at the version the caller read.

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> review(SessionService sessions) async {
  await sessions.create(
    CreateSessionRequest(
      id: 'ann',
      timeToLive: const Duration(days: 7),
      metadata: {SessionAttributes.principalName: 'ann@library.example'},
    ),
  );
  await sessions.appendEvent(
    SessionEvent(
      sessionId: 'ann',
      type: EventType.of('HOLD_PLACED'), // an event type of your own
      payload: {'isbn': '978-0441013593'},
    ),
  );
  final recent = await sessions.getEvents(
    'ann',
    EventFilter(messageTypes: {MessageType.user}, window: EventWindow.last(20)),
  );
  final found = await sessions.searchEvents(
    'ann',
    EventQuery(['whale', 'ship'], matchMode: MatchMode.all),
  );
  print('${recent.length} recent, ${found.length} about whales');
}
```

`EventFilter` also leaves out synthetic events (`excludeSynthetic`) or
reads the active view only; a window moves back to its turn's start.
`EventQuery` searches keywords, case ignored: 1 to 20 of at most 200
characters, pages of 1 to 100 (10), at most 1,000 matches. An expired
session stays until `deleteExpiredSessions(DateTime.now().toUtc())`,
called for example from a `@Scheduled` method.

### Compaction

A long conversation costs tokens on every call and outgrows the model's
context window. A **compaction** replaces the older part of the active
view with a summary, or leaves it out; the log keeps everything.

| Piece | Ships |
|---|---|
| Trigger | `TurnCountTrigger(maxTurns)`, `TokenCountTrigger(threshold, [estimator])` (`cl100k_base` unless given), `CompositeCompactionTrigger.anyOf` |
| Strategy | `WindowCompactionStrategy(window:, tokenCountEstimator:, summarizer:)`: keeps `CompactionWindow.lastEvents(20)`, `lastTurns(n)` or `tokenBudget(n)`; no summarizer, no summary |
| Summarizer | `ChatModelSummarizer(chatModel, {overlapSize: 2})`, Spring AI's prompt; a small model is enough |

Declaratively, on beans (with `spring.ai.tokenizer.encoding` for the
estimator):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class AssistantConfiguration {
  @Bean()
  ChatClient assistantChat(
    ChatClientBuilder builder,
    SessionService sessions,
    ChatModel chatModel,
    TokenCountEstimator tokens,
  ) => builder
      .defaultAdvisors(
        SessionAdvisors.of(
          sessions,
          compactionTrigger: TokenCountTrigger(6000, tokens),
          compactionStrategy: WindowCompactionStrategy(
            window: const CompactionWindow.lastTurns(10),
            tokenCountEstimator: tokens,
            summarizer: ChatModelSummarizer(chatModel),
          ),
          asyncCompaction: true, // after the answer, in the background
        ),
      )
      .build();
}
```

Programmatically, asked for directly:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<void> compactNow(SessionService sessions, ChatModel chatModel) async {
  final result = await sessions.compact(
    'ann',
    TurnCountTrigger(20),
    WindowCompactionStrategy(summarizer: ChatModelSummarizer(chatModel)),
  );
  if (!result.isUnchanged) {
    print('covered ${result.coveredEventCount} events, '
        'saved about ${result.tokensEstimatedSaved} tokens');
  }
}
```

A failed compaction is logged and leaves the log unchanged; a compaction
another writer overtakes is made again, at most
`DefaultSessionService.maxRebases` (2) times. A compaction in the
background (`asyncCompaction: true`) is handed to the `workTracker` of
`SessionAdvisors.of` (the context's `BackgroundWorkTracker` bean, so a
function is kept alive until it ends); by default nobody waits for it.

### Sessions and thinking

Anthropic binds each thinking block to everything before it (the system
prompt, the tools, the earlier messages): a block sent back after that
changed is refused with a 400 (Claude Fable 5.2, Mythos 5.1 and 5.2;
possibly the other models with preserved thinking). A session's
compaction replaces or leaves out what came before the turns it keeps,
and a window (`EventFilter.lastN`) that cuts older events does the same
on every request. So the memory advisor marks those messages
(`AssistantMessage.historyChanged`: a model's message the newest
compaction carried over, or one a window kept after cutting older
events) and Anthropic's request leaves their thinking out, as
Anthropic's documentation asks; the other providers send it. The
messages written after a compaction keep theirs (the oldest blocks are
left out, never one between two kept). The log keeps every message as it
was. Compact rarely, in large steps; a sliding window drops the history's
thinking on every request.

### The recall tool

What a compaction took out of the view is still in the log.
`SessionRecallTools(sessions, {pageSize: 10, maxTextLength: 1000})` gives
the model a tool, `conversation_search`, that searches it by keywords:
`builder.defaultAdvisors(SessionAdvisors.of(sessions,
sessionIdInToolContext: true)).defaultTools([SessionRecallTools(sessions)])`
(the tool reads the session id from the tool context).

### Repositories: in memory and JDBC

`InMemorySessionRepository` keeps sessions in the process. With
`spring.ai.session.repository.jdbc.enabled: true`,
`JdbcSessionRepository` keeps them on the application's PostgreSQL or
SQLite `DataSource`, its writes joining the application's transactions.
The `DataSource` is the data starter's (`spring_boot_starter_data`, a
dependency of this starter: `spring.datasource.*`), which ships no
driver: add the driver package to `pubspec.yaml` (`sqlite3` or
`postgres`) and run `build_runner` again, and import
`package:spring_boot_starter_data/spring_boot_starter_data.dart` for its
types. The schema (Spring AI's tables, every
statement `IF NOT EXISTS`) is made on embedded databases, or with
`initialize-schema: always`:

```yaml
spring:
  datasource:
    url: postgresql://library:${DB_PASSWORD}@localhost/library
  ai:
    session:
      enabled: true
      repository:
        jdbc:
          enabled: true            # the build switch of the JDBC module
          initialize-schema: always
          indexed-attributes: [agentName]
```

Programmatically, on a `DataSource` of your own:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show DataSource, SqlInitMode;

SessionService jdbcSessions(DataSource dataSource) => DefaultSessionService(
  JdbcSessionRepository(
    dataSource,
    indexedAttributes: {SessionAttributes.agentName},
    schemaInitializer: JdbcSessionRepositorySchemaInitializer(
      dataSource,
      mode: SqlInitMode.always,
    ),
  ),
);
```

On JDBC, `findByMetadata` finds only by indexed keys (the principal and
`indexed-attributes`). Another store (MongoDB, a key-value store) is a
`SessionRepository` bean of your own; `SessionEventCodec` turns events
into storable text and back.

### What fails

| Thrown | When |
|---|---|
| `StateError: No session id in the advisor context. Give it on every request: .advisors([], params: SessionAdvisors.session(sessionId))` | A request through a session advisor without a session id |
| `ArgumentError: Storing a SystemMessage in session <id> is disabled. ...` | A system message written to the log without `allow-system-messages: true` |
| `SessionAlreadyExistsException` | `create` with an id that exists |
| `ArgumentError` | A trigger without a strategy or the reverse; `EventType.of` with a name not of capitals, digits, `_` and `.` (capital first, at most 64); `appendEvents` with no events, another session's, or an id already logged |
| `StateError: No JdbcSessionRepositoryDialect for database '<name>'; supported: postgresql, sqlite. ...` | The JDBC repository on another database |

The `sessionService` bean needs exactly one `SessionRepository` bean.

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.session.enabled` | `false` | The sessions' module in the build and the `sessionService` bean; a build switch (Spring AI adds the module as a dependency) |
| `spring.ai.session.time-to-live` | `60d` | How long a session lives unless its request says |
| `spring.ai.session.allow-system-messages` | `false` | Whether system messages may be stored in the log |
| `spring.ai.session.repository.jdbc.enabled` | `false` | The JDBC module and the `jdbcSessionRepository` bean; a build switch |
| `spring.ai.session.repository.jdbc.initialize-schema` | `embedded` | When the tables are made: `embedded`, `always`, `never` |
| `spring.ai.session.repository.jdbc.indexed-attributes` | none | Metadata keys indexed for `findByMetadata`, besides the principal |

`schema`, `platform` and `continue-on-error` (`true`) under the same
prefix change the schema script.

On Supabase over the REST API (an Edge Function, or a server without
SQL), `spring_boot_starter_supabase` keeps them in the project:
`spring.ai.session.repository.supabase.enabled: true` (its README's
"Sessions: `SupabaseSessionRepository`"; the tables come from its
migrations command).

More: [Sessions](https://farum-azula.org/components/spring-boot-starter-ai/sessions).

## MCP server

The **Model Context Protocol** (MCP) is an open protocol through which an
AI client (an IDE, a desktop assistant, another application) uses what an
application offers: **tools** it may call, **resources** it may read (a
text or a file at a URI), **prompts** it may fill in, and **completions**
of their arguments. With `spring.ai.mcp.server.enabled: true` your
application is such a server: the `@McpTool`, `@McpResource`,
`@McpPrompt` and `@McpComplete` methods of its beans become its
features, their JSON Schemas written at build time, as for `@Tool`.

One server answers every revision of the protocol: 2025-03-26 to
2025-11-25, with `initialize` and sessions, and 2026-07-28 (each request
stands alone: `server/discover`, the version in each request, cache
hints, pages, `subscriptions/listen`). It serves over stdio (a client
starts it as a process) or over HTTP (the web starter serves it). No chat
model is needed.

### A server on stdio

The AI guide's `mcp-server` chapter: a library's catalog and opening
hours. stdout carries the protocol, so the logs go to stderr and no
banner is printed (the server refuses to start otherwise):

```yaml
# lib/resources/application.yml
spring:
  main:
    banner-mode: off           # stdout is the protocol's
  ai:
    mcp:
      server:
        enabled: true          # the build switch: the server is in the build
        stdio: true            # on stdin and stdout, not HTTP
        name: lantern-library
        version: 1.0.0
        instructions: The Lantern Library's catalog and opening hours.

logging:
  console:
    target: stderr             # the logs off stdout
```

Declaratively, annotated methods of a bean:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Introspected()
class CatalogBook {
  const CatalogBook({
    required this.title,
    required this.author,
    required this.onShelf,
  });

  final String title;
  final String author;
  final bool onShelf;
}

@Component()
class LibraryMcp {
  static const _catalog = [
    CatalogBook(title: 'Dune', author: 'Frank Herbert', onShelf: true),
    CatalogBook(title: 'Solaris', author: 'Stanisław Lem', onShelf: false),
  ];

  @McpTool(description: 'Find a book of the catalog by a word of its title')
  List<CatalogBook> findBooks(
    @McpToolParam(description: 'A word of the title') String word,
  ) => [
    for (final book in _catalog)
      if (book.title.toLowerCase().contains(word.toLowerCase())) book,
  ];

  /// Changes once a day: a client may keep it an hour, shared caches too.
  @McpResource(
    uri: 'library://opening-hours',
    description: 'When the library is open',
    ttlMs: 3600000,
    cacheScope: McpCacheScope.public,
  )
  String openingHours() => 'Weekdays 9:00-18:00, Saturday 10:00-16:00.';

  @McpPrompt(description: 'Ask for a recommendation in a genre')
  String recommend(
    @McpArg(description: 'The genre', required: true) String genre,
  ) => 'Recommend one $genre book of the Lantern Library catalog.';
}
```

Programmatically, the same kind of tool as a **specification bean**:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class McpSpecifications {
  @Bean()
  McpToolSpecification readerCount() => McpToolSpecification(
    const McpToolDefinition(
      name: 'readerCount',
      description: 'How many readers are in the library now',
      inputSchema: {'type': 'object'},
    ),
    (context, arguments) => McpCallToolResult.text('42'),
  );
}
```

A client starts it with `dart run bin/main.dart` (or the compiled
executable); it ends when the client closes stdin, so `main` must not
close the context. Over HTTP (no `stdio`) the
server is the `mcpHttpServerTransport` handler, which the web starter
serves at `http://localhost:8080/mcp`. A browser build has none of the
server's code (a page listens on no port and has no stdin), and its start
fails if the property is `true`.

### The annotations

| Annotation | Makes | Notable fields |
|---|---|---|
| `@McpTool` | A tool | `name` (the method's), `title`, `description` (the method's name), `annotations` (`McpToolAnnotations`: read-only, destructive, idempotent, open-world hints), `generateOutputSchema` (the result's schema and `structuredContent`), `icons`, `meta`, `requiredCapabilities` |
| `@McpToolParam` | An argument's schema | `description`, `required` (`true`; never for a nullable parameter or one with a default), `header`: a 2026-07-28 client also sends it as `Mcp-Param-<name>` (a string, an integer or a boolean; another fails the start) |
| `@McpResource` | A resource; a URI with `{variables}` is a resource template, the variables its parameters | `uri`, `name`, `title`, `description`, `mimeType` (`text/plain`), `annotations` (`McpAnnotations`: audience, priority, last modified), `ttlMs` (`0`) and `cacheScope` (`private`): how long and by whom a 2026-07-28 client may keep a read |
| `@McpPrompt`, `@McpArg` | A prompt and its arguments | `name`, `title`, `description`; `@McpArg(required:)` is `false` by default |
| `@McpComplete` | The values an argument may take | `prompt:` or `uri:` (a resource template) |
| `@McpProgressToken()` | On a parameter: the request's progress token | |

A parameter of type `McpRequestContext` gets the request (below), one of
type `McpMeta` the request's `_meta`. `meta` is a constant map (the
`_meta` of the definition). A tool, resource or prompt whose
`requiredCapabilities` the client does not declare is answered `-32021`
before its method runs (2026-07-28 only; the other revisions ignore it,
and the cache hints, without a warning). A method may return a `Future`;
a tool's `String` is its text, `null` is `Done`, any other value its JSON
(and `structuredContent` with `generateOutputSchema`).

A template's variable is **one path segment**: a URI whose variable
decodes to a value with `/` or `\`, or to `.` or `..`, matches no
template, so a handler that reads a file named by a variable stays in its
directory (`library://guides/%2E%2E%2Fsecrets` calls nothing):

```dart
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class Guides {
  @McpResource(uri: 'library://guides/{name}', mimeType: 'text/markdown')
  Future<String> guide(String name) =>
      File('/srv/library/guides/$name.md').readAsString();
}
```

### Asking the client

Through its `McpRequestContext` a handler sends progress
(`progress(n, total:, message:)`) and log messages (`log(level, data)`),
and, in a session, asks its client: `createMessage` (the client's model,
sampling), `elicit` (the client's user) and `listRoots`, each waiting
`spring.ai.mcp.server.request-timeout` (20 seconds) at most. A client's
changed roots reach the server's `rootsChangeHandlers`, which an
`McpServerCustomizer` bean adds:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class RootsLog implements McpServerCustomizer {
  @override
  void customize(McpServerSpec spec) {
    spec.rootsChangeHandlers.add(
      (context, roots) => print('${context.clientInfo?.name}: $roots'),
    );
  }
}
```

The 2026-07-28 revision deprecates roots, sampling and logging (removed
at the earliest in the first revision on or after 2027-07-28), and has no
session to ask in: a handler asks with a multi round-trip request
instead.

### Multi round-trip requests

A tool's, resource's or prompt's handler that needs input returns an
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
client (at most `McpServer.maxInputRounds`, 10, times), so one handler
serves every revision.

Declarative, an `@McpTool` method:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class ReadingRooms {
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
            'properties': {
              'ok': {'type': 'boolean'},
            },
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
}
```

```yaml
spring.ai.mcp.server.modern:
  request-state-secret: ${MCP_REQUEST_STATE_SECRET}  # 32 bytes or more
  request-state-ttl: 10m                             # the default
```

Programmatic, a server of your own:

```dart
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

final server = McpServer(
  const McpImplementation(name: 'library', version: '1.0.0'),
  tools: [
    McpToolSpecification(
      const McpToolDefinition(
        name: 'book_room',
        inputSchema: {'type': 'object'},
      ),
      (context, arguments) => context.elicitResult('confirm') == null
          ? McpInputRequiredResult.elicit(
              'confirm',
              const McpElicitRequest('Book a reading room?'),
            )
          : McpCallToolResult.text('Booked'),
    ),
  ],
  requestStateCodec: McpHmacRequestStateCodec.ofSecret(
    Platform.environment['MCP_REQUEST_STATE_SECRET']!,
  ),
);
```

The state is signed (HMAC-SHA-256), not hidden: keep secrets out of it,
or give an `McpRequestStateCodec` bean that encrypts. It is bound to the
request's method, its tool, resource or prompt, a digest of its
arguments, the transport's principal and an expiry; a retry whose state
does not open is refused (`-32602`). It bounds a replay, it does not make
a state single-use. A retry's read is marked not to be kept (`ttlMs: 0`,
`private`). A stateless request of an earlier revision has nobody to ask.

Without `request-state-secret` each process has a random key (a warning
the first time it seals), the same in every isolate of the web server's
pool (`server.isolates.count`): a retry must reach the process that
sealed its state, so instances behind a load balancer share the secret.
On a cloud platform (`CloudPlatform`: Kubernetes, Cloud Foundry,
Heroku and others), where an application usually runs as replicas, the `modern`
server without the secret warns when it starts. With a pool, the
sessions of the earlier revisions (`protocol: streamable`) and the
`subscriptions/listen` streams stay in the isolate that has them, and the
pool's warning names them: another isolate does not know a session, and
a notification raised in one isolate reaches its own streams only. A
client asks again at most 10 times (`McpClient.maxInputRounds`), each
round within `request-timeout`; an input request it has no handler for
fails the call.

### Specification beans, tool beans and customizers

Everything an annotation makes can be a bean of its specification:
`McpToolSpecification`, `McpResourceSpecification`,
`McpResourceTemplateSpecification`, `McpPromptSpecification` and
`McpCompletionSpecification`, each a definition and a handler. The
application's `ToolCallback` beans (a `FunctionToolCallback`, a provider
of your own) are the server's tools too; a `@Tool` method is the chat
client's, not the server's. `tool-response-mime-type.<tool>` set to an
`image/...` type sends a tool's text as an image's base64. The tools of
the application's own MCP clients are left out unless
`expose-mcp-client-tools: true`. `McpServerCustomizer` beans change the
server's `McpServerSpec` (above), and an `McpServer` bean of your own
replaces the starter's.

A server made entirely in code, with the HTTP bounds of the next section
as arguments (here the application's `ToolCallback`s, without those that
require confirmation):

```dart
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

McpHttpServerTransport libraryServer(List<ToolCallback> tools) {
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
  return McpHttpServerTransport(
    server,
    maxSessionsPerClient: 100,
    maxStreamsPerSession: 2,
    maxListenStreamsPerClient: 16,
  );
}

/// The same server on stdin and stdout instead.
Future<void> serveOnStdio(McpServer server) =>
    McpStdioServerTransport(server, input: stdin, output: stdout).serve();
```

An `McpHttpServerTransport` bean of your own replaces the starter's.

### Transports, limits and origins

| `spring.ai.mcp.server.protocol` | Revisions | How it answers |
|---|---|---|
| `streamable` (default) | 2025-03-26 to 2025-11-25 | With sessions (`Mcp-Session-Id`), a `GET` stream of the server's own messages, `DELETE` to end one; a session unused for `session-idle-timeout` (30 minutes) ends |
| `stateless` | the same | Every request alone, only `POST`; no requests to the client |
| `modern` | 2026-07-28 | No session; `server/discover`, cache hints, pages, `subscriptions/listen` |

There is no HTTP+SSE transport (deprecated). A browser origin is refused
(`403`) unless `allowed-origins` or `allowed-origin-patterns` names it
(none by default, so no web page can call a server on the user's
machine). What one client may hold is bounded:

```yaml
spring:
  ai:
    mcp:
      server:
        enabled: true
        max-sessions: 1000
        max-sessions-per-client: 100     # then 429
        max-resource-subscriptions: 100  # a session's, a listen stream's
        max-request-size: 16777216       # bytes, then 413
        expose-tools-requiring-confirmation: false
        streamable-http:
          max-streams-per-session: 2     # GET streams, then 409
        modern:
          max-listen-streams-per-client: 16  # then 429
          max-listen-streams: 1000           # all clients, then 503
```

A client is its address (`ServerHttpRequest.remoteAddress`); an IPv6
client is its `/64`. Behind a proxy that does not pass it on, every
client has the proxy's. A size or a limit of 0 or less stops the start.
None of these limits is in Spring AI.

### MCP servers and Spring Security

With `spring_boot_starter_security`, the MCP endpoint is a web endpoint
like any other: the security chain authenticates each request (HTTP
Basic, a session or a bearer token) before the transport sees it. Method
security applies to MCP methods, because the server calls them through
the bean's proxy:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';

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
whose rule applies there too, or reads the user from
`SecurityContextHolder.getContext().authentication`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';

@Service()
class CatalogService {
  @PreAuthorize("hasRole('ADMIN')")
  String remove(String isbn) => 'removed $isbn';
}

@Configuration()
class CatalogSpecifications {
  @Bean()
  McpToolSpecification removeBook(CatalogService catalog) =>
      McpToolSpecification(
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
        (context, arguments) => McpCallToolResult.text(
          catalog.remove(arguments['isbn']! as String),
        ),
      );
}
```

| Case | The client gets |
|---|---|
| Any call | The user of its own request, in every protocol (`streamable`, `stateless`, `modern`) |
| A denied tool call | A result with `isError: true` and the text `Access Denied` (the `ToolExecutionExceptionProcessor` decides, as for any tool failure) |
| A denied resource read or prompt | The JSON-RPC error `-32603` `Internal error`; neither answer names the rule that failed |
| `tools/list`, `resources/list`, `prompts/list` | Every method, those the user may not call too, as Spring AI's server does; when the list itself is private, put the endpoint behind a URL rule (`requestMatchers('/mcp').hasRole(...)`) |
| Its own session | A Streamable HTTP session belongs to the user who opened it: another user's request with its `Mcp-Session-Id` is `404`, as is a request without a user, and a request with a user to a session opened without one |
| stdio | No request and nobody signed in: a secured method is always denied (`AuthenticationCredentialsNotFoundException`, a tool error) |

The security starter's `test/mcp_security_test.dart` tests all of this.

### Tool errors and tools requiring confirmation

| A tool | The client gets |
|---|---|
| throws an `McpError` | That JSON-RPC error |
| throws an `Exception` | A result marked `isError`: the message of the application's `ToolExecutionExceptionProcessor` (the exception's message, without its type) |
| throws an `Exception` with no text of its own | `Exception occurred in tool: <name> (<type>)` |
| throws an `Error` (a bug) | A bare internal error, nothing more |

The whole failure is logged on the server. A tool the chat loop's
confirmation policy names (`@Tool(requiresConfirmation: true)`,
`spring.ai.tools.confirmation.tools`, a `ToolCallConfirmationPolicy`
bean; see [Tools](#tools)) is not offered over MCP, with a warning,
because an MCP client calls it without the application's confirmation; a
call a policy names by its arguments is refused (`The tool <name>
requires a person's confirmation for these arguments, which an MCP client
does not ask the application for`). With
`expose-tools-requiring-confirmation: true` they are offered, marked
`destructiveHint`.

### What fails

| Message | Cause |
|---|---|
| `MCP over stdio writes its messages on stdout, so nothing else may: set logging.console.target: stderr and spring.main.banner-mode: off` | `stdio: true` with logs or a banner on stdout |
| `spring.ai.mcp.server.enabled is true in a browser build, where an MCP server cannot run: ...` | The property in a web build |
| `spring.ai.mcp.server.modern.request-state-secret must be at least 32 bytes; it is <n>` | A short secret |
| A validation error naming the property | A size or limit of 0 or less (`@Positive`) |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.mcp.server.enabled` | `false` | The application is an MCP server (build switch) |
| `spring.ai.mcp.server.stdio` | `false` | On stdin and stdout instead of HTTP (build switch) |
| `spring.ai.mcp.server.name`, `version`, `instructions` | `mcp-server`, `1.0.0`, none | What the server says of itself |
| `spring.ai.mcp.server.protocol` | `streamable` | `streamable`, `stateless` or `modern` |
| `spring.ai.mcp.server.request-timeout` | `20s` | How long a request of the server to a client waits |
| `spring.ai.mcp.server.allowed-origins`, `allowed-origin-patterns` | none | The browser origins taken |
| `spring.ai.mcp.server.streamable-http.mcp-endpoint` | `/mcp` | The path (`modern.mcp-endpoint` for `modern`) |
| `spring.ai.mcp.server.modern.request-state-secret`, `request-state-ttl` | none (a random key of the process), `10m` | The sealed state of multi round-trip requests |
| `spring.ai.mcp.server.tool-callback-converter` | `true` | Whether the `ToolCallback` beans are its tools |
| `spring.ai.mcp.server.expose-mcp-client-tools` | `false` | Whether the application's MCP clients' tools are its tools too |
| `spring.ai.mcp.server.expose-tools-requiring-confirmation` | `false` | Whether tools requiring confirmation are offered, marked destructive |
| `spring.ai.mcp.server.annotation-scanner.enabled` | `true` | Whether the annotated methods are its features |
| `spring.ai.mcp.server.session-idle-timeout` | `30m` | A session unused this long ends |
| `spring.ai.mcp.server.tool-response-mime-type.<tool>` | none | The MIME type of a `ToolCallback` bean's result |

The limits and their defaults are in the YAML of "Transports, limits and
origins" above.

More: [MCP server](https://farum-azula.org/components/spring-boot-starter-ai/mcp-server).

## MCP client

The other side of [MCP](#mcp-server): with
`spring.ai.mcp.client.enabled: true` the application is a client of the
MCP servers it names, each started as a process (stdio) or reached over
HTTP. Their tools become tools of your chat clients, so a model can use a
file system server, a browser server or another company's API without
code of yours; and each server's `McpClient` is there to use directly.

### Using a server's tools

This application starts the library server of [MCP server](#mcp-server)
as a process (compiled there with `dart compile exe bin/main.dart -o
library_server`), lets the model call its tools, then reads a resource
and calls a tool without the model. (The AI guide does the same with one
application and a Spring profile per side, the settings of each in its
`application-<profile>.yml`.)

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: ollama
    mcp:
      client:
        enabled: true          # the build switch: the client is in the build
        name: lantern-assistant
        stdio:
          connections:
            library:
              command: /srv/library_server/library_server  # the server's executable
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class LibraryAssistant implements ApplicationRunner {
  LibraryAssistant(this.builder, this.mcpTools, this.clients);

  final ChatClientBuilder builder;
  final McpToolCallbackProvider mcpTools; // the bean `mcpToolCallbacks`
  final McpClients clients;

  @override
  Future<void> run(ApplicationArguments args) async {
    // Declarative: the servers' tools for the model.
    final answer = await builder
        .build()
        .prompt('Is Dune in the catalog, and is it on the shelf?')
        .tools([mcpTools])
        .toolContext({'reader': 'ann', 'password': 'never sent'})
        .call()
        .content();
    print(answer);

    // Programmatic: the server's client, without a model.
    final library = clients['library'];
    final hours = await library.readResource('library://opening-hours');
    for (final content in hours.contents.whereType<McpTextResourceContents>()) {
      print('${content.uri}: ${content.text}');
    }
    final count = await library.callTool('readerCount', const {});
    print(count.content.map((block) => block.toJson()['text']).join());
  }
}

@Configuration()
class McpConfiguration {
  /// The reader's id may go to the servers (as `_meta`), nothing else.
  @Bean()
  ToolContextToMcpMetaConverter mcpMeta() => ToolContextToMcpMetaConverter.of(
    (context) => {'reader': ?context.values['reader']},
  );
}
```

`mcpToolCallbacks` is an `AsyncToolCallbackProvider`: give the provider
itself to `tools(...)` or `defaultTools(...)`, not the callbacks it
returned once, and `ChatClient` resolves it for each request. A legacy
server's tools are listed at startup and again when it says they changed;
a 2026-07-28 connection's are resolved for each request (see client
scopes below). An `McpToolFilter` bean picks the tools and
`McpToolNamePrefixGenerator` names them (unique names, `alt_<n>_` on a
clash); for 2026-07-28 connections `McpModernToolFilter` and
`McpModernToolNamePrefixGenerator` (`<connection>_<tool>`). None of the
tool context goes to a server unless a `ToolContextToMcpMetaConverter`
bean says what: `.of(...)` for some keys, `.defaultConverter` for all
(Spring AI's default). A server that does not answer is left out and
tried again after `modern.unreachable-cool-down`.

### Connections

| Connections | Each is |
|---|---|
| `spring.ai.mcp.client.stdio.connections.<name>` (`command`, `args`, `env`) | A process |
| `spring.ai.mcp.client.stdio.servers-configuration` | A JSON file of servers in Claude Desktop's format (`resources:mcp-servers.json`), a process each |
| `spring.ai.mcp.client.streamable-http.connections.<name>` (`url`, `endpoint` `/mcp`, `protocol`, `client-scope`, `listen`) | An HTTP server: `protocol: legacy` (default; `initialize` and a session) or `modern` (2026-07-28); `listen: true` for the server's notifications |

The HTTP connections go through the application's `HttpTransport` and
its allowed addresses (each connection's host on its port; see
[Outgoing addresses](#outgoing-addresses)). A client answers its
server's sampling, elicitation and roots requests (a 2026-07-28 one: the
input requests of a multi round-trip request, then asks again) and
consumes its log messages, progress and list changes, through methods of
beans and `McpClientCustomizer` beans:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class LibraryMcpHandlers {
  @McpLogging(clients: ['library'])
  void log(McpLoggingMessage message) =>
      print('library ${message.level.name}: ${message.data}');

  @McpProgress(clients: ['library'])
  void progress(McpProgressNotification progress) =>
      print('library ${progress.progress}/${progress.total}');

  @McpToolListChanged(clients: [])
  void toolsChanged(List<McpToolDefinition> tools) =>
      print('tools now: ${tools.map((tool) => tool.name).join(', ')}');
}

@Component()
class LibraryRoots implements McpClientCustomizer {
  @override
  void customize(String name, McpClientSpec spec) {
    if (name == 'library') {
      spec.roots = [const McpRoot('file:///srv/library', name: 'library')];
      spec.requestTimeout = const Duration(minutes: 2);
    }
  }
}
```

`@McpSampling` and `@McpElicitation` (one method a client) answer the
server's requests; `@McpResourceListChanged` and `@McpPromptListChanged`
complete the list.

### MCP servers over stdio

A stdio connection starts its server as a process, so it needs `dart:io`:
a browser build has HTTP connections only. The process gets only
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
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<McpClient> startLibrary() async {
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
  return library;
}
```

A client made in code works through its own methods (`listTools`,
`callTool`, `readResource`, `getPrompt`, `close`); to give its tools to a
model, wrap it in `McpToolCallbackProvider([library])` and call its
`afterPropertiesSet()` once.

### What a server cannot do to the application

What a server sends cannot fail the application: a message it cannot read
is dropped and logged; a message over
`spring.ai.mcp.client.max-message-size` (16 MB) is skipped (stdio) or
fails its request (HTTP; a notification's, an answer's or the end of a
session's body too: it is read and dropped up to that size); a
notification, an answer or the end of a session waits `request-timeout`
at most; a result whose fields have the wrong types is an `McpError` (a
tool's reaches the model as the tool's failure); a list whose server
repeats its cursor or gives more than `McpClient.maxPages` pages (1000)
fails; and once a stdio server's process ends, or the client is closed,
every request fails at once (the process is not started again).

An HTTP answer that is no JSON-RPC message (a page that answered in the
server's place) fails its request with an `McpError` that names the
status, the server, the method, the size and the content type, never the
body: `HTTP 200 from the MCP server at https://tools.example/mcp: its
answer to tools/list is no JSON-RPC answer (5120 bytes, text/html)`. A
listen request (`listen: true`) answered `200` with no event stream is
not read as one. With `protocol: modern` (2026-07-28, where every
request may be answered with JSON or an event stream) a JSON answer is
the JSON-RPC answer that ends `subscriptions/listen` at once: an error
refused it and is logged as a warning. Any other answer, in either
protocol (the earlier revisions answer the listen `GET` with an event
stream or `405` only), is logged as a warning naming the status and the
content type, never the body. Then nothing listens to the server's
notifications; requests are not affected.

An HTTP exchange whose `request-timeout` runs out is given up: aborted
before its headers, its body cancelled after them, so a body that
trickles or an event stream without end holds neither a connection nor
the client. Closing a client does the same to its requests and its listen
stream, and drops what the server still sends. A stdio server that does
not read its stdin is ended when its client closes, and the clients close
together, so one server that does not answer holds up no other.

### Tool calls and timeouts

A tool call is one `tools/call` request, bound by
`spring.ai.mcp.client.request-timeout` (20 seconds); the server's
progress notifications do not extend it, so tools that take longer need
it raised (`request-timeout: 2m`), and a 2026-07-28 connection may bound
the whole call with `modern.call-timeout`. A call that runs out reaches
the model as `TimeoutException after 0:00:20.000000: The MCP server at
http://localhost:8080/mcp did not answer tools/call` (stdio: `The MCP
server 'npx' did not answer tools/call`; the URL is written without its
query, which may hold a key). A result with no `content` but
`structuredContent` reaches the model as that structured content in a
text block, the form MCP asks servers to send it in as well.

### MCP client scopes

A 2026-07-28 connection has no session, so a client stands for one
caller. `client-scope` says how many clients serve its requests:

```yaml
spring.ai.mcp.client.streamable-http.connections:
  weather:
    url: https://weather.example
    protocol: modern
    client-scope: per-request   # the default; shared; custom
```

| `client-scope` | Serves the requests |
|---|---|
| `per-request` | A new client each time the tools are resolved, which a `ChatClient` does once for each request (give it `mcpToolCallbacks`, not the callbacks it returned once); the `McpClientCustomizer` beans run for each, in the request's zone, and the request's tool calls go through it. A `private` tool listing is never kept |
| `shared` | One client for every request, which keeps the server's listing as long as its `ttlMs` says, a `private` one too. For a server called under one identity |
| `custom` | An `McpModernClientScope` bean picks the client of each request, one it keeps or a new one of the factory it gets; the start fails without the bean |

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// The application's own bean that knows who is asking.
abstract interface class CurrentUser {
  String get name;
}

@Configuration()
class WeatherClients {
  /// One client per connection and user.
  @Bean()
  McpModernClientScope perUser(CurrentUser user) {
    final clients = <String, McpClient>{};
    return McpModernClientScope.of(
      (connection, clientFactory) =>
          clients.putIfAbsent('${connection.name}/${user.name}', clientFactory),
    );
  }
}
```

A listing the server marks `public` with a `ttlMs` is kept for every
request of the connection; a `ttlMs` of zero is listed for each request.
A connection that listens drops what it keeps when the server says its
tools changed. Programmatic: an `McpModernToolCallbackProvider` of
`McpModernConnection(client, newClient: ..., scope: ...)` or
`McpModernConnection.shared(client)`, and `resolveToolCallbacks()` for a
request's tools.

### What fails

| Message | Cause |
|---|---|
| `The MCP connection '<name>' sets client-scope=custom, but no McpModernClientScope bean is defined to select its clients.` | `custom` without the bean |
| `An MCP connection needs a url` | An HTTP connection without `url` |
| `spring.ai.mcp.client.stdio.connections.<name>.command is not set` | A stdio connection without `command` |
| A `TimeoutException` naming the server and the method | A request over `request-timeout` |
| `UnsupportedError: MCP over stdio starts a process, which needs dart:io` | A stdio connection in a browser build (only HTTP connections work on the web) |
| An `McpError` | A closed client, an ended process, a list that repeats its cursor or passes `maxPages`, an input request without a handler, more than 10 input rounds, an HTTP answer that is no JSON-RPC message (named by its status, size and content type, never quoted) |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.mcp.client.enabled` | `false` | The application is an MCP client (build switch) |
| `spring.ai.mcp.client.name`, `version` | `spring-ai-mcp-client`, `1.0.0` | What the client says of itself |
| `spring.ai.mcp.client.initialized` | `true` | Whether the legacy connections are initialized at start |
| `spring.ai.mcp.client.request-timeout` | `20s` | How long a request (a whole tool call) may wait |
| `spring.ai.mcp.client.max-message-size` | `16777216` | The largest message read, in bytes |
| `spring.ai.mcp.client.toolcallback.enabled` | `true` | Whether the `mcpToolCallbacks` provider is made |
| `spring.ai.mcp.client.annotation-scanner.enabled` | `true` | Whether the handler methods are used |
| `spring.ai.mcp.client.stdio.inherit-environment` | `false` | Whether a server process gets the whole environment |
| `...streamable-http.connections.<name>.protocol`, `client-scope`, `listen` | `legacy`, `per-request`, `false` | See above |
| `spring.ai.mcp.client.modern.call-timeout` | none | The bound of a whole 2026-07-28 tool call |
| `spring.ai.mcp.client.modern.unreachable-cool-down` | `30s` | How long a server that did not answer is left out |

More: [MCP client](https://farum-azula.org/components/spring-boot-starter-ai/mcp-client).

## A2UI

**Why.** A model can answer with an interface as well as with text: a
card with a city's weather, a form for a note, a list of books the user
taps. [A2UI](https://a2ui.org) is the protocol for this:
- the model writes **surfaces** made of the components of a
  **catalog**;
- a renderer draws them;
- the renderer sends the user's actions back.

This starter holds the parts of A2UI that need no widget:
- the catalog and its checks;
- the **agent**, which prompts the model and checks its replies;
- the client of such an agent.

Drawing belongs to a renderer. In a Flutter app that is
[spring_boot_starter_flutter_ai](../spring_boot_starter_flutter_ai/README.md),
where A2UI is on without any setting, both in one app and against an
agent here. Any other A2UI renderer works too.

A2UI is a library of its own, with the A2UI types its API takes and
returns:

```dart
import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
```

The agent's package, `a2ui_agent`, brings `antlr4`, which does not
compile to JavaScript. The starter's main library leaves A2UI out, so a
function built to JavaScript (`spring_boot_starter_edge`, `--target js`)
still compiles with the rest of the starter. An application with A2UI
compiles to WebAssembly or runs on the Dart VM. The Flutter AI starter
exports both libraries.

### The catalog

Each component is an `A2uiComponentSchema<T>` bean over an
`@Introspected` class:
- the class's fields are what the model fills in;
- their constraints are checked against each reply.

Turn A2UI on with `spring.ai.a2ui.enabled: true`. This is the build
switch: without it, none of A2UI's code is in the application. With it,
the starter makes the `a2uiCatalogSchema` bean. The bean collects:
- the component beans;
- the `A2uiActionHandler` beans;
- the `A2uiFunction` beans and `@A2uiFunctionMapping` methods.

```yaml
# lib/resources/application.yml
spring:
  application:
    name: weather
  ai:
    a2ui:
      enabled: true          # the build switch
```

```dart
@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  const WeatherCard({required this.city, required this.temperature});

  @JsonPropertyDescription('The name of the city')
  @NotBlank()
  final String city;

  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final int temperature;
}

// Declarative: the component is a bean, and the starter's catalog
// collects it.
@Configuration()
class WeatherComponents {
  @Bean()
  A2uiComponentSchema<WeatherCard> weatherCard() =>
      const A2uiComponentSchema();
}

// Programmatic: a catalog of its own. The mapper must know the class.
A2uiCatalogSchema weatherCatalog(ObjectMapper mapper) => A2uiCatalogSchema(
  const [A2uiComponentSchema<WeatherCard>()],
  mapper,
  id: 'weather:a2ui/v1',
);
```

The catalog's id is `<spring.application.name>:a2ui/v1`
(`weather:a2ui/v1`) unless `catalog-id` or `catalog-url` sets another.
`catalog.document()` returns A2UI's catalog document of the components,
for agents and renderers elsewhere. Publish it at `catalog-url`.

### An agent on a server

`A2uiAgent.reply(message, {owner})` handles one turn:
1. It takes the client's turn, an `A2uiClientMessage`.
2. It asks the model.
3. It streams back `A2uiAgentEvent`s:
   - the text as it comes;
   - each A2UI message once A2UI's state has accepted it.

At the end of the reply, every surface is checked against the catalog:
- each component's constraints;
- media URLs against `media.allowed-origins`, and the URLs a catalog
  marks (`"x-a2ui-url": "media"` or `"link"`) against
  `media.allowed-origins` or `links.allowed-origins`.

What fails goes back to the model in a turn of its own, at most twice
in a row. The corrections are streamed in the same reply. A URL is
checked as each message arrives too: a message that would make a URL of
another origin drawable is held back, reported to the model as an
error, and its surface is sent only once the model has corrected it.

The starter imposes no endpoint, path or security; the application
writes the controller:

```dart
// Declarative: the starter's a2uiAgent bean behind a controller.
@RestController()
@RequestMapping('/assistant')
class AssistantController {
  AssistantController(this._agent);

  final A2uiAgent _agent;

  @PostMapping()
  EventStream<A2uiAgentEvent> reply(
    @RequestBody() A2uiClientMessage message,
    Authentication authentication,
  ) => _agent.reply(message, owner: authentication.name);
}

// Programmatic: an agent of a catalog made in code, its history in a
// session.
A2uiAgent weatherAgent(
  ChatModel model,
  A2uiCatalogSchema catalog,
  SessionService sessions,
) => A2uiAgent(ChatClient.create(model), catalog, sessions: sessions);
```

The agent issues each conversation's id: 128 random bits, sent as the
first event of the reply to a turn without a `conversationId`. A client
continues the conversation by sending that id with its next turns. The
conversation belongs to the `owner` of its first turn: pass the
authenticated user's name (stored as the session's
`SessionAttributes.principalName`). An id the agent did not issue, or
issued to another owner, is refused with the same failure, so a client
can neither choose an id nor learn that another user's exists. `owner`
is `null` only in an application without users.

A failure the server meets (the model's provider, the session store) is
logged with an error id; the client gets a fixed text and that id
(`errorId`), never the error's own text.

What a client sends is limited: its text, data model and messages
together by `max-message-size`, its inline catalogs together by
`client-catalogs.max-total-size`. The model is sent the last
`max-history-turns` turns of the history.

The history of each conversation lives in the `SessionService` bean (see
[Sessions](#sessions)), which a stateless server such as an Edge
Function needs. Without the bean it is kept in memory: the
`memory.max-conversations` conversations used last (1000), each its last
`memory.max-turns` turns (20). A surface made in a turn the memory no
longer keeps is forgotten: the model's update of it goes back to the
model as an error, and the model makes it again.

Each turn rebuilds the conversation's surfaces from its history, so a
later turn may update a surface made in an earlier one. The data model
of a surface created with `sendDataModel` goes with the latest message
only.

### Any client

A client posts JSON to the controller and reads the reply as
server-sent events:

```json
{
  "conversationId": "4f1c9e0b7a2d48e6b3c5a9d1e7f02468",
  "text": "The weather in Oslo?",
  "capabilities": {
    "1.0": {
      "supportedCatalogIds": [
        "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json",
        "weather:a2ui/v1"
      ]
    }
  }
}
```

The request may carry:
- the `conversationId` the agent issued, except on the first turn;
- the user's `text`;
- the renderer's `messages`, each an A2UI v1.0 message (an action no
  handler of the client took, the errors its surfaces met, a function
  call);
- the `dataModel` of the surfaces created with `sendDataModel`;
- the renderer's `capabilities`.

The client sends `supportedCatalogIds` with each turn. Each event's data
is one of these:
- `{"kind": "conversation", "conversationId": ...}`, the id of a new
  conversation, first in the reply to its first turn;
- `{"kind": "text", "text": ...}`;
- `{"kind": "message", "message": {...}}`, an A2UI message for the
  renderer;
- `sent` or `error`, diagnostics of a correction turn;
- `failure`, a turn refused or failed; a failure of the server carries a
  fixed text and the `errorId` of its log entry.

A Dart application reaches the agent through `A2uiAgentClient`, an
`@HttpExchange` interface of the HTTP service group `a2ui`. Its base
URL is that group's: there is no URL property of A2UI's.

```yaml
spring:
  ai:
    a2ui:
      enabled: true
      remote-agent:
        enabled: true        # the client's build switch
  http:
    serviceclient:
      a2ui:
        base-url: https://weather.example.org/assistant
```

```dart
@Service()
class Forecasts {
  Forecasts(this._client);

  // Declarative: the A2uiAgentClient bean of the group a2ui.
  final A2uiAgentClient _client;

  // conversationId: null on the first turn, then the id of its
  // conversation event.
  Stream<A2uiAgentEvent> ask(String? conversationId, String text) =>
      _client.reply(
        A2uiClientMessage(conversationId: conversationId, text: text),
      );
}

// Programmatic: the agent in the same process, no HTTP in between.
Stream<A2uiAgentEvent> askHere(A2uiAgent agent, String text) =>
    agent.reply(A2uiClientMessage(text: text));
```

The group's other settings apply to the client: headers, timeouts, and a
`RestClientHttpServiceGroupConfigurer` that adds the user's token. A
Flutter app hands `client.reply` to `A2uiConversation.remote` (see
[An agent elsewhere](../spring_boot_starter_flutter_ai/README.md#an-agent-elsewhere)).

### Other parties' catalogs

A catalog's text goes into the model's system prompt. So a catalog that
comes from a client or a URL is untrusted input: it can inject a
prompt, and it costs tokens on every turn. For that reason:

- **`spring.ai.a2ui.catalogs`** lists the catalog documents the agent
  knows beside the application's own. Each is read once, at start, and
  kept.
  - A `resources:` location is read with no network.
  - An `https://` URL is read only from an origin listed in
    `remote-catalogs.allowed-origins`, and only up to
    `remote-catalogs.max-size`.
- **Inline catalogs** sent by a client are refused unless
  `client-catalogs.enabled` is on. When on, each is limited to
  `client-catalogs.max-size`.
- **A client that names a catalog the agent lacks** is refused, with
  the ids it has.

```yaml
spring:
  ai:
    a2ui:
      enabled: true
      catalogs:
        - resources:a2ui/telegram_message_catalog.json  # spring_boot_starter_telegram's
        - https://catalogs.example.org/notes.json
      remote-catalogs:
        allowed-origins:
          - https://catalogs.example.org
```

The same documents in code:

```dart
Future<A2uiAgent> notesAgent(ChatClient chat, A2uiCatalogSchema catalog) async {
  final documents = A2uiCatalogDocuments(['resources:a2ui/notes.json']);
  await documents.afterPropertiesSet();
  return A2uiAgent(chat, catalog, catalogs: documents.catalogs);
}
```

spring_boot_starter_telegram ships a catalog of Telegram messages with
the id `telegram:a2ui/message/v1`:
- text with entities;
- a photo;
- a document;
- inline keyboard buttons as actions;
- URL buttons;
- a poll.

Naming its location `resources:a2ui/telegram_message_catalog.json` in
`spring.ai.a2ui.catalogs` puts it in the build. The bot draws the
messages itself; the catalog has no renderer. Its photo and document
URLs are marked as media, its URL buttons and `text_link`s as links:
allow their origins in `media.allowed-origins` and
`links.allowed-origins`.

### What fails

| Message (start) | Cause |
|---|---|
| `The A2UI catalog <location> of spring.ai.a2ui.catalogs is of the origin <origin>, which spring.ai.a2ui.remote-catalogs.allowed-origins does not allow: ...` | A URL of an origin not allowed |
| `The A2UI catalog <location> of spring.ai.a2ui.catalogs is over spring.ai.a2ui.remote-catalogs.max-size (<n> bytes)` | A document that is too large |
| `The A2UI catalog <location> of spring.ai.a2ui.catalogs is not in the application's resources (lib/resources/)` | A missing resource |
| `... is no resources: location and no https:// URL`, `... could not be read: HTTP <status>`, `... is no A2UI catalog document: ...`, `Two A2UI catalogs of spring.ai.a2ui.catalogs have the id <id>: list each once` | Another location, a failed read, a document that is not a catalog, an id twice |
| A `StateError` naming the component's class | A component whose class is not `@Introspected`, or a name or field that is not an A2UI identifier (see the Flutter AI starter's [What fails at start](../spring_boot_starter_flutter_ai/README.md#what-fails-at-start)) |

| Event `failure` (a turn) | Cause |
|---|---|
| `The client sent 1 inline catalog, which this agent does not take ...` | An inline catalog without `client-catalogs.enabled` |
| `The inline catalog <id> of the client is <n> bytes, over spring.ai.a2ui.client-catalogs.max-size ...` | A catalog that is too large |
| `The inline catalogs of the client are <n> bytes together, over spring.ai.a2ui.client-catalogs.max-total-size ...` | Inline catalogs too large together |
| `The client draws the catalog <id>, which this agent does not have ...` | An unknown catalog id |
| `The client message is <n> bytes (its text, data model and messages), over spring.ai.a2ui.max-message-size ...` | A turn that is too large |
| `The conversation is unknown: start a new one without a conversationId.` | An id the agent did not issue, issued to another owner, or forgotten |
| `The model could not answer.`, `The conversation could not be continued.`, `The reply was sent, but the conversation could not keep it.` (with an `errorId`) | A failure of the provider or the session store, logged with the same id |
| `A message of the client is no A2UI message: ...`, `The client message has no text and no messages.` | A message that is not an A2UI message, or an empty turn |
| `The client's capabilities declare nothing for A2UI v1.0, ...` | Capabilities of another version only |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.a2ui.enabled` | `false` here; `true` with the Flutter AI starter | A2UI's catalog, agent and code are in the build (build switch) |
| `spring.ai.a2ui.catalog-id` | `catalog-url`, else `<spring.application.name>:a2ui/v1` | The id of the application's catalog |
| `spring.ai.a2ui.catalog-url` | none | Where the application publishes its catalog's document; nothing is fetched from it |
| `spring.ai.a2ui.catalogs` | empty | Other parties' catalog documents (`resources:` or `https://`), read once at start |
| `spring.ai.a2ui.max-message-size` | `64KB` | The largest client turn: its text, data model and messages together |
| `spring.ai.a2ui.max-history-turns` | `10` | The turns of the history the model is sent, the last ones |
| `spring.ai.a2ui.memory.max-conversations` | `1000` | Without a `SessionService`: the conversations kept in memory, those used last |
| `spring.ai.a2ui.memory.max-turns` | `20` | Without a `SessionService`: the turns of a conversation kept in memory, the last ones |
| `spring.ai.a2ui.media.allowed-origins` | empty: no media | The https origins whose URLs `Image`, `Video`, `AudioPlayer` and a catalog's `media` marks may load |
| `spring.ai.a2ui.links.allowed-origins` | empty: no links | The https origins of the URLs a catalog marks as `link` |
| `spring.ai.a2ui.remote-catalogs.allowed-origins` | empty | The https origins `catalogs` may be read from |
| `spring.ai.a2ui.remote-catalogs.max-size` | `256KB` | The largest catalog document read from a URL |
| `spring.ai.a2ui.client-catalogs.enabled` | `false` | Whether the agent takes a client's inline catalogs |
| `spring.ai.a2ui.client-catalogs.max-size` | `32KB` | The largest inline catalog |
| `spring.ai.a2ui.client-catalogs.max-total-size` | `64KB` | The largest inline catalogs of a turn, together |
| `spring.ai.a2ui.remote-agent.enabled` | `false` | `A2uiAgentClient` is in the build and the context (build switch) |

More: [A2UI](https://farum-azula.org/components/spring-boot-starter-ai/a2ui).

## Decisions

A **decision model** answers questions about an input with
probabilities, not prose: is this review about the book, which genre is
this blurb, how positive is this text. It is cheaper and steadier than a
chat model asked the same, and its answer is a number to compare with a
threshold, not a text to parse. `DecisionModel` is Spring AI 2.1's API.

Three kinds of question, asked about a text, named fields or a
conversation: `YesNoQuestion` (how probable yes is), `ChoiceQuestion`
(one of at least two options) and `ScoreQuestion` (a level among at least
two, the lowest first). The answers are checked against their questions:
one answer each, of the kind asked or a refusal, a choice among its
options, a score within its levels; a provider's answer that breaks one is
a `StateError`, not a wrong answer passed on.

### Asking a decision

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      decision: ollama       # the build switch: no other provider's code
    ollama:
      decision:
        model: nimble        # a model with the decision capability; required
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class ReviewTriage {
  ReviewTriage(this.decisions);

  final DecisionModel decisions;

  Future<String> triage(String review) async {
    final response = await decisions.callText(review, {
      'about_book': YesNoQuestion(
        'Is the `review` about the book itself?',
        whenYes: 'It discusses the story, the characters or the writing',
        whenNo: 'It is about delivery, price or something else',
      ),
      'genre': ChoiceQuestion.of('Which genre does the `review` describe?', [
        'science fiction',
        'mystery',
        'other',
      ]),
      'tone': ScoreQuestion.of('How positive is the `review`?', [
        'negative',
        'mixed',
        'positive',
      ]),
    });
    if (!response.yesNo('about_book').isYes(0.7)) {
      return 'customer service';
    }
    final genre = response.choice('genre');
    final tone = response.score('tone');
    return '${genre.value} (${genre.probability}), tone ${tone.nearestLevel}';
  }
}
```

Programmatically, a `DecisionPrompt` with the provider's options; named
fields with `callInput(DecisionInput.fields({...}), questions)` and a
conversation with `DecisionInput.conversation(messages)`:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<bool> aboutTheBook(DecisionModel decisions, String review) async {
  final response = await decisions.call(
    DecisionPrompt.text(
      review,
      {'about_book': YesNoQuestion('Is the `review` about the book itself?')},
      options: const OllamaDecisionOptions(model: 'nimble', keepAlive: '10m'),
    ),
  );
  return response.yesNo('about_book').isYes(); // threshold 0.5
}
```

`ChoiceAnswer` has `value`, `probabilities`, `rankedOptions`;
`ScoreAnswer` has `value` (fractional for an expected value),
`nearestLevel` and `roundedLevel`; `isRefused(name)` says whether the
provider refused a question (`yesNo`, `choice` and `score` then throw a
`StateError`).

The questions and inputs, the response, each provider's decision model
(OpenAI, System One, Ollama), two decision models side by side, the
options, where decisions serve and a model of your own:
More: [Decisions](https://farum-azula.org/components/spring-boot-starter-ai/decisions).

## Evaluators

An **evaluator** judges an answer: whether it is in line with the
documents it was given, whether those documents support it. It serves
the tests of a prompt, a model or a retrieval pipeline, and an
application that checks an answer before it shows it. Each evaluator
asks a model to judge, with Spring AI's prompts:

| Evaluator | Judges | Passes when the judge says |
|---|---|---|
| `RelevancyEvaluator` | Whether the answer to a question is in line with the context it was given (`{query}`, `{response}`, `{context}`) | `YES` (score 1) |
| `FactCheckingEvaluator` | Whether the documents support the answer's claim (`{document}`, `{claim}`); `.forBespokeMinicheck` uses the prompt of Bespoke's MiniCheck model | `yes` |

### Judging an answer

Declaratively, a bean checks the answers of a RAG client with a second
builder (each injection is a new builder, so the judge has none of the
answering client's advisors):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class CheckedLibrarian {
  CheckedLibrarian(
    ChatClientBuilder answers,
    ChatClientBuilder judge,
    VectorStore store,
  ) : chat = answers.defaultAdvisors([QuestionAnswerAdvisor(store)]).build(),
      relevancy = RelevancyEvaluator(judge);

  final ChatClient chat;
  final RelevancyEvaluator relevancy;

  Future<String> answer(String question) async {
    final response = await chat.prompt(question).call().chatResponse();
    if (response == null) return 'No answer.';
    final used =
        response.metadata.values[QuestionAnswerAdvisor.retrievedDocumentsKey]
            as List<Document>? ??
        const [];
    final verdict = await relevancy.evaluate(
      EvaluationRequest(response.text, userText: question, dataList: used),
    );
    return verdict.pass ? response.text : 'That is not in the handbook.';
  }
}
```

Programmatically, in a test, on a scripted judge (see
[Testing](#testing)):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

void main() {
  test('the answer stays with its documents', () async {
    final judge = MockChatModel()..respond('YES');
    final verdict = await RelevancyEvaluator(ChatClient.builder(judge))
        .evaluate(
          EvaluationRequest(
            'You may keep a book for three weeks.',
            userText: 'How long can I keep a book?',
            dataList: [Document('Loans last 21 days, renewable twice.')],
          ),
        );
    expect(verdict.pass, isTrue);
    expect(verdict.score, 1);
  });
}
```

`EvaluationResponse` has `pass`, `score` (0 unless the evaluator gives
one; `FactCheckingEvaluator` gives none), `feedback` and `metadata`. An
evaluator of your own extends `Evaluator`; `supportingData(request)`
gives the documents' texts, one a line. A test against a real judge
gives the judge a different, stronger model than the one under test; for
judgments with probabilities, see [Decisions](#decisions).

More: [Evaluators](https://farum-azula.org/components/spring-boot-starter-ai/evaluators).

## Images, audio and moderation

Besides chat and embeddings, Spring AI has models that draw images
(`ImageModel`), write down what an audio says (`TranscriptionModel`), say
a text aloud (`TextToSpeechModel`) and check a text against content rules
(`ModerationModel`). Each provider's bean of one is in the build only
when its switch names the provider:

| Model | Switch | `openai` | `google-genai` | `mistral` |
|---|---|---|---|---|
| `ImageModel` | `spring.ai.model.image` | `OpenAiImageModel` (`/images/generations`) | `GoogleGenAiImageModel` (the Gemini image models) | |
| `TranscriptionModel` | `spring.ai.model.audio.transcription` | `OpenAiAudioTranscriptionModel` (a multipart upload to `/audio/transcriptions`, streamed too) | `GoogleGenAiTranscriptionModel` (the audio inline) | |
| `TextToSpeechModel` | `spring.ai.model.audio.speech` | `OpenAiAudioSpeechModel` (`/audio/speech`, the bytes or a stream of them) | `GoogleGenAiTextToSpeechModel` (Gemini-TTS: a voice, a replicated voice or two speakers, WAV or raw PCM) | |
| `ModerationModel` | `spring.ai.model.moderation` | `OpenAiModerationModel` (`/moderations`) | | `MistralAiModerationModel` (`/v1/moderations`) |
| OCR (`MistralOcrApi`) | `spring.ai.model.ocr` | | | the bean `mistralOcrApi` (`/v1/ocr`) |

Google's models are on `generateContent` (`v1beta`); Vertex AI is not
possible yet. The image, transcription and speech models cost money, so
they need their model set: there is no default (Spring AI's are
`gpt-image-1-mini`, `whisper-1` and `gpt-4o-mini-tts` for OpenAI,
`gemini-2.5-flash-image`, `gemini-3.5-transcribe` and
`gemini-2.5-flash-tts` for Google). The moderation models keep Spring
AI's: `omni-moderation-latest` (free) and `mistral-moderation-latest`
(Mistral AI's only one), OCR's model is `mistral-ocr-latest` unless
set, and the speech voice is `alloy`. Every model
retries with `spring.ai.retry.*` (a stream is never retried) and every
one but moderation is observed as a `gen_ai.*` observation, as in Spring
AI (see [Observations](#observations-logging-and-retries)). A model's
connection falls back on its provider's (`spring.ai.openai.base-url` and
`api-key`, and so on).

### Using the models

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      image: openai
      audio:
        transcription: openai
        speech: openai
      moderation: openai
    openai:
      api-key: ${OPENAI_API_KEY}
      image:
        model: gpt-image-2.6-sunburst
        size: 1024x1024
      audio:
        transcription:
          model: gpt-transcribe
        speech:
          model: gpt-4o-mini-tts
          voice: sage
```

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class StoryHour {
  StoryHour(this.images, this.transcription, this.speech, this.moderation);

  final ImageModel images;
  final TranscriptionModel transcription;
  final TextToSpeechModel speech;
  final ModerationModel moderation;

  /// A cover sketch, as the image's bytes.
  Future<Uint8List> cover(String title) async {
    final response = await images.call(
      ImagePrompt.text('A minimalist book cover for "$title", ink on paper'),
    );
    return base64Decode(response.result!.output.b64Json!);
  }

  /// The text of a recording (a file, an embedded resource, an asset).
  Future<String> notesOf(Resource recording) =>
      transcription.transcribe(recording);

  /// An announcement, as MP3 bytes.
  Future<Uint8List> announce(String text) => speech.speak(text);

  /// Whether a reader's review may be shown.
  Future<bool> acceptable(String review) async {
    final response = await moderation.call(ModerationPrompt(review));
    return !response.results.any((result) => result.flagged);
  }
}
```

Programmatically, each call takes a provider's options in its prompt:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<ImageResponse> twoSketches(ImageModel images) => images.call(
  ImagePrompt.text(
    'A reading room at night, warm lamps, watercolour',
    options: const OpenAiImageOptions(n: 2, outputFormat: 'webp'),
  ),
);

Stream<String> liveTranscript(TranscriptionModel transcription) =>
    transcription.streamTranscribe(FileSystemResource('story-hour.mp3'));
```

`stream(...)` of a model that does not stream is an `UnsupportedError`;
Google's transcription and speech give the whole result as one response.
`ModerationResult` has `flagged`, `categories` and `categoryScores`
(Spring AI's categories, the union of both providers'). An image edit
gives the image to start from as an `ImageMessage`'s `media`.

OpenAI shuts `tts-1`, `tts-1-hd` and `gpt-4o-mini-tts` down on 6 January
2027 and names no model for `/audio/speech` after them: their successor,
`gpt-realtime-2.1-mini`, is on the Realtime API only. From then on
`OpenAiAudioSpeechModel` speaks with a server that keeps the endpoint (an
OpenAI-compatible server at `spring.ai.openai.audio.speech.base-url`), and
`GoogleGenAiTextToSpeechModel` is the other speech model of the starter.

### OCR: Mistral AI

Mistral AI's OCR API reads a document or an image at an address and
answers with each page as Markdown and the images found. It is an HTTP
service client, the bean `mistralOcrApi` (Spring AI's name), with no model
API around it:

```yaml
spring:
  ai:
    model:
      ocr: mistral
    mistralai:
      api-key: ${MISTRAL_API_KEY}
      ocr:
        include-image-base64: false
        pages: [0, 1, 2]
```

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class ScannedCatalog {
  ScannedCatalog(this.ocr, this.properties);

  final MistralOcrApi ocr;
  final MistralAiOcrProperties properties;

  Future<List<String>> pages(String url) async {
    final response = await ocr.ocr(
      MistralOcrRequest.of(
        MistralOcrDocument.documentUrl(url),
        properties.toOptions(),
      ),
    );
    return [for (final page in response.body!.pages) page.markdown];
  }
}
```

### What fails

| Message | Cause |
|---|---|
| `No OpenAI image model: set spring.ai.openai.image.model (such as gpt-image-2.6-sunburst) or the prompt's model option` | No image model (the transcription, speech and Google models say the same of theirs) |
| `UnsupportedError` | `stream(...)` of a model that does not stream |
| `NonTransientAiException: The OpenAI moderation answered 200 without results (content type [application/json], 29 bytes)` | A success without what the call reads, an error in its place among them, never quoted: a moderation's `results` (no verdict is no verdict of "not flagged"), speech's audio (JSON, text or no bytes), a transcription that is a page, JSON for a text format or JSON without `text`, Gemini's `candidates` |
| No images, `StateError: Gemini-TTS response contains no audio data`, an empty transcript | A prompt Google blocked (`promptFeedback.blockReason`), read as Spring AI reads it: no error for images and transcription |

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.openai.image.model` | none (required) | OpenAI's image model; `size`, `quality`, `background`, `output-format`, ... |
| `spring.ai.openai.audio.transcription.model` | none (required) | OpenAI's transcription model |
| `spring.ai.openai.audio.transcription.response-format` | `text` | `json`, `text`, `srt`, `verbose_json`, `vtt` or `diarized_json` |
| `spring.ai.openai.audio.speech.model`, `voice` | none (required), `alloy` | OpenAI's speech model and voice |
| `spring.ai.openai.moderation.model` | `omni-moderation-latest` | OpenAI's moderation model |
| `spring.ai.google.genai.image.model`, `transcription.model`, `tts.model` | none (required) | Google's models |
| `spring.ai.mistralai.moderation.model` | `mistral-moderation-latest` | Mistral AI's moderation model |
| `spring.ai.mistralai.ocr.model` | `mistral-ocr-latest` | The OCR model; `pages`, `include-image-base64`, `image-limit`, `image-min-size` |

More: [Images, audio and moderation](https://farum-azula.org/components/spring-boot-starter-ai/images-audio-moderation).

## Observations, logging and retries

A slow answer, a model that burns tokens, a provider that fails one call
in twenty: you see them in **observations**, the framework's measurements
of an operation, which handlers turn into logs, metrics or traces. Every
model call, `ChatClient` call, advisor, tool call and vector store
operation is observed with Spring AI 2.1's `gen_ai.*` names. Prompts and
answers are logged only when you ask. A failed model call is **retried**
on a server error or a lost connection, never on a mistake of the
request.

### The observations

The context's `ObservationRegistry` holds every `ObservationHandler`
bean. A registry without handlers makes no-op observations: the AI code
then runs as it is, with no measurable cost.

| Observation | Of |
|---|---|
| `gen_ai.client.operation` | Each chat model call or stream; the embedding, image, transcription, speech and decision models too (none for moderation, as in Spring AI) |
| `spring.ai.chat.client` | Each `ChatClient` call |
| `spring.ai.advisor` | Each advisor of the chain |
| `spring.ai.tool` | Each tool call |
| `db.vector.client.operation` | Each `add`, `delete` and search of a vector store |

An application's bean of a convention (`ChatModelObservationConvention`,
`ChatClientObservationConvention`, `AdvisorObservationConvention`, ...)
replaces the default. A chat
model's observation is tagged with `gen_ai.operation.name`,
`gen_ai.system` (the provider), `gen_ai.request.model` and
`gen_ai.response.model`, and carries high-cardinality values (the request
settings, `gen_ai.response.finish_reasons`, `gen_ai.usage.input_tokens`,
`gen_ai.usage.output_tokens`, `gen_ai.usage.total_tokens`, the cache
tokens) on the AI context, which `ChatModelObservationContext.of(context)`
(or `AiObservationContext.of(context)` for any AI observation) finds:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Logs the tokens of every chat model call.
@Component()
class TokenLog extends ObservationHandler {
  static const log = SpringLog('library.tokens');

  @override
  void onStop(ObservationContext context) {
    final chat = ChatModelObservationContext.of(context);
    if (chat != null) {
      final tokens = chat.highCardinalityKeyValues['gen_ai.usage.total_tokens'];
      log.info('${context.contextualName}: $tokens tokens');
    }
  }
}
```

### How many tokens were spent

| To know | Read |
|---|---|
| One answer's tokens | `metadata.usage` of `call().chatResponse()`, every tool round added up |
| One stream's | `metadata.usage` of its last response |
| Each model call's, as it ends | An `ObservationHandler` bean |
| The totals since the start | An `AiMeterRegistry` bean |

**A stream.** Providers tell the usage at the end: the last response
holds it, with tools every round added up (a response before it may
hold one round's):

```dart
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<Usage> tellAStory(ChatClient chat) async {
  var usage = Usage.empty;
  final responses = chat.prompt('Tell a short story.').stream().chatResponse();
  await for (final response in responses) {
    stdout.write(response.text);
    usage = response.metadata.usage; // the last response's is the stream's
  }
  return usage;
}
```

OpenAI's Chat Completions asks for it (`stream_options.include_usage`)
unless `spring.ai.openai.chat.stream-options.include-usage` is `false`
(`OpenAiStreamOptions(includeUsage: false)` in code). The Responses API, Anthropic, Google GenAI and Ollama send it
unasked. DeepSeek and Mistral AI are asked nothing; the usage on their
last chunk is read. A server that sends none leaves `Usage.empty`. A
stream cancelled or failed before its end has no usage: nothing counts
it.

**Each call.** An `ObservationHandler` is told of each model call as it
stops: a stream once, at its end; a tool loop once per round. `TokenLog`
above reads the keys; `ChatModelObservationContext.of(context)?.response?.metadata.usage`
is the same as a `Usage`. A bean sees the starter's models; a model made
in code reports to the registry it is given:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Ollama made in code: logged by TokenLog (above), counted into meters.
OllamaChatModel countedOllama(
  OllamaApi api,
  OllamaProperties properties,
  ObjectMapper mapper,
  SimpleAiMeterRegistry meters,
) => OllamaChatModel(
  api,
  properties.chat.toOptions(),
  mapper,
  observationRegistry: ObservationRegistry(
    handlers: [TokenLog(), ChatModelMeterObservationHandler(meters)],
  ),
);
```

**The totals.** With an `AiMeterRegistry` bean, every chat, embedding,
image, transcription, speech and decision model call adds its tokens to
the counter `gen_ai.client.token.usage`, once per `gen_ai.token.type`
(`input`, `output`, `total`), tagged with its observation's
low-cardinality tags (above). Without one, no meter handler is made and
nothing is counted. `SimpleAiMeterRegistry` keeps the counters in memory:
`count(name, [tags])` adds up those whose tags include the ones given;
`counters` lists each `AiCounter` (`name`, `tags`, `count`).

```dart
// lib/token_report.dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class TokenMeters {
  @Bean()
  SimpleAiMeterRegistry aiMeters() => SimpleAiMeterRegistry();
}

@Component()
class TokenReport {
  TokenReport(this._meters);

  final SimpleAiMeterRegistry _meters;

  static const _usage = 'gen_ai.client.token.usage';

  num get total => _meters.count(_usage, {'gen_ai.token.type': 'total'});

  num outputOf(String provider) => _meters.count(_usage, {
    'gen_ai.token.type': 'output',
    'gen_ai.operation.name': 'chat',
    'gen_ai.system': provider, // anthropic, openai, ollama, ...
  });
}
```

A registry of your own sends the counts to your metrics:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Stands for your metrics library's API, a bean of yours.
abstract interface class Metrics {
  void add(String name, num value, Map<String, String> tags);
}

@Component()
class MetricsAiMeterRegistry implements AiMeterRegistry {
  MetricsAiMeterRegistry(this._metrics);

  final Metrics _metrics;

  @override
  void increment(
    String name,
    num amount, {
    required Map<String, String> tags,
    String? description,
  }) => _metrics.add(name, amount, tags);
}
```

**Models of your own.** `LocalChatModel` (provider `local`) and
`MockChatModel` (`mock`) are observed like the providers' models: in the
`observationRegistry:` they are given, else, as beans, in the context's,
else in none. An on-device adapter reports its engine's counts with a
`Usage` on the last response of `generate`; a test scripts them with
`respond(text, usage:)` or `respondStream(chunks, usage:)`. A
`ChatModel` written from scratch runs its calls in
`ChatModelObservations`, as the providers' models do:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Stands for your backend's client, a bean of yours.
abstract interface class LibraryApi {
  Future<ChatResponse> call(Prompt prompt);
  Stream<ChatResponse> stream(Prompt prompt);
}

@Component()
class BackendChatModel implements ChatModel {
  BackendChatModel(this._api, ObservationRegistry registry)
    : _observations = ChatModelObservations('backend', registry: registry);

  final LibraryApi _api;
  final ChatModelObservations _observations;

  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      _observations.call(prompt, defaultOptions, () => _api.call(prompt));

  @override
  Stream<ChatResponse> stream(Prompt prompt) =>
      _observations.stream(prompt, defaultOptions, () => _api.stream(prompt));
}
```

A test, with the `Librarian` of [Testing](#testing) and `TokenReport` in
`lib/token_report.dart`, as a function:

```dart
// test/token_report_test.dart
import 'package:library_app/librarian.dart';
import 'package:library_app/token_report.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart'; // springApplication

void main() {
  final model = MockChatModel();
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<ChatModel>(model)],
  );

  test('the report counts what a recommendation spent', () async {
    model.respond('Dune.', usage: const Usage(promptTokens: 9));
    await app.getBean<Librarian>().recommend('rainy');
    expect(app.getBean<TokenReport>().total, 9);
  });
}
```

As a class:

```dart
// test/token_report_class_test.dart
import 'package:library_app/librarian.dart';
import 'package:library_app/token_report.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/token_report_class.test.spring.dart'; // generated

@SpringBootTest()
class TokenReportTest {
  @TestBean(type: ChatModel)
  final model = MockChatModel();

  @Autowired()
  late Librarian librarian;

  @Autowired()
  late TokenReport report;

  @Test()
  Future<void> countsAStreamedRecommendation() async {
    model.respondStream(['Du', 'ne'], usage: const Usage(promptTokens: 9));
    await librarian.recommendStreaming('quiet').drain<void>();
    expect(report.total, 9);
  }
}

void main() => runSpringTests();
```

### Logging the content

Prompts hold what users wrote and answers may be private. Each of these
switches puts the handler that logs them in the build (none is there by
default) and logs a warning at start (for the chat prompt: `You have enabled logging out the
prompt content with the risk of exposing sensitive or private
information. Please, be careful!`). They are build switches, read from
`application.yml` without a profile, and each handler acts only when the
registry observes.

| Property (default `false`) | Logs |
|---|---|
| `spring.ai.chat.observations.log-prompt` / `log-completion` | The prompt / answer of every chat model call (logger `spring.ai.chat.observation`, info) |
| `spring.ai.chat.client.observations.log-prompt` / `log-completion` | The same for every `ChatClient` call (`spring.ai.chat.client.observation`) |
| `spring.ai.vectorstore.observations.log-query-response` | The documents a vector store search found |
| `spring.ai.chat.observations.include-error-logging` | Every AI observation's failure, at error |
| `spring.ai.tools.observations.include-content` | Not a log: a tool call's arguments and result in its observation |

For one client, `SimpleLoggerAdvisor` logs requests and responses at
debug level instead (see [Advisors](#advisors)).

### Retries

Every provider's model runs its call (never a stream) through the
`retryTemplate` bean, set from `spring.ai.retry.*`. A 5xx or a lost
connection is retried; a 4xx is retried only with `on-client-errors:
true` or when its status is in `on-http-codes`. The `responseErrorHandler`
bean (`DefaultAiResponseErrorHandler`) turns each provider's HTTP errors
into a `TransientAiException` (retried) or a `NonTransientAiException`
(a `NonRetryableException`: never retried, by a `@Retryable` method
either), with the message `HTTP <status> - <body>` and the `RestClientResponseException`
(status, headers, body) as the `cause`. No answer at all is a
`ResourceAccessException`, retried. Each failed retry logs a warning in
`spring.ai.retry`; when the retries give up, the last failure is thrown.

A successful status is not enough. An `error` that a provider writes
into a successful answer is the failure the same error in a stream is:
OpenAI's `server_error`, `rate_limit_exceeded` and `service_unavailable`,
Anthropic's `overloaded_error`, `rate_limit_error`, `api_error` and
`timeout_error`, Google's rate limits, overloads and timeouts, and every
Ollama error are a `TransientAiException`, retried; anything else (and
every Mistral AI error) a `NonTransientAiException`. A successful answer
without what the call reads (a chat answer's `choices`, a moderation's
`results`, speech's audio, Gemini's `candidates`, a model list's
`models`) is a `NonTransientAiException` naming the call, the status,
the content type and the size, never the body, and is not retried.

Declaratively:

```yaml
spring:
  ai:
    retry:
      max-attempts: 3
      backoff:
        initial-interval: 500ms
      on-http-codes: [429]   # rate limited: try again too
```

Programmatically, both beans are replaced by your own; a model made in
code takes `retryTemplate:` (`RetryUtils.defaultRetryTemplate` unless
given; `RetryUtils.shortRetryTemplate`, 10 retries 100 ms apart, suits
tests; `RetryUtils.execute(template, call)` runs a call of yours):

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Configuration()
class AiRetries {
  @Bean()
  RetryTemplate retryTemplate() => RetryUtils.retryTemplate(
    maxAttempts: 3,
    initialInterval: const Duration(milliseconds: 500),
    multiplier: 2,
    maxInterval: const Duration(seconds: 10),
  );

  @Bean()
  AiResponseErrorHandler responseErrorHandler() =>
      const DefaultAiResponseErrorHandler(
        onHttpCodes: {429},
        excludeOnHttpCodes: {501},
      );
}
```

System One's decision model has its own retries,
`spring.ai.systemone.retry.*`, as in Spring AI, without waiting for a
rate limit's `Retry-After` (see [Decisions](#decisions)). Every other
model retries with `spring.ai.retry.*`, where Spring AI's OpenAI models
rely on the SDK's retries and Ollama's decision model on the System One
client's.

### Properties

| Key | Default | Meaning |
|---|---|---|
| `spring.ai.retry.max-attempts` | `10` | Retries at most, after the first attempt |
| `spring.ai.retry.backoff.initial-interval` | `2s` | The pause before the first retry |
| `spring.ai.retry.backoff.multiplier` | `5` | Each pause times this is the next |
| `spring.ai.retry.backoff.max-interval` | `3m` | The longest pause |
| `spring.ai.retry.on-client-errors` | `false` | Whether a 4xx is retried |
| `spring.ai.retry.on-http-codes` | none | Statuses always retried, such as `429` |
| `spring.ai.retry.exclude-on-http-codes` | none | Statuses never retried |

More: [Observations, logging and retries](https://farum-azula.org/components/spring-boot-starter-ai/observations).

## Testing

A model's answer changes from run to run, costs money and needs a
network. In tests, replace the chat model with `MockChatModel` from
`package:spring_boot_starter_ai/testing.dart`: it answers what the test
scripted and keeps every prompt it was asked, so a test checks exactly
what your code sent. Everything above the model (the client, advisors,
the tool loop with your real tools, structured output) runs as in
production. Add `spring_boot_starter_test` and `test` to
`dev_dependencies`.

### Both test forms

A test imports the beans it checks, so they live in `lib/` (the
generator finds beans there as well as next to `main`). Here the
`Librarian` of [Quick start](#quick-start) moves to `lib/librarian.dart`
of the `library_app` package, with a streaming method added; the Quick
start's `bin/main.dart` then imports it from there.

```dart
// lib/librarian.dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Service()
class Librarian {
  Librarian(ChatClientBuilder builder)
    : chat = builder
          .defaultSystem('You are a librarian. Answer in one sentence.')
          .build();

  final ChatClient chat;

  Future<String?> recommend(String mood) => chat
      .prompt()
      .user('Recommend a book for a {mood} evening.', params: {'mood': mood})
      .call()
      .content();

  Stream<String> recommendStreaming(String mood) =>
      chat.prompt('Recommend a book for a $mood evening.').stream().content();
}
```

As a function, with `springBootTest(...)`:

```dart
// test/librarian_test.dart
import 'package:library_app/librarian.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart'; // springApplication

void main() {
  final model = MockChatModel();
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<ChatModel>(model)], // in place of the provider's
  );

  setUp(model.reset);

  test('recommends a book for the mood', () async {
    model.respond('Dune, by Frank Herbert.');

    final answer = await app.getBean<Librarian>().recommend('rainy');

    expect(answer, contains('Dune'));
    expect(
      model.lastPrompt.userMessage!.text,
      'Recommend a book for a rainy evening.',
    );
  });

  test('streams the answer in pieces', () async {
    model.respondStream(['Du', 'ne']);
    final pieces = app.getBean<Librarian>().recommendStreaming('quiet');
    expect(await pieces.toList(), ['Du', 'ne']);
  });
}
```

The same tests as a class, with `@SpringBootTest()`, a `@TestBean` field
and `@Autowired()` fields; the generator writes
`test/spring_gen/librarian_class.test.spring.dart` with `runSpringTests()`:

```dart
// test/librarian_class_test.dart
import 'package:library_app/librarian.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/librarian_class.test.spring.dart'; // generated

@SpringBootTest()
class LibrarianTest {
  @TestBean(type: ChatModel) // replaces the provider's chat model
  final model = MockChatModel();

  @Autowired()
  late Librarian librarian;

  @BeforeEach()
  void reset() => model.reset();

  @Test()
  Future<void> recommendsABookForTheMood() async {
    model.respond('Dune, by Frank Herbert.');
    expect(await librarian.recommend('rainy'), contains('Dune'));
  }

  @Test()
  Future<void> streamsTheAnswerInPieces() async {
    model.respondStream(['Du', 'ne']);
    expect(await librarian.recommendStreaming('quiet').toList(), ['Du', 'ne']);
  }
}

void main() => runSpringTests();
```

```sh
dart run build_runner build   # writes test/spring_gen/ too
dart test
```

The override replaces the provider's `ChatModel` bean before it is made:
no HTTP client, key or address is used. A Flutter widget test (no class
form) uses `springBootTest(...)` with `testWidgets`.

| `MockChatModel` | |
|---|---|
| `respond(text, {category, usage})` | Scripts a text answer, ended for `category` (`completed` by default) |
| `respondToolCalls(calls)` | Scripts tool calls (`ToolCallPart`s), ended for `toolCall` |
| `respondStream(chunks, {category, usage})` | Scripts a stream of text pieces, `usage` on the last; a call gets them gathered |
| `respondWith(response)` / `respondBy((prompt) => ...)` | A `ChatResponse` as it is / computed from the prompt |
| `prompts` / `lastPrompt` | Every prompt asked / the last (a `StateError` before the first) |
| `reset()` | Forgets the script and the prompts |

Answers are used in order and the last one repeats once the script is
used up; a call with nothing scripted fails with `StateError:
MockChatModel: no answer scripted`.

### Tools and structured output

The tool loop runs your real tools: script the model's call, then its
answer. Continuing the function form, with the `Desk` and `LibraryTools`
of [Tools](#tools) in `lib/desk.dart` (add
`import 'package:library_app/desk.dart';` to its imports):

```dart
test('the model checks the shelf before it answers', () async {
  model
    ..respondToolCalls([
      const ToolCallPart(
        id: 'call-1',
        name: 'isAvailable',
        arguments: '{"title":"Dune"}',
      ),
    ])
    ..respond('Dune is on the shelf.');

  final answer = await app.getBean<Desk>().ask('Is Dune here?', reader: 'ann');

  expect(answer, 'Dune is on the shelf.');
  final results = model.prompts.last.messages.last as ToolResponseMessage;
  expect(results.responses.single.result, 'true');
});
```

A test of a paused reply scripts a call of a tool that requires
confirmation and reads `ToolCallDecisions.awaitingDecision(reply)`; one
that must not wait sets `properties:
{'spring.ai.tools.confirmation.enabled': false}`. For `entity<T>()`,
script the JSON the model would write, such as
`model.respond('{"title":"Dune","author":"Frank Herbert","year":1965,"genres":["science fiction"]}')`
for the `Book` of [Structured output](#structured-output); reasoning tags or a code fence around it are cleaned first, as
in production.

### A provider's own request

To check what a provider's model sends over HTTP, keep the provider's
model and replace the transport with the test starter's
`MockHttpTransport`, answering with the provider's JSON (the allowed
addresses are then not checked). The starter's own tests check every
provider this way, against their APIs' recorded requests and responses.

```dart
// test/ollama_request_test.dart
import 'package:library_app/librarian.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart';

void main() {
  final server = MockHttpTransport()
    ..when(HttpMethod.post, 'http://localhost:11434/api/chat').respond(
      200,
      json: {
        'model': 'qwen3:1.7b',
        'message': {'role': 'assistant', 'content': 'Dune'},
        'done': true,
        'done_reason': 'stop',
      },
    );
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<HttpTransport>(server)],
    properties: {'spring.ai.ollama.chat.model': 'qwen3:1.7b'},
  );

  test('sends the request to Ollama', () async {
    expect(await app.getBean<Librarian>().recommend('rainy'), 'Dune');
    expect('${server.lastRequest.url}', 'http://localhost:11434/api/chat');
  });
}
```

A `ChatModel` of your own (an adapter over a local engine) is checked
against what everything built on models expects with
`ChatModelContract.verify(model)` (or `.violations(model)`, the broken
rules as a list); `EmbeddingModelContract.verify(model)` does the same
for an `EmbeddingModel` (see [Local models](#local-models)).

### Live tests

A live test calls a real model. Keep such tests apart, tagged
(`@Tags(['live'])`, the tag declared in `dart_test.yaml`) and skipped
unless a variable asks for them (`skip:
Platform.environment['OLLAMA_LIVE'] == null`), with a generous `timeout`.
The starter's own `test/live/` runs against real services and is skipped
unless its variable is set. A local Ollama (`ollama serve`, with
`qwen3:1.7b` and `nomic-embed-text` pulled): a call, a stream, the tool
loop, `entity<T>()`, embeddings and retrieval, a session's memory.

```sh
OLLAMA_LIVE=1 dart test test/live/ollama_live_test.dart
```

Anthropic with a key of yours (a few cents a run, the smallest models):
the key in `x-api-key` and an OAuth token as a Bearer token, a call, a
stream, the tool loop with thinking, `entity<T>()` with the format
instructions and with Anthropic's structured output, a session whose
window cuts its history while the model thinks, the web search tool with
and without allowed callers.

```sh
# ANTHROPIC_API_KEY set in the environment
ANTHROPIC_LIVE=1 dart test test/live/anthropic_live_test.dart
```

More: [Testing](https://farum-azula.org/components/spring-boot-starter-ai/testing).

## Secure defaults

The starter starts closed: whatever could leak a key, reach a private
network, bill a model you did not choose, run a tool without a person,
or log what users wrote is off until you turn it on, and what you do not
name is not in the build. A closed default is one property away, and
the property says what you accepted.

A server that serves MCP to a browser page, uses an Ollama on its
network and logs the answers in development opens, each line on
purpose:

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: ollama
    ollama:
      base-url: http://models.library.internal:11434
    mcp:
      server:
        enabled: true
        allowed-origins: [https://catalog.library.example]
    chat:
      client:
        observations:
          log-completion: true   # a build switch: off at run time in a later document
  http:
    clients:
      allowed-addresses: [10.20.0.0/16]
```

| Area | Default | Changes it |
|---|---|---|
| Keys | A key from the environment goes only to its provider's own host over `https`; Microsoft Foundry does not take `OPENAI_API_KEY` | `spring.ai.<provider>.api-key: ${VARIABLE}` ([API keys](#api-keys)) |
| Keys | In a Flutter build, every AI key that is set is warned about once | Move the key to your server, or an `ApiKey` bean |
| Addresses | Every outgoing address is denied until allowed; each provider allows its base URL's host on its port; a host name opens only its public addresses | `spring.http.clients.allowed-addresses`, an `AllowedAddressesContributor` bean ([Outgoing addresses](#outgoing-addresses)) |
| Costs | No provider has a default model: every chat, embedding, image, transcription, speech and decision model is named (only moderation and OCR keep a default: `omni-moderation-latest`, `mistral-moderation-latest`, `mistral-ocr-latest`) | `spring.ai.<provider>.chat.model` and each model's `model` |
| Costs | Ollama downloads no model at start | `spring.ai.ollama.init.pull-model-strategy` |
| Data | OpenAI's Responses API always sends `store: false`; Google GenAI sends `store: false` unless asked | `spring.ai.google.genai.chat.store: true` |
| Build | A provider or feature not named is not in the build | The build switches ([Chat models](#chat-models-and-choosing-a-provider)) |
| Tools | A turn calls one tool 40 times and all tools 150 times at most; with `return-error-response` a model told of a limit that calls again ends the loop | `spring.ai.tools.limits.*` ([Tools](#tools)) |
| Tools | The calls of an answer cut at the token limit are not run | A `ToolExecutionEligibilityChecker` bean |
| Tools | A tool marked `requiresConfirmation` waits for a person | `spring.ai.tools.confirmation.*` (off: a warning at start) |
| Tools | A model may call only the tools of its request | `spring.ai.tools.resolution.fallback.enabled: true` |
| Tools | A tool's `Error` fails the call; an `Exception` reaches the model as its message, without its type | `spring.ai.tools.throw-exception-on-error`, a `ToolExecutionExceptionProcessor` bean |
| Tools | The tool context is never sent to the model, nor to an MCP server | A `ToolContextToMcpMetaConverter` bean (MCP only) |
| MCP server | Off and not in the build; browser origins refused; at most 1000 sessions, 100 per client, 30 minutes idle; 2 `GET` streams and 100 subscriptions a session; 16 listen streams a client, 1000 in all; bodies up to 16 MB | `spring.ai.mcp.server.*` ([MCP server](#mcp-server)) |
| MCP server | A tool that requires confirmation is not offered; the tools of the MCP servers the application is a client of are not offered | `expose-tools-requiring-confirmation`, `expose-mcp-client-tools` |
| MCP server | A tool's `Error` reaches the client as a bare internal error; a size or limit of 0 or less stops the start | None |
| MCP client | Off and not in the build; a stdio server's process gets only a few variables of the environment; messages over 16 MB are not read; a request waits 20 seconds at most | `spring.ai.mcp.client.*` ([MCP client](#mcp-client)) |
| Sessions | Not in the build; system messages are not stored in a session's log | `spring.ai.session.enabled`, `allow-system-messages` ([Sessions](#sessions)) |
| Logging | No prompt, answer or retrieved document is logged, and that code is not in the build | The content-logging switches, each warning at start ([Observations](#observations-logging-and-retries)) |
| Logging | A tool call's arguments and result are not in its observation | `spring.ai.tools.observations.include-content: true` |
| Logging | The AI observations' failures are not logged at error level | `spring.ai.chat.observations.include-error-logging: true` |

More: [Secure defaults](https://farum-azula.org/components/spring-boot-starter-ai/secure-defaults).

## Differences from Spring AI

The API, keys, defaults and behaviour follow Spring AI 2.1.0's sources.
Where they differ, it is because Dart has no reflection and no
overloads, because a client application ships its build to every user,
or because a default of Spring AI is open where this one is closed on
purpose.

Area by area (packaging and the build, models, secure defaults, tools,
the API, converters, MCP, what is not ported):
[Differences from Spring AI](https://farum-azula.org/components/spring-boot-starter-ai/differences).

## Examples

Both run on a local Ollama, so no key is needed:

```sh
ollama serve                    # if it is not running already
ollama pull qwen3:1.7b          # the chat model of both
ollama pull nomic-embed-text    # the embedding model of the guide's rag chapter
```

- [example/example.dart](example/example.dart): the shortest
  application. Once it has started it asks three things: a
  recommendation (`call().content()`), whether a book is on the shelf
  (a `@Tool` method of a bean that the model calls), and the novel Dune
  as a `Book` (`entity<Book>()`). Its configuration is
  [example/lib/resources/application.yml](example/lib/resources/application.yml).
  From this package's directory: `dart run build_runner build`, then
  `dart run example/example.dart`.
- [../../../example/ai_guide](../../../example/ai_guide/README.md): the AI guide in
  the repository (the sections above take several examples from it), one
  application with a chapter per Spring profile (chat, tools, structured
  output, RAG, sessions, an MCP server and client, the prompt cache),
  each written both declaratively and in code. From `example/ai_guide`:
  `dart run build_runner build`, then
  `dart run bin/main.dart --spring.profiles.active=rag` (without the
  option it lists the chapters).

## Documentation

The full documentation, a page per topic with more examples:
[farum-azula.org/components/spring-boot-starter-ai](https://farum-azula.org/components/spring-boot-starter-ai).
Every `spring.ai.*` property is listed on its
[Properties](https://farum-azula.org/components/spring-boot-starter-ai/properties)
page.
