# spring_boot_starter_ai

Spring AI for Dart. This starter brings the API of **Spring AI 2.1** to
[`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart): a
`ChatClient` that talks to a language model, tools the model can call,
answers read as Dart classes (structured output), retrieval-augmented
generation (RAG), conversations that are remembered (sessions), MCP
servers and clients, interfaces the model writes (A2UI), and many model
providers (OpenAI, Anthropic, Google GenAI, Ollama, Mistral AI, DeepSeek
and every server that speaks OpenAI's API) in one package. It runs on
the Dart VM, in AOT executables, in Flutter apps and on the web.

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

> **Tested live on Ollama only, so far.** The other providers are tested
> against their APIs' requests and responses, not yet against the real
> services. The plan: [roadmap/spring_ai.md](../../../roadmap/spring_ai.md).

**Documentation:** [farum-azula.org/components/spring-boot-starter-ai](https://farum-azula.org/components/spring-boot-starter-ai).
This README shows each feature in a few lines; its site page has the
rest. Every `spring.ai.*` property is on the
[Properties](https://farum-azula.org/components/spring-boot-starter-ai/properties)
page.

## Contents

- [Install](#install) and [Quick start](#quick-start)
- The chat: [ChatClient](#chatclient),
  [Messages and media](#messages-and-media), [Advisors](#advisors),
  [Chat options](#chat-options)
- Models: [Choosing a provider](#choosing-a-provider),
  [Providers](#providers), [Local models](#local-models),
  [API keys](#api-keys), [Outgoing addresses](#outgoing-addresses)
- The model calls your code: [Tools](#tools),
  [Structured output](#structured-output)
- Retrieval: [Embeddings](#embeddings), [Vector stores](#vector-stores),
  [RAG](#rag), [ETL](#etl), [Tokenizer](#tokenizer)
- [Sessions](#sessions), [MCP server](#mcp-server),
  [MCP client](#mcp-client), [A2UI](#a2ui)
- More models: [Decisions](#decisions), [Evaluators](#evaluators),
  [Images, audio and moderation](#images-audio-and-moderation)
- Running it: [Observations](#observations), [Testing](#testing),
  [Secure defaults](#secure-defaults),
  [Differences from Spring AI](#differences-from-spring-ai),
  [Examples](#examples)

## Install

```yaml
# pubspec.yaml
dependencies:
  spring_boot_starter_ai: ^0.12.7

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.7
```

`package:spring_boot_starter_ai/spring_boot_starter_ai.dart` exports the
starter together with `spring_boot_dart`, `spring_core_dart`,
`spring_web_dart` and the logging starter. The test support is
`package:spring_boot_starter_ai/testing.dart`; A2UI is
`package:spring_boot_starter_ai/a2ui.dart`, and its agent
`package:spring_boot_starter_ai/a2ui_agent.dart`. After every change to
your beans or to `application.yml`, run the generator:

```sh
dart run build_runner build
```

## Quick start

A complete application that asks a model on your own machine one
question, with [Ollama](https://ollama.com) (no account or key):

```sh
ollama serve              # if it is not running already
ollama pull qwen3:1.7b    # a small model that runs on a laptop
```

```yaml
# lib/resources/application.yml
spring:
  main:
    banner-mode: off
  ai:
    model:
      chat: ollama                 # the provider in the build: no other one's code
    ollama:
      chat:
        model: qwen3:1.7b          # required: no provider has a default model
        think: false
```

```dart
// bin/main.dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import 'spring_gen/main.spring.dart'; // written by `dart run build_runner build`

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
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await runApplicationAsync(args);
  final librarian = context.getBean<Librarian>();
  print(await librarian.recommend('rainy'));
  await context.closeAsync();
}
```

```sh
dart run build_runner build
dart run bin/main.dart
```

The same call in code, without annotations on your classes:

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
  await context.closeAsync();
}
```

Another provider is two lines of `application.yml` and a new
`build_runner` run; the Dart code does not change. More:
[Examples](https://farum-azula.org/components/spring-boot-starter-ai/examples).

## ChatClient

One chain of calls for a request: the system text, the user text with
its values, options, tools, advisors, and the answer as text, as a
stream or as a Dart class. A bean receives a `ChatClientBuilder` set up
from `spring.ai.*`:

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

More: [ChatClient](https://farum-azula.org/components/spring-boot-starter-ai/chat-client).

## Messages and media

A `Prompt` is the messages of a conversation and the options of the
call; each message holds ordered parts (text, reasoning, tool calls,
files). Templates fill `{name}` placeholders, from strings or from
resources:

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

More: [Messages and prompts](https://farum-azula.org/components/spring-boot-starter-ai/messages-and-prompts).

## Advisors

An advisor is what a call goes through on its way to the model and
back: the tool loop, memory, retrieval, a guard, a logger. A customizer
bean gives every client the same ones:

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

More: [Advisors](https://farum-azula.org/components/spring-boot-starter-ai/advisors).

## Chat options

`ChatOptions` are what every model understands; each provider's options
class adds its own. Defaults come from `application.yml`, a call
overrides them:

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

More: [Chat options](https://farum-azula.org/components/spring-boot-starter-ai/options).

## Choosing a provider

`spring.ai.model.chat` names the provider; only its code goes into the
build. Several models are several beans, each injected by its name:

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

More: [Chat models](https://farum-azula.org/components/spring-boot-starter-ai/models).

## Providers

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
```

Each provider's page lists its options and properties:
[Anthropic](https://farum-azula.org/components/spring-boot-starter-ai/providers/anthropic),
[OpenAI](https://farum-azula.org/components/spring-boot-starter-ai/providers/openai),
[Google GenAI](https://farum-azula.org/components/spring-boot-starter-ai/providers/google-genai),
[Ollama](https://farum-azula.org/components/spring-boot-starter-ai/providers/ollama),
[Mistral AI](https://farum-azula.org/components/spring-boot-starter-ai/providers/mistral-ai),
[DeepSeek](https://farum-azula.org/components/spring-boot-starter-ai/providers/deepseek),
[OpenAI-compatible servers](https://farum-azula.org/components/spring-boot-starter-ai/providers/compatible).

## Local models

A model on the user's device (the operating system's, or a file the app
ships) is a `ChatModel` bean on `LocalChatModel`, an adapter of a few
dozen lines; `ChatModelContract.verify` tests it:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

void contractTests(ChatModel model) {
  test('the adapter keeps the ChatModel contract', () async {
    await ChatModelContract.verify(model);
  });
}
```

More: [Local models](https://farum-azula.org/components/spring-boot-starter-ai/local-models).

## API keys

A key in a property is fine on a server; a key that changes while the
application runs (typed by the user, refreshed by your server) is an
`ApiKey` bean read on each request:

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

More: [API keys](https://farum-azula.org/components/spring-boot-starter-ai/api-keys).

## Outgoing addresses

Every provider calls only the addresses allowed; a private network is
closed until named:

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

More: [Outgoing addresses](https://farum-azula.org/components/spring-boot-starter-ai/outgoing-addresses).

## Tools

A tool is your code the model may call; the client's tool loop runs the
calls and sends the results back. `@Tool` methods of a bean, or
`FunctionToolCallback`s in code:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
class LibraryTools {
  final _shelf = {'Dune': true, 'Solaris': false};

  @Tool(description: 'Whether a book is on the shelf now, by its title')
  bool isAvailable(@ToolParam(description: 'The book title') String title) =>
      _shelf[title] ?? false;
}

@Service()
class Desk {
  Desk(ChatClientBuilder builder, LibraryTools tools)
    : chat = builder.defaultTools([tools]).build();

  final ChatClient chat;

  Future<String?> ask(String question) =>
      chat.prompt(question).call().content();
}
```

More: [Tools](https://farum-azula.org/components/spring-boot-starter-ai/tools).

## Structured output

`entity<T>()` shows the model the JSON Schema of an `@Introspected`
class and reads the answer as that class:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Introspected()
@JsonClassDescription('A published book')
class Book {
  const Book({required this.title, required this.year});

  @JsonPropertyDescription('The title, as printed on the cover')
  final String title;

  @JsonPropertyDescription('The year of the first edition')
  final int year;
}

Future<Book> describe(ChatClient chat, String title) => chat
    .prompt('The novel $title.')
    .call()
    .entity<Book>(validateSchema: true);
```

More: [Structured output](https://farum-azula.org/components/spring-boot-starter-ai/structured-output).

## Embeddings

An embedding is a vector that stands for a text's meaning;
`spring.ai.model.embedding` names the provider (`supabase` runs
gte-small in Supabase's Edge Runtime, with nothing else to set):

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      embedding: ollama
    ollama:
      embedding:
        model: nomic-embed-text
```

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

More: [Embeddings](https://farum-azula.org/components/spring-boot-starter-ai/embeddings).

## Vector stores

A vector store keeps documents with their vectors and finds the closest
to a query, with metadata filters:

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

More: [Vector stores](https://farum-azula.org/components/spring-boot-starter-ai/vector-stores).

## RAG

Before the model is called, the documents closest to the question are
found in a store and put into the prompt:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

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

More: [RAG](https://farum-azula.org/components/spring-boot-starter-ai/rag).

## ETL

Readers, splitters and writers that fill a store:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// The JSON: {"shelf": {"books": [{"title": "Dune", "summary": "Spice"}]}}
Future<List<Document>> readBooks(Resource catalog) =>
    JsonReader(catalog, jsonKeysToUse: ['title', 'summary'])
        .readAt('/shelf/books');
```

More: [ETL](https://farum-azula.org/components/spring-boot-starter-ai/etl).

## Tokenizer

`spring.ai.tokenizer.encoding` puts an encoding's data into the build
and a `TokenCountEstimator` bean that counts with it:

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

More: [Tokenizer](https://farum-azula.org/components/spring-boot-starter-ai/tokenizer).

## Sessions

A session keeps a conversation as a log of events; its advisors put the
history into each prompt and compact it when it grows:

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

Declaratively: `spring.ai.session.enabled: true` and a repository bean.
More: [Sessions](https://farum-azula.org/components/spring-boot-starter-ai/sessions).

## MCP server

With `spring.ai.mcp.server.enabled: true` the application is a Model
Context Protocol server, over stdio or HTTP, with its MCP-annotated
methods and specification beans:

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

More: [MCP server](https://farum-azula.org/components/spring-boot-starter-ai/mcp-server).

## MCP client

With `spring.ai.mcp.client.enabled: true` the servers you name (a
process or an HTTP address) give their tools to your chat clients:

```yaml
# lib/resources/application.yml
spring:
  ai:
    mcp:
      client:
        enabled: true
        stdio:
          connections:
            library:
              command: /srv/library_server/library_server
```

More: [MCP client](https://farum-azula.org/components/spring-boot-starter-ai/mcp-client).

## A2UI

A model can answer with an interface: [A2UI](https://a2ui.org) surfaces
made of the components of a catalog, drawn by a renderer (a Flutter app
with `spring_boot_starter_flutter_ai`, or your own). An `A2uiAgent`
handles one turn of a conversation: it asks the model, checks every
surface against the catalog and streams the accepted messages back.
`spring.ai.a2ui.enabled: true` is the build switch; a component is an
`@Introspected` class:

```dart
import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  const WeatherCard({required this.city, required this.temperature});

  @JsonPropertyDescription('The name of the city')
  final String city;

  @JsonPropertyDescription('The temperature in degrees Celsius')
  final int temperature;
}

@Configuration()
class WeatherComponents {
  @Bean()
  A2uiComponentSchema<WeatherCard> weatherCard() =>
      const A2uiComponentSchema();
}

A2uiAgent weatherAgent(ChatModel model, A2uiCatalogSchema catalog) =>
    A2uiAgent(ChatClient.create(model), catalog);
```

`a2ui_agent.dart` has the agent and the formats a model writes its
surfaces in (`ExpressFormatFactory`, `DirectJsonFormatFactory`), which
need A2UI's agent package; the catalog, the actions, the functions, the
messages and the client of an agent are `a2ui.dart`.

Your controller streams `agent.reply(message, owner: ...)`; the starter
imposes no endpoint. Closed by default: media and link URLs need an
origin in `spring.ai.a2ui.media.allowed-origins` or
`spring.ai.a2ui.links.allowed-origins`, and without a `SessionService`
the history is kept in memory, at most
`spring.ai.a2ui.memory.max-conversations` (1000) conversations of
`spring.ai.a2ui.memory.max-turns` (20) turns each. More:
[A2UI](https://farum-azula.org/components/spring-boot-starter-flutter-ai/a2ui).

## Decisions

A decision model answers questions about an input with probabilities:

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

More: [Decisions](https://farum-azula.org/components/spring-boot-starter-ai/decisions).

## Evaluators

An evaluator asks a model whether an answer stays with its documents:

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
  });
}
```

More: [Evaluators](https://farum-azula.org/components/spring-boot-starter-ai/evaluators).

## Images, audio and moderation

`ImageModel`, `TranscriptionModel`, `TextToSpeechModel` and
`ModerationModel`, each in the build only when its switch names a
provider:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

Future<ImageResponse> twoSketches(ImageModel images) => images.call(
  ImagePrompt.text(
    'A reading room at night, warm lamps, watercolour',
    options: const OpenAiImageOptions(n: 2, outputFormat: 'webp'),
  ),
);
```

More: [Images, audio and moderation](https://farum-azula.org/components/spring-boot-starter-ai/images-audio-moderation).

## Observations

Every model call, client call, advisor, tool call and store operation is
observed with Spring AI's `gen_ai.*` names; prompts and answers are
logged only when you ask, and calls are retried by `spring.ai.retry.*`:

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

More: [Observations, logging and retries](https://farum-azula.org/components/spring-boot-starter-ai/observations).

## Testing

`MockChatModel` answers what the test scripted and keeps every prompt
it was asked; everything above the model runs for real:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

void main() {
  test('the prompt carries the mood', () async {
    final model = MockChatModel()..respond('Dune, by Frank Herbert.');
    final answer = await ChatClient.create(
      model,
    ).prompt('Recommend a book for a rainy evening.').call().content();
    expect(answer, contains('Dune'));
    expect(
      model.lastPrompt.userMessage!.text,
      'Recommend a book for a rainy evening.',
    );
  });
}
```

In an application test, `BeanOverride<ChatModel>(model)` puts it in
place of the provider's. More:
[Testing](https://farum-azula.org/components/spring-boot-starter-ai/testing).

## Secure defaults

The starter starts closed: whatever could leak a key, reach a private
network, bill a model you did not choose, run a tool without a person,
or log what users wrote is off until a property turns it on, and what
you do not name is not in the build. The list:
[Secure defaults](https://farum-azula.org/components/spring-boot-starter-ai/secure-defaults).

## Differences from Spring AI

The API, keys, defaults and behaviour follow Spring AI 2.1.0. Where they
differ, it is because Dart has no reflection and no overloads, because a
client application ships its build to every user, or because a default
is closed on purpose:
[Differences from Spring AI](https://farum-azula.org/components/spring-boot-starter-ai/differences).

## Examples

- [example/example.dart](example/example.dart): the shortest
  application (a recommendation, a `@Tool` method, `entity<Book>()`) on
  a local Ollama. From this package's directory: `dart run build_runner
  build`, then `dart run example/example.dart`.
- [../../../example/ai_guide](../../../example/ai_guide/README.md): one
  application with a chapter per Spring profile (chat, tools, structured
  output, RAG, sessions, an MCP server and client, the prompt cache),
  each written both declaratively and in code.
