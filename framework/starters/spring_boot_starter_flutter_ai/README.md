# spring_boot_starter_flutter_ai

Generative UI for Flutter apps built on Spring Boot for Dart. The model
does not only answer with text: it answers with a sentence and a
**surface**, a small piece of UI made of your app's own widgets (a
weather card, a book with editions to reserve, stars to set). The model
writes that surface as data in A2UI, a protocol for agents that describe
UI; this package draws it with the Flutter team's A2UI packages.

The core idea: each component the model may use is a bean over an
`@Introspected` class. The class's fields are what the model fills in,
and the component's builder gets an instance of that class, typed and
validated, never a map of JSON.

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

> **Tested live on Ollama only, so far** (`qwen3:1.7b`; see
> [example/ai_chat](../../../example/ai_chat/README.md)). It is built on the
> Flutter team's A2UI packages from labs.flutter.dev (`a2ui_core`,
> `a2ui_flutter`, `a2ui_agent`, `json_schema_builder`), which are before
> 1.0 and bring a few third-party packages
> ([docs/dependencies.md](../../../docs/dependencies.md#2-exceptions)).

**Documentation:** [farum-azula.org/components/spring-boot-starter-flutter-ai](https://farum-azula.org/components/spring-boot-starter-flutter-ai)

## Contents

- [Install](#install)
- [Quick start](#quick-start)
- [Components and children](#components-and-children)
- [The catalog](#the-catalog)
- [Property names](#property-names)
- [Actions and action handlers](#actions-and-action-handlers)
- [Bindings](#bindings)
- [Functions](#functions)
- [Validation and errors](#validation-and-errors)
- [The conversation](#the-conversation)
- [The view](#the-view)
- [Sessions and history](#sessions-and-history)
- [The tokens a conversation spent](#the-tokens-a-conversation-spent)
- [Small models](#small-models)
- [Media](#media)
- [An agent elsewhere](#an-agent-elsewhere)
- [Keys](#keys)
- [Testing](#testing)
- [Examples](#examples)

## Install

```yaml
# pubspec.yaml
dependencies:
  spring_boot_starter_flutter_ai: ^0.12.5

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.5
```

The package needs Flutter 3.50 or later (Dart 3.14). It is the only
framework package an app has to list: it brings the AI starter
(`spring_boot_starter_ai`: the chat client, the model providers,
sessions) and the Flutter starter (`spring_boot_starter_flutter`: the
application widget, beans in widgets), and re-exports both, with the AI
starter's A2UI library (`package:spring_boot_starter_ai/a2ui.dart`).

The generator writes the code that Dart's missing reflection would
otherwise provide. Run it after you add or change a component's class:

```sh
dart run build_runner build    # once; `watch` keeps it running
```

It writes, under `lib/spring_gen/`:

| File | What is in it |
|---|---|
| `main.spring.dart` | `springApplication`: the application of the `@SpringBootApplication` `main`, with every bean found under `lib/` |
| `main.spring.introspection.dart` | `$applicationIntrospections`: each `@Introspected` class described in plain Dart (its name, constructor, fields and annotations) |
| `main.spring.env.dart`, `main.spring.debug.dart` | Parts of `main.spring.dart`: the `--dart-define` values the application may read, and what debug builds add |

The catalog reads your component classes from that introspection. That
is why a component keeps its name in a minified release build, where
`Type.toString()` gives `minified:cb` instead of the class name.

### One import

```dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
```

This one import gives you the starter's API (`A2uiComponent`,
`A2uiCatalog`, `A2uiConversation` and the rest), the AI starter
(`ChatClient`, `ChatClientBuilder`, `ChatModel`, `ModelCapabilities`,
`Media`, the sessions, the providers' options), the Flutter starter
(`SpringApplicationWidget`, `SpringStatelessWidget`, the bean
annotations, validation and JSON), and the A2UI types the API takes and
returns: `A2uiError`, `A2uiErrorDetail`, `A2uiRendererAction`,
`A2uiRendererError`, `A2uiValidationError`, `AgentToRendererMessage`,
`MessageProcessor`, `OpenUrlCallback`, `RendererToAgentMessage` and
`SurfaceModel` from `a2ui_core`; `A2uiSurface`, `CatalogImplementation`,
`ChildWidgetBuilder`, `ComponentImplementation`, `ComponentProps` and
`ComponentWidgetBuilder` from `a2ui_flutter`. Anything else of A2UI is
imported from its own package, which the app then lists itself.

An app whose catalog is the starter's `a2uiCatalog` bean needs no other
import. Two more libraries are for a catalog you build in code
([The two parts of a catalog built in code](#the-two-parts-of-a-catalog-built-in-code)):

| Library | What is in it |
|---|---|
| `package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart` | `A2uiMaterialWidgets`: the widgets of A2UI's basic catalog |
| `package:spring_boot_starter_flutter_ai/a2ui_agent.dart` | `A2uiAgentReplyFormat`: the formats a model writes its surfaces in, with `ExpressFormatFactory`, `DirectJsonFormatFactory` and `InferenceFormatFactory` of `a2ui_agent`; and the `A2uiAgent` of a server |

The parts of A2UI that need no widget come from the AI starter:
- the schema of a component (`A2uiComponentSchema`) and of the catalog
  (`A2uiCatalogSchema`), with their checks;
- `A2uiAction`, `A2uiBinding`, `A2uiActionHandler`, `A2uiFunction` and
  `@A2uiFunctionMapping`;
- the client of an agent on a server (`A2uiAgentClient`); the agent
  itself (`A2uiAgent`) is in the library `a2ui_agent.dart`;
- the `spring.ai.a2ui.*` properties.

This starter adds what draws: the widgets of the components, the
conversation and its view. A server with no Flutter uses the same
components (see the AI starter's
[A2UI](../spring_boot_starter_ai/README.md#a2ui)).

### The names left out: Image and TextInput

The AI starter has a class `Image` (an image an image model made) and a
class `TextInput` (the input of a decision model). Flutter has an `Image`
widget (`package:flutter/widgets.dart`) and a `TextInput` service
(`package:flutter/services.dart`). If this package exported the AI
starter's, a file that also imports Flutter's widgets would not compile
where it uses `Image`: the name would be ambiguous. So it leaves those
two out: in a file that imports this package, `Image` and `TextInput`
are Flutter's.

When you need the AI starter's, import the AI starter with a prefix (and
list `spring_boot_starter_ai` in your `pubspec.yaml`, since you import it
by name). Here, a book cover drawn by an image model is shown with
Flutter's `Image` widget:

```dart
// lib/generated_cover.dart
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart' as ai;
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Asks the image model for a cover: the AI starter's Image, which holds
/// either an address or the picture's bytes in base64.
Future<ai.Image?> drawCover(ImageModel images, String title) async {
  final response = await images.call(
    ImagePrompt.text('A book cover for "$title", in watercolour'),
  );
  return response.result?.output;
}

/// Shows the cover with Flutter's Image widget.
class GeneratedCover extends StatelessWidget {
  const GeneratedCover(this.cover, {super.key});

  final ai.Image cover;

  @override
  Widget build(BuildContext context) {
    if (cover.b64Json case final bytes?) {
      return Image.memory(base64Decode(bytes));
    }
    if (cover.url case final url?) {
      return Image.network(url);
    }
    return const SizedBox.shrink();
  }
}
```

One more name is left out the same way: the core's AOP `Advisor`. In
this package, `Advisor` is Spring AI's (an advisor of the chat client).

## Quick start

A weather card on a local model. The user asks for the weather, the
model answers with a sentence and a `WeatherCard`, and your widget draws
the card from a typed `WeatherCard` object. This is the package's
[`example/example.dart`](example/example.dart).

### 1. A local model

Install [Ollama](https://ollama.com), then:

```sh
ollama pull qwen3:1.7b
ollama serve      # unless the Ollama app is running already
```

`qwen3:1.7b` is a model of 1.7 billion parameters that answers in a
second or two on a laptop, and the one this package is tested on.

### 2. The app

```sh
flutter create weather_app
cd weather_app
```

Add the block of [Install](#install) to `pubspec.yaml`. The page below
uses Material widgets, which live in the `material_ui` package since
Flutter 3.50 (no longer in the SDK); add it unless `flutter create` did:

```yaml
# pubspec.yaml
dependencies:
  material_ui: ^1.11.0
```

### 3. The configuration

A Flutter app on Spring keeps its configuration in `lib/resources/`. The
generator embeds these files into the generated code, so they need no
`flutter: assets:` entry.

```yaml
# lib/resources/application.yml
spring:
  application:
    # Names the catalog the model is told about: weather:a2ui/v1.
    name: weather
  ai:
    model:
      chat: ollama             # the provider in the build: no other one's code
    ollama:
      base-url: http://localhost:11434
      chat:
        model: qwen3:1.7b
        think: false           # a small model answers faster without thinking first
        num-ctx: 8192          # the context window: room for the catalog's prompt
```

`spring.ai.model.chat` chooses the provider, and only that provider's
code is compiled into the app. The Ollama properties are the AI
starter's; `num-ctx` matters here because the catalog's description takes
a few thousand tokens of the prompt.

### 4. The code

```dart
// lib/main.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'spring_gen/main.spring.dart';

/// The data of the component: the model writes it, and the class is the
/// schema the model is told about.
@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  const WeatherCard({
    required this.city,
    required this.temperature,
    this.summary,
  });

  @JsonPropertyDescription('The city')
  @NotBlank()
  final String city;

  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final int temperature;

  @JsonPropertyDescription('One short sentence about the day')
  final String? summary;
}

/// The component, as a bean: a function from the data to its widget. The
/// starter's a2uiCatalog bean gathers every A2uiComponent bean.
@Configuration()
class WeatherComponents {
  @Bean()
  A2uiComponent<WeatherCard> weatherCard() => A2uiComponent(
    (card, ui) => Card(
      child: ListTile(
        title: Text(card.city),
        subtitle: card.summary == null ? null : Text(card.summary!),
        trailing: Text('${card.temperature} °C'),
      ),
    ),
  );
}

/// The conversation, held by a bean: the page shows it, and the
/// application ends it when it closes.
@Component()
class Assistant {
  Assistant(
    ChatClientBuilder builder,
    A2uiCatalog catalog,
    @Value(r'${spring.ai.ollama.chat.num-ctx}') int numCtx,
  ) : conversation = A2uiConversation(
        builder.build(),
        catalog,
        instructions: _instructions,
        // A context window under 32k tokens: A2UI's compact format.
        capabilities: ModelCapabilities(contextWindow: numCtx),
        // Only the app's components in the prompt, none of A2UI's own.
        components: {for (final c in catalog.components) catalog.nameOf(c)},
      );

  // A small model follows an example better than a grammar.
  static const _instructions =
      '''
${A2uiConversation.defaultInstructions}
To "What is the weather in Rome?":
Here is the weather in Rome.
<a2ui>
surface("weather-rome")
root = WeatherCard(city="Rome", temperature=24, summary="A warm, clear day.")
</a2ui>
''';

  final A2uiConversation conversation;

  @PreDestroy()
  void close() => conversation.dispose();
}

@SpringBootApplication()
void main() => runApp(
  SpringApplicationWidget(
    application: () => springApplication,
    child: const MaterialApp(home: WeatherPage()),
  ),
);

/// The conversation's texts and cards, and a field to ask.
class WeatherPage extends SpringStatelessWidget<(Assistant,)> {
  const WeatherPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (assistant,) = beans;
    return Scaffold(
      appBar: AppBar(title: const Text('Weather')),
      body: Column(
        children: [
          Expanded(child: A2uiConversationView(assistant.conversation)),
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'What is the weather in Paris?',
              ),
              onSubmitted: assistant.conversation.send,
            ),
          ),
        ],
      ),
    );
  }
}
```

What each part does:

`WeatherCard` is the component's data. `@Introspected()` makes the
generator describe it. Its fields become the component's properties, the
descriptions tell the model what each one means, and the constraints
(`@NotBlank`, `@Min`, `@Max`) are told to the model and checked before
the card is drawn.

`WeatherComponents` declares the component as a bean of type
`A2uiComponent<WeatherCard>`. The builder gets a `WeatherCard` and a
context `ui` (used for children and actions, below) and returns any
widget.

`Assistant` holds the conversation. It gets the `ChatClientBuilder` bean
(set up from `spring.ai.*`), the starter's `A2uiCatalog` bean and the
context window. `@PreDestroy` disposes the conversation with the
application.

`main` starts the application with `SpringApplicationWidget`. With
`child:` the app writes its own `MaterialApp`.

`WeatherPage` is a `SpringStatelessWidget`: the beans named in its type,
here `(Assistant,)`, are in `beans`. `A2uiConversationView` shows the
texts and the surfaces and follows the newest entry. `send` is called
with the text the user typed.

### 5. Run it

```sh
dart run build_runner build
flutter run -d macos     # or -d windows, -d linux
```

On macOS the app runs in a sandbox that refuses network calls until it
is allowed to make them. Add this to `macos/Runner/DebugProfile.entitlements`
and `macos/Runner/Release.entitlements`:

```xml
<key>com.apple.security.network.client</key>
<true/>
```

On a phone or an emulator, `localhost` is the device itself: point
`base-url` at your computer's address in the local network, and start
Ollama with `OLLAMA_HOST=0.0.0.0` so that it listens there.

### 6. What you see

Ask "What is the weather in Paris?". The model's sentence appears and
grows as it streams; then the card is drawn by your builder from a
`WeatherCard` object.

If the model writes a card of 70 °C, the card breaks `@Max(60)`. It is
not drawn. The conversation sends the model an error,
`VALIDATION_FAILED` at `/components/root/temperature` with the message
`temperature must be less than or equal to 60`, and the model corrects
the card in its next reply.

In a debug build the view also shows what was sent back to the model
and the errors it was asked to correct. A release build shows only the
texts, the surfaces and the failures meant for the user.

### The same app, built in code

Every part of the starter also works without beans. Here the page
builds the catalog and the conversation itself. `WeatherCard` stays an
`@Introspected` class; `WeatherComponents` and `Assistant` go.

```dart
// lib/main.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'spring_gen/main.spring.dart';
import 'spring_gen/main.spring.introspection.dart';

@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  const WeatherCard({
    required this.city,
    required this.temperature,
    this.summary,
  });

  @JsonPropertyDescription('The city')
  @NotBlank()
  final String city;

  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final int temperature;

  @JsonPropertyDescription('One short sentence about the day')
  final String? summary;
}

@SpringBootApplication()
void main() => runApp(
  SpringApplicationWidget(
    application: () => springApplication,
    child: const MaterialApp(home: WeatherPage()),
  ),
);

/// The page makes its own catalog and conversation, on the ChatModel
/// bean that spring.ai.* configures (Ollama here).
class WeatherPage extends SpringStatefulWidget<(ChatModel,)> {
  const WeatherPage({super.key});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends SpringState<WeatherPage, (ChatModel,)> {
  // The component in code, and the ObjectMapper that reads the model's
  // data into WeatherCard: it knows the class from the generated
  // introspection, so no application is needed for it.
  final catalog = A2uiCatalog(
    [
      A2uiComponent<WeatherCard>(
        (card, ui) => Card(
          child: ListTile(
            title: Text(card.city),
            trailing: Text('${card.temperature} °C'),
          ),
        ),
      ),
    ],
    ObjectMapper(
      introspector: Introspector(introspections: $applicationIntrospections),
    ),
    id: 'weather:a2ui/v1',
    basicWidgets: const A2uiMaterialWidgets(),
    replyFormat: const A2uiAgentReplyFormat(),
  );

  late final A2uiConversation conversation;

  @override
  void initState() {
    super.initState();
    final (chatModel,) = beans;
    conversation = A2uiConversation(
      ChatClient.create(chatModel),
      catalog,
      capabilities: const ModelCapabilities(contextWindow: 8192),
      components: {'WeatherCard'},
    );
  }

  @override
  void dispose() {
    conversation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Expanded(child: A2uiConversationView(conversation)),
        TextField(onSubmitted: conversation.send),
      ],
    ),
  );
}
```

The `ObjectMapper` is the framework's JSON mapper. Built with the
generated `$applicationIntrospections`, it can make a `WeatherCard` from
the model's JSON without an application. In an app you may inject the
`ObjectMapper` bean instead, which also follows `spring.json.*` (see
[Property names](#property-names)).

The model still comes from `spring.ai.*`, as the `ChatModel` bean. A
test replaces it with a scripted model (see [Testing](#testing)).

## Components and children

**Why.** The model writes JSON. A widget built from a map of JSON has to
check every key and every type itself, and one mistake of the model is a
crash or a blank widget. With a class, the check happens once, in the
catalog: it reads the model's properties into the class, checks the
constraints, and only then calls your builder with a typed object. The
same class tells the model what to write.

A few terms. A **component** is one kind of widget the model may use (a
book card). A **surface** is one piece of UI the model writes: a flat
list of components, each with an id, one of them the root (`root`). A
component that holds others, its **children**, names them by id.

### Example: a book card and its editions

Each edition is a component of its own, a child of the card:

```dart
// lib/library/book_card.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Introspected()
@JsonClassDescription(
  'A book the library has, with the editions a reader can reserve',
)
class BookCard {
  const BookCard({
    required this.title,
    required this.author,
    required this.editions,
  });

  @JsonPropertyDescription('The title of the book')
  @NotBlank()
  final String title;

  @JsonPropertyDescription('The author of the book')
  @NotBlank()
  final String author;

  // A list of another component's class: the card's children.
  @JsonPropertyDescription('The ids of its BookEdition components')
  @Length(min: 2, max: 4)
  final List<BookEdition> editions;
}

@Introspected()
@JsonClassDescription('One edition of a BookCard')
class BookEdition {
  const BookEdition({required this.format, this.available = false});

  @JsonPropertyDescription(
    'The format, a few words: hardcover, paperback, e-book, audiobook',
  )
  @NotBlank()
  final String format;

  @JsonPropertyDescription('Whether a copy is on the shelf now')
  final bool available;
}
```

Declarative: each component is a bean, and the starter's `a2uiCatalog`
bean gathers them all.

```dart
// lib/library/library_components.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'book_card.dart';

@Configuration()
class LibraryComponents {
  @Bean()
  A2uiComponent<BookCard> bookCard() => A2uiComponent(
    (card, ui) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(card.title, style: Theme.of(ui.context).textTheme.titleMedium),
            Text(card.author),
            // The editions, each drawn by its own component's builder.
            ...ui.children(card.editions),
          ],
        ),
      ),
    ),
  );

  @Bean()
  A2uiComponent<BookEdition> bookEdition() => A2uiComponent(
    (edition, ui) => ListTile(
      title: Text(edition.format),
      // The data of the card this edition belongs to.
      subtitle: Text(ui.parent<BookCard>()?.title ?? ''),
      trailing: Text(edition.available ? 'On the shelf' : 'On loan'),
    ),
  );
}
```

Programmatic: the same components in a catalog you build yourself.

```dart
// lib/library/library_catalog.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import '../spring_gen/main.spring.introspection.dart';
import 'book_card.dart';

A2uiCatalog libraryCatalog() => A2uiCatalog(
  [
    A2uiComponent<BookCard>(
      (card, ui) => Card(
        child: Column(
          children: [Text(card.title), ...ui.children(card.editions)],
        ),
      ),
    ),
    A2uiComponent<BookEdition>((edition, ui) => Text(edition.format)),
  ],
  ObjectMapper(
    introspector: Introspector(introspections: $applicationIntrospections),
  ),
  id: 'library:a2ui/v1',
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);
```

What the model writes for it, in A2UI's JSON: one surface, its root the
card, the editions by their ids.

```json
{
  "version": "1.0",
  "createSurface": {
    "surfaceId": "dune",
    "catalogId": "library:a2ui/v1",
    "components": [
      {
        "id": "root",
        "component": "BookCard",
        "title": "Dune",
        "author": "Frank Herbert",
        "editions": ["e1", "e2"]
      },
      {
        "id": "e1",
        "component": "BookEdition",
        "format": "Hardcover",
        "available": true
      },
      {
        "id": "e2",
        "component": "BookEdition",
        "format": "Paperback"
      }
    ]
  }
}
```

The catalog makes a `BookEdition` of `e1` and of `e2`, then a `BookCard`
whose `editions` holds those two objects. Your card's builder places
them with `ui.children(card.editions)`; each one is drawn by the
`BookEdition` builder.

### A2uiComponent

| Member | Meaning |
|---|---|
| `A2uiComponent<T>(builder, {name, description})` | The component of the data class `T`, drawn by `builder` |
| `A2uiComponent.of(schema, builder)` | The component of a schema shared with a server (an `A2uiComponentSchema<T>`), drawn by `builder` |
| `builder` | `Widget Function(T data, A2uiComponentContext ui)` |
| `name` | The name the model writes; `null` for `T`'s class name (see [Names](#names)) |
| `description` | What the component is, for the model; `null` for `T`'s `@JsonClassDescription` |
| `dataType` | `T` |

`T` must be an `@Introspected` class with a constructor: the catalog
makes the object with that constructor.

An `A2uiComponent<T>` is the AI starter's `A2uiComponentSchema<T>` (what
the model is told and what its replies are checked against) plus a
widget builder. A package shared by an app and its server can declare
the schemas, and the app adds the widgets. Here the book card of
[the example](#example-a-book-card-and-its-editions) takes its schema
from such a package (this bean in place of `bookCard`):

```dart
// lib/library/shared_book_card.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'book_card.dart';

// Shared with the server: the schema alone.
const bookCardSchema = A2uiComponentSchema<BookCard>(
  description: 'A book with its title and author',
);

@Configuration()
class SharedComponents {
  // Declarative: the schema drawn by a widget, a bean.
  @Bean()
  A2uiComponent<BookCard> sharedBookCard() => A2uiComponent.of(
    bookCardSchema,
    (book, ui) => ListTile(title: Text(book.title), subtitle: Text(book.author)),
  );
}

// Programmatic: the same component in a catalog built in code.
A2uiCatalog sharedBookCatalog(ObjectMapper mapper) => A2uiCatalog(
  [
    A2uiComponent<BookCard>.of(
      bookCardSchema,
      (book, ui) =>
          ListTile(title: Text(book.title), subtitle: Text(book.author)),
    ),
  ],
  mapper,
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);
```

A schema bean with no `A2uiComponent` (an `A2uiComponentSchema<T>` bean
alone) is still in the catalog: the model may use it, and its data is
checked. A surface draws it as an empty box, and the first time it is
drawn a warning is logged that names the component and asks for an
`A2uiComponent<T>`.

### The builder's context

The builder's second parameter, `ui`, is what the builder can do besides
reading its data:

| Member | What it does |
|---|---|
| `ui.children(list)` | The widgets of a list of this component's children, in order. Each is keyed by its node, so it keeps its state when the list changes |
| `ui.child(data)` | The widget of one child. An `ArgumentError` for data that is no child of this component (its parent's, another component's elsewhere), instead of drawing that component inside this one |
| `ui.parent<P>()` | The data of the component whose child this one is, when it is a `P`; otherwise `null` |
| `ui.run(action)` | What runs one of this component's actions from a gesture; `null` when the model gave none (see [Actions](#actions-and-action-handlers)) |
| `ui.write(data)` | Writes this component's changed two-way fields to the surface's data (see [Bindings](#bindings)) |
| `ui.context` | The `BuildContext` the widget is built in |

### The schema comes from the class

The model is told about each component through a JSON schema made from
its class. Each field is mapped to one of A2UI's types:

| Field | A2UI type | What the model may write |
|---|---|---|
| `String` | `DynamicString` | A literal, a data binding (`{"@path": "/title"}`) or a function call |
| `int`, `double`, `num` | `DynamicNumber` | The same, for a number |
| `bool` | `DynamicBoolean` | The same, for a boolean |
| `List<String>` | `DynamicStringList` | The same, for a list of strings |
| Another component's class (`BookCard featured`) | `ComponentId` | The id of one component |
| A list of another component's class (`List<BookEdition>`) | `ChildList` | A list of ids, or a template (below) |
| An `@A2uiAction` field | An action | An event named after its class, with a context (see [Actions](#actions-and-action-handlers)) |
| An `@A2uiBinding` field | `DataBinding` | A data binding only (see [Bindings](#bindings)) |
| Anything else (a nested class that is no component, a list of numbers) | `DynamicValue` | Any value, read with the `ObjectMapper` |

The schema's `required` list holds the constructor parameters that are
required, not nullable and without a default, and the `@NotNull` fields.
A field with a default, such as `this.available = false`, may be left
out.

`@JsonClassDescription` on the class describes the component, and
`@JsonPropertyDescription` on a field describes that property. A2UI's
types carry no JSON Schema keywords of their own, so each field's
constraints are added to its description: `@NotBlank` on `title` gives
`The title of the book. It must satisfy {"minLength":1,"pattern":"\\S"}.`, and
`@Length(min: 2, max: 4)` on the list gives `"minItems":2` and
`"maxItems":4`. The catalog checks the constraints itself before it
draws (see [Validation and errors](#validation-and-errors)).

`catalog.schemaOf(component)` gives the schema of one component of a
catalog.

### One child, and templates

A field of another component's class holds one child. The model writes
the child's id, and the builder places it with `ui.child`:

```dart
// lib/library/shelf.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'book_card.dart';

@Introspected()
@JsonClassDescription('A shelf of the library with one featured book')
class Shelf {
  const Shelf({required this.label, required this.featured});

  @NotBlank()
  final String label;

  // One child: the model writes "featured": "card-1".
  final BookCard featured;
}

@Configuration()
class ShelfComponents {
  @Bean()
  A2uiComponent<Shelf> shelf() => A2uiComponent(
    (shelf, ui) => Column(
      children: [Text(shelf.label), ui.child(shelf.featured)],
    ),
  );
}
```

A list of children may also be a **template**: one component, built once
for each item of a list in the surface's data. The surface's data (its
**data model**) is a JSON object the surface carries beside its
components. A template's bindings are relative to the item:

```json
{
  "version": "1.0",
  "createSurface": {
    "surfaceId": "dune",
    "catalogId": "library:a2ui/v1",
    "dataModel": {
      "editions": [{"format": "Hardcover"}, {"format": "Paperback"}]
    },
    "components": [
      {
        "id": "root",
        "component": "BookCard",
        "title": "Dune",
        "author": "Frank Herbert",
        "editions": {"componentId": "edition", "path": "/editions"}
      },
      {
        "id": "edition",
        "component": "BookEdition",
        "format": {"@path": "format"}
      }
    ]
  }
}
```

The `edition` component is built once per item of `/editions`. Each
item is a node of its own with its own data: the builder gets that
item's `BookEdition`, and `ui.parent<BookCard>()` gives the card.

While a reply streams, a card may arrive before its editions. A
component whose children have not arrived yet waits for them: it is
drawn unchecked, and a component that cannot be made without a missing
child (a `Shelf` before its book) is an empty placeholder until the
child comes. Neither is reported as an error.

### Names

The name the model writes for a component is the `name:` you give it, or
else its class's name **from the generated introspection**. The name is
never taken from `Type.toString()`, which a release web build minifies,
so a debug and a release build tell the model the same names.
`catalog.nameOf(component)` gives the name of a component of the
catalog.

```dart
// lib/library/renamed_components.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'book_card.dart';

@Configuration()
class RenamedComponents {
  // The model writes "Book", not "BookCard", and reads "A book of the
  // library" instead of the class's description.
  @Bean()
  A2uiComponent<BookCard> book() => A2uiComponent(
    (card, ui) => Text(card.title),
    name: 'Book',
    description: 'A book of the library',
  );
}
```

`name:` is also the way out when two classes of one name, in different
libraries, are both components: the catalog refuses two components of
one name.

A name must be an A2UI identifier, as Unicode's UAX #31 defines it: a
letter or `_` first, then letters, digits or `_`. `Book Card`, `1Card`,
`Book-Card` and `Rating$1` are refused.

### What fails at start

The catalog checks the components when it is made. With the starter it
is made at the application's start, so each of these stops the start
with a `StateError` (and `SpringApplicationWidget` shows its failure
screen):

| Mistake | Message |
|---|---|
| A data class that is no `@Introspected` class with a constructor | `The data of the A2uiComponent<Plain> is no @Introspected class with a constructor` (with the component's `name:` after it, when it has one) |
| A name that is no A2UI identifier | `The A2uiComponent name "Book-Card" is no A2UI identifier (UAX #31: a letter or "_" first, then letters, digits or "_")`, and, for a class's name, the advice to give another with `name:` |
| Two components of one name | `Two A2uiComponent beans are named BookCard` |

Property names, actions and bindings have checks of their own, listed in
their sections.

More: [Components](https://farum-azula.org/components/spring-boot-starter-flutter-ai/components).

## The catalog

**Why.** The model may only write what the app can draw. The **catalog**
is that list: the app's components with the schema of each. The
conversation describes it to the model in the prompt, checks the model's
reply against it, and draws the surfaces with it, so all three agree on
one set of names and properties.

`A2uiCatalog` holds the app's components, and A2UI's **basic catalog**
beside them: `Row`, `Column`, `List`, `Card`, `Tabs`, `Modal`,
`Divider`, `Text`, `Icon`, `Button`, `TextField`, `CheckBox`,
`ChoicePicker`, `Slider`, `DateTimeInput`, and the media components
`Image`, `Video` and `AudioPlayer` (off by default, see [Media](#media)).
The model may combine both: a `Column` of your `BookCard`s, a
`TextField` form.

### The bean

With the starter, the catalog is a bean named `a2uiCatalog`, made of:

- every `A2uiComponent` bean;
- every `A2uiComponentSchema` bean that is no `A2uiComponent`, drawn as
  an empty box (see [A2uiComponent](#a2uicomponent));
- every `A2uiActionHandler` bean (see [Actions](#actions-and-action-handlers));
- every `A2uiFunction` bean and `@A2uiFunctionMapping` method (see
  [Functions](#functions));
- the `ObjectMapper` bean, which reads the components' data;
- the `BeanValidator` bean, which checks it (or a validator of the
  mapper's introspection when there is none);
- the `a2uiBasicWidgets` bean, which draws A2UI's basic catalog
  (`A2uiMaterialWidgets`; an `A2uiBasicWidgets` bean of yours replaces
  it);
- the `a2uiReplyFormat` bean, how the model writes its surfaces
  (`A2uiAgentReplyFormat`; an `A2uiReplyFormat` bean of yours replaces
  it);
- the properties below.

```yaml
# lib/resources/application.yml
spring:
  application:
    name: library
  ai:
    a2ui:
      catalog-id: library:a2ui/v1          # here the same as the default
      media:
        allowed-origins:
          - https://covers.example.org     # see Media
```

| Property | Default | Meaning |
|---|---|---|
| `spring.ai.a2ui.enabled` | `true` | A2UI is in the build; `false` leaves the catalog, the conversation's beans and their code out |
| `spring.ai.a2ui.catalog-id` | `catalog-url`, else `<spring.application.name>:a2ui/v1` (`app:a2ui/v1` without a name) | The id of the app's catalog. The model names it in each surface it writes |
| `spring.ai.a2ui.catalog-url` | none | Where the catalog's document is published; the default id. Nothing is fetched from it |
| `spring.ai.a2ui.media.allowed-origins` | empty: no media | The https origins whose URLs `Image`, `Video` and `AudioPlayer` may load (see [Media](#media)) |

These are the AI starter's properties; its
[A2UI](../spring_boot_starter_ai/README.md#a2ui) section lists the rest
(other parties' catalogs, a client's inline catalogs, the remote agent).

Beside `a2uiCatalog`, the bean `a2uiCatalogSchema` is the catalog's
`schema`, the AI starter's `A2uiCatalogSchema`: the same components
without widgets, which an `A2uiAgent` takes.

Inject the catalog where a conversation is made, as `Assistant` does in
the [Quick start](#quick-start).

### Your own catalog bean

An `A2uiCatalog` bean of the application replaces the starter's
`a2uiCatalog`. Declare one for the constructor's options that have no
property: `openUrl:` and `locale:`. Your bean then passes the
components, the handlers, the functions, the validator, the basic
widgets, the reply format and the id itself, and the `spring.ai.a2ui.*`
properties no longer apply. The `@A2uiFunctionMapping` methods are not
added to it: its functions are the `A2uiFunction` beans it passes.

Here the basic catalog's `openUrl` function opens the model's links with
the [url_launcher](https://pub.dev/packages/url_launcher) package (add it
to `pubspec.yaml`). Without `openUrl:` that function fails; give it only
for a model you trust, since the model chooses the link.

```dart
// lib/library/library_catalog_configuration.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:url_launcher/url_launcher.dart';

@Configuration()
class LibraryCatalogConfiguration {
  @Bean()
  A2uiCatalog libraryCatalog(
    List<A2uiComponent<Object>> components,
    List<A2uiActionHandler<Object>>? handlers,
    List<A2uiFunction<Object, Object?>>? functions,
    ObjectMapper mapper,
    BeanValidator? validator,
    A2uiBasicWidgets basicWidgets,
    A2uiReplyFormat replyFormat,
  ) => A2uiCatalog(
    components,
    mapper,
    handlers: handlers ?? const [],
    functions: functions ?? const [],
    validator: validator,
    basicWidgets: basicWidgets,
    replyFormat: replyFormat,
    id: 'library:a2ui/v1',
    locale: 'en-GB',
    openUrl: (url) => launchUrl(url),
  );
}
```

### The constructor

| Parameter | Default | Meaning |
|---|---|---|
| `components` (positional) | required | The app's components |
| `mapper` (positional) | required | The `ObjectMapper` that reads the components' data; it must know their classes (an introspector with them) |
| `id` | `app:a2ui/v1` | The catalog's id |
| `schemas` | none | Components without a widget (`A2uiComponentSchema`), drawn as an empty box |
| `handlers` | none | The `A2uiActionHandler` of each action context class |
| `functions` | none | The app's functions (see [Functions](#functions)) |
| `validator` | a `BeanValidator` of the mapper's introspector | What checks the components' data, the written bindings and the actions' contexts |
| `basicWidgets` | none: the catalog draws nothing and says so | What draws A2UI's basic catalog: `const A2uiMaterialWidgets()` (see [below](#the-two-parts-of-a-catalog-built-in-code)) |
| `replyFormat` | none: a conversation with a `ChatClient` says so | How the model writes its surfaces: `const A2uiAgentReplyFormat()` (see [below](#the-two-parts-of-a-catalog-built-in-code)) |
| `openUrl` | none: the basic catalog's `openUrl` fails | Opens a link of the basic catalog's `openUrl` function. Only for a model you trust |
| `locale` | `en-US` | The basic catalog's locale |
| `allowedMediaOrigins` | none: no media | The https origins the media components may load (see [Media](#media)) |

### The two parts of a catalog built in code

The widgets of A2UI's basic catalog and the reader of the model's replies
are in libraries of their own, so that the starter itself is a package of
every platform and of WebAssembly on pub.dev: the first bring the
`video_player` plugin, which has no Windows and no Linux, the second the
`antlr4` parser. The `a2uiCatalog` bean has both. A catalog you build is
given them:

```dart
// lib/library/plain_catalog.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

A2uiCatalog plainCatalog(
  List<A2uiComponent<Object>> components,
  ObjectMapper mapper,
) => A2uiCatalog(
  components,
  mapper,
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);
```

| Without | What throws a `StateError` that names the import |
|---|---|
| `basicWidgets` | `processor`, `basic`, and every `A2uiConversation` when it is made; the catalog still gives its `document()` and schemas |
| `replyFormat` | An `A2uiConversation` with a `ChatClient` when it is made, unless it has a `format:` of its own; `A2uiConversation.remote` needs none |

A conversation that needs both names both in one error. In an application
a class of yours is given them by the container: the beans
`A2uiBasicWidgets` and `A2uiReplyFormat`, as in
[Your own catalog bean](#your-own-catalog-bean).

Widgets of your own for the basic catalog are an `A2uiBasicWidgets`: a
builder for each component, by its name. A bean of it replaces the
starter's; a catalog built in code takes it as `basicWidgets:`. Here the
`Divider` is a gap, and the rest A2UI's:

```dart
// lib/library/quiet_widgets.dart
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Component()
class QuietWidgets implements A2uiBasicWidgets {
  @override
  Map<String, ComponentWidgetBuilder> get builders => {
    ...const A2uiMaterialWidgets().builders,
    'Divider': (context, node, props, buildChild) => const SizedBox(height: 16),
  };
}
```

A component left out, or a name the basic catalog has not, is a
`StateError` that names it. The components' schemas and the basic
catalog's functions stay the ones the model is told of.

### What it holds

| Member | What |
|---|---|
| `id`, `components`, `functions`, `mapper`, `validator` | As given |
| `schema` | The catalog without widgets, the AI starter's `A2uiCatalogSchema`: the checks, the document, the schemas |
| `nameOf(component)` | The name the model writes for a component of the catalog |
| `schemaOf(component)` | The JSON schema of one component, in A2UI's types |
| `argumentsSchemaOf(function)` | The JSON schema of one function's arguments |
| `implementation` | The app's catalog as A2UI's `CatalogImplementation` |
| `basic` | A2UI's basic catalog, its media components guarded |
| `catalogs` | Both, the basic one first: what a renderer takes |
| `processor({outbound, unhandled, handlerFailed})` | A renderer of the catalogs, A2UI's `MessageProcessor` (see [An agent elsewhere](#an-agent-elsewhere)) |
| `validate(surface)` | What the app's components on a surface break now (see [Validation and errors](#validation-and-errors)) |
| `document()` | The catalog as A2UI's catalog document (see [An agent elsewhere](#an-agent-elsewhere)) |
| `allowedMediaOrigins` | The media origins allowed |
| `A2uiCatalog.mediaComponents` | `{'Image', 'Video', 'AudioPlayer'}` |

### Pruning: the components the model may use

A conversation tells the model about every component of both catalogs,
unless its `components:` names the ones the model may use. A small model
picks better among a few, and a shorter prompt is faster:

```dart
// lib/library/pruned_conversations.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Only the app's own components: none of the basic catalog.
A2uiConversation appComponentsOnly(ChatClient chat, A2uiCatalog catalog) =>
    A2uiConversation(
      chat,
      catalog,
      components: {
        for (final component in catalog.components) catalog.nameOf(component),
      },
    );

/// The book card, and the basic Column and TextField for a form.
A2uiConversation booksAndForms(ChatClient chat, A2uiCatalog catalog) =>
    A2uiConversation(
      chat,
      catalog,
      components: {'BookCard', 'BookEdition', 'Column', 'TextField'},
    );
```

The model is told only about the components named, and its replies are
checked against them: a component left out is refused like an unknown
one.

The basic catalog comes with guidance and examples of its own. Pruned,
it keeps only the paragraphs and examples that name none of the
components left out: its advice to use `Row` and `Column` goes when
`Row` is out, and its form of `TextField`s stays only while `Column` and
`TextField` are in. With none of its components named, the basic catalog
is left out of the prompt entirely, functions and guidance included.

The media components stay out while no media origin is allowed,
whatever `components:` says.

More: [The catalog](https://farum-azula.org/components/spring-boot-starter-flutter-ai/catalog).

## Property names

**Why.** The model writes what the schema tells it. If the schema said
`display_label` and the catalog read `label`, every component the model
wrote right would come back as "label must not be null". So a property
has one name everywhere: in the schema, in what the catalog reads back,
in an action's context, and in the path of an error.

That name is the one the `ObjectMapper` gives the field, in this order:

1. its `@JsonProperty` name, on the field or the constructor parameter;
2. else the field's name in the class's `@JsonNaming` strategy;
3. else the field's name in the mapper's strategy:
   `spring.json.property-naming-strategy` for the `ObjectMapper` bean,
   lower camel case by default.

Each class follows its own rule. An action's context class without an
`@JsonNaming` of its own follows the mapper's strategy, even when the
component's class has one.

### Example

```dart
// lib/library/loans.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

// One property renamed.
@Introspected()
class ShelfNotice {
  const ShelfNotice({required this.label});

  @JsonProperty('display_label')
  @NotBlank()
  final String label;
}

// The whole class in snake case.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
class LoanSlip {
  const LoanSlip({
    required this.readerName,
    required this.dueInDays,
    this.onRenew,
  });

  final String readerName; // reader_name

  @Min(1)
  final int dueInDays; // due_in_days

  @A2uiAction()
  final RenewLoan? onRenew; // on_renew
}

// An action's context: the mapper's strategy (lower camel case here).
@Introspected()
class RenewLoan {
  const RenewLoan({this.extraDays});

  @Max(30)
  final int? extraDays; // extraDays
}
```

Each of the two is a component as in
[Components](#components-and-children), with an `A2uiComponent` bean of
its own; only the names matter here. The model writes:

```json
{"id": "root", "component": "LoanSlip", "reader_name": "Ada", "due_in_days": 7,
 "on_renew": {"event": {"name": "RenewLoan", "context": {"extraDays": 7}}}}
```

A slip due in 0 days is refused at the name the model wrote:
`VALIDATION_FAILED` at `/components/root/due_in_days`, with the message
`due_in_days must be greater than or equal to 1`. A `ShelfNotice` with a
blank label is refused at `/components/root/display_label`.

### The strategy of the whole app

Declarative, a property of the `ObjectMapper` bean, which the
`a2uiCatalog` bean reads with:

```yaml
# lib/resources/application.yml
spring:
  json:
    property-naming-strategy: SNAKE_CASE
```

Programmatic, the mapper of a catalog you build:

```dart
// lib/library/snake_case_catalog.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import '../spring_gen/main.spring.introspection.dart';

A2uiCatalog snakeCaseCatalog(List<A2uiComponent<Object>> components) =>
    A2uiCatalog(
      components,
      ObjectMapper(
        introspector: Introspector(introspections: $applicationIntrospections),
        namingStrategy: PropertyNamingStrategy.snakeCase,
      ),
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
```

| Strategy | `pickupDesk` becomes | In a catalog |
|---|---|---|
| `LOWER_CAMEL_CASE` (the default) | `pickupDesk` | works |
| `UPPER_CAMEL_CASE` | `PickupDesk` | works |
| `SNAKE_CASE` | `pickup_desk` | works |
| `UPPER_SNAKE_CASE` | `PICKUP_DESK` | works |
| `LOWER_CASE` | `pickupdesk` | works |
| `KEBAB_CASE` | `pickup-desk` | refused: the start fails |
| `LOWER_DOT_CASE` | `pickup.desk` | refused: the start fails |

### What fails at start

A2UI's catalog document takes only property names that are UAX #31
identifiers: a letter or `_` first, then letters, digits or `_`. The
catalog checks every property name of every component when it is made,
and fails with a `StateError` that names the property, its component and
its field. With `@JsonProperty('display-label')` on `ShelfNotice.label`:

```text
The property "display-label" of the A2uiComponent ShelfNotice (its field label) is no A2UI identifier (UAX #31: a letter or "_" first, then letters, digits or "_"): name it otherwise with @JsonProperty, or its class with @JsonNaming
```

Refused, for example: a field named `amount$`, a
`@JsonProperty('display-label')`, and `KEBAB_CASE` or `LOWER_DOT_CASE`
as the mapper's strategy (a class whose own `@JsonNaming` gives
identifiers still works under them).

More: [Property names](https://farum-azula.org/components/spring-boot-starter-flutter-ai/property-names).

## Actions and action handlers

**Why.** An action is what a tap on a component does. Some taps are the
app's to answer at once, such as reserving an edition: asking the model
again would be slow and cost tokens. Others are questions for the model,
such as "send my rating". An action is handled by the app when the app
has a handler for it, and goes to the model when it has none.

`@A2uiAction()` on a field makes it an action. The field's type, an
`@Introspected` class, is the action's **context**: what the model may
say with it. The model writes an event named after that class, with a
context of its properties. Make the field nullable: a component the
model wrote without an action is still valid, and it is then not
tappable.

### Example: reserving an edition

The files are those of [Components](#components-and-children), changed
for the action. The edition gets an action whose context is
`ReserveEdition`:

```dart
// lib/library/book_card.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Introspected()
@JsonClassDescription(
  'A book the library has, with the editions a reader can reserve',
)
class BookCard {
  const BookCard({
    required this.title,
    required this.author,
    required this.editions,
  });

  @NotBlank()
  final String title;

  @NotBlank()
  final String author;

  @Length(min: 2, max: 4)
  final List<BookEdition> editions;
}

@Introspected()
@JsonClassDescription('One edition of a BookCard, tapped to reserve it')
class BookEdition {
  const BookEdition({required this.format, this.onReserve});

  @NotBlank()
  final String format;

  // What a tap on the edition does; null when the model gave none.
  @A2uiAction()
  @JsonPropertyDescription('What a tap on the edition does')
  final ReserveEdition? onReserve;
}

// The action's context: what the model may say with it.
@Introspected()
class ReserveEdition {
  const ReserveEdition({this.note});

  @Length(max: 20)
  final String? note;
}
```

The reservations are the app's own state. A
`@ChangeNotifierComponent` is a bean that notifies the widgets reading
it after each of its methods:

```dart
// lib/library/reservations.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@ChangeNotifierComponent()
class Reservations {
  final _reserved = <String, String>{};

  /// The format reserved of each book, by title.
  Map<String, String> get reserved => Map.unmodifiable(_reserved);

  /// Reserves an edition, unless one of the same title is reserved.
  void reserve(String title, String format) =>
      _reserved.putIfAbsent(title, () => format);
}
```

The edition's widget runs the action from a tap. `ui.run` gives `null`
when the model gave no action, which disables the button:

```dart
// lib/library/edition_button.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'book_card.dart';
import 'reservations.dart';

/// An edition as a button, until an edition of its book is reserved.
class EditionButton extends SpringStatelessWidget<(Reservations,)> {
  const EditionButton(
    this.edition, {
    required this.title,
    required this.onTap,
    super.key,
  });

  final BookEdition edition;
  final String? title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (reservations,) = beans;
    final reserved = reservations.reserved[title];
    return OutlinedButton(
      onPressed: reserved == null ? onTap : null,
      child: Text(
        reserved == edition.format
            ? '${edition.format}, reserved'
            : edition.format,
      ),
    );
  }
}
```

Declarative: the components and the handler are beans.

```dart
// lib/library/library_components.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'book_card.dart';
import 'edition_button.dart';
import 'reservations.dart';

@Configuration()
class LibraryComponents {
  @Bean()
  A2uiComponent<BookCard> bookCard() => A2uiComponent(
    (card, ui) => Card(
      child: Column(
        children: [
          Text(card.title),
          Text(card.author),
          ...ui.children(card.editions),
        ],
      ),
    ),
  );

  @Bean()
  A2uiComponent<BookEdition> bookEdition() => A2uiComponent(
    (edition, ui) => EditionButton(
      edition,
      title: ui.parent<BookCard>()?.title,
      onTap: ui.run(edition.onReserve),
    ),
  );

  // Handled in the app: the model is not asked again.
  @Bean()
  A2uiActionHandler<ReserveEdition> reserveEdition(
    Reservations reservations,
  ) => A2uiActionHandler((reserve, event) {
    final card = event.parent<BookCard>(); // the edition's book
    final edition = event.source<BookEdition>(); // the edition tapped
    if (card != null && edition != null) {
      reservations.reserve(card.title, edition.format);
    }
  });
}
```

Programmatic: the handlers of a catalog you build.

```dart
// lib/library/library_catalog.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import '../spring_gen/main.spring.introspection.dart';
import 'book_card.dart';
import 'reservations.dart';

A2uiCatalog libraryCatalog(
  List<A2uiComponent<Object>> components,
  Reservations reservations,
) => A2uiCatalog(
  components,
  ObjectMapper(
    introspector: Introspector(introspections: $applicationIntrospections),
  ),
  handlers: [
    A2uiActionHandler<ReserveEdition>((reserve, event) {
      final card = event.parent<BookCard>();
      final edition = event.source<BookEdition>();
      if (card != null && edition != null) {
        reservations.reserve(card.title, edition.format);
      }
    }),
  ],
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);
```

What the model writes on an edition:

```json
{
  "id": "e1",
  "component": "BookEdition",
  "format": "Hardcover",
  "onReserve": {
    "event": {
      "name": "ReserveEdition",
      "context": {"note": "for Friday"}
    }
  }
}
```

A context value may also be a data binding (`{"@path": "/note"}`). The
builder's `edition.onReserve` holds the context as it was when the
component was built; the handler gets the context A2UI sends at the
tap, read into the class again and checked.

### The action's schema

The event's name is the context class's name from the generated
introspection (so a minified build keeps it), and the schema allows only
that name. The context has the class's properties, in A2UI's types,
named as the `ObjectMapper` names them. The action and its event take no
key they do not name: `metadata` the model writes on them is refused
with its reply. The description is the field's
`@JsonPropertyDescription`, followed by "The action ReserveEdition: an
event of that name, with a context of these properties."

### The handler and the event

`A2uiActionHandler<C>` handles the actions whose context is a `C`. Its
function gets the typed context and an `A2uiActionEvent`:

| Member of the event | What |
|---|---|
| `name` | The action's name: its context class's name |
| `surfaceId` | The surface it ran on |
| `sourceComponentId` | The id of the component that ran it |
| `source<T>()` | The typed data of the component that ran it, when it is a `T` |
| `parent<T>()` | The typed data of that component's parent, when it is a `T` |

`source` and `parent` are the data of the very instance tapped. In a
template list, where one component is built once per item, a tap on the
second item gives the second item's data and its card.

The handler may return a `Future`. Only one handler per context class:
two fail the start.

### The context is checked first

Before the handler runs, the context is read as `C` and checked by the
catalog's `BeanValidator`. A violation is refused as `VALIDATION_FAILED`
at `/components/<id>/<field>/event/context/<property>`: a note of more
than 20 characters gives `/components/e1/onReserve/event/context/note`. A
context that cannot be read as `C` is refused at
`/components/<id>/<field>/event/context`. The handler does not run, the
error goes to the surface, and a conversation sends it to the model.

### Only the app's own actions reach a handler

A handler runs only for the action of an app component's `@A2uiAction`
field of class `C`, run by `ui.run`. The model may also write a basic
`Button` whose event is named `ReserveEdition`, with any context it
likes: that action does not run your handler, it goes to the model. So a
model, or a prompt injected into what it read, cannot run your handler
with a context it made up on a component of its own.

### Actions without a handler

An action no handler handles (an app component's action whose context
class has no handler, or any action of a basic component) goes to the
model as the next turn of a conversation, with its name, its context and
the surfaces' data. A processor of your own passes it to its
`unhandled` callback and to its `outbound` as an `ActionMessage`, without
the catalog's own dispatch metadata. An action a handler handled goes
nowhere else.

### A handler that fails

A handler that throws, or whose future fails, is reported to
`FlutterError.reportError` and to the processor's `handlerFailed`; it is
not sent to the model. A conversation shows the user a failure entry,
`The action ReserveEdition failed.`, in every build, and the details in
an error entry, a diagnostic shown in debug builds.

An action A2UI itself refuses to send when tapped is `INVALID_ACTION` on
its surface, with the message
`The action ReserveEdition of 'e1' could not be sent: <reason>`, and a
conversation sends it to the model.

### What fails at start

| Mistake | Message |
|---|---|
| An `@A2uiAction` field whose type is no `@Introspected` class with a constructor | `@A2uiAction BookEdition.onReserve: its type <type> is no @Introspected class with a constructor` |
| Two action context classes of one name, in different libraries | `Two action context classes are named ReserveEdition` |
| Two handlers of one context class | `Two A2uiActionHandler beans handle ReserveEdition` |
| A handler of a context class no component has an `@A2uiAction` field of (it would never run) | `The A2uiActionHandler of RenewLoan handles no action: no component of the catalog has an @A2uiAction field of class RenewLoan` |

More: [Actions](https://farum-azula.org/components/spring-boot-starter-flutter-ai/actions).

## Bindings

**Why.** An input the user sets, such as stars, a quantity or a choice,
belongs to the surface's data model, where the model reads it with the
next message and other components read it too. A **data binding** is a
property whose value is a path into that data model
(`{"@path": "/stars"}`) instead of a literal. `@A2uiBinding()` on a
mutable field binds it two ways: the model must give a binding, your
widget changes the field, and `ui.write` writes the change back to the
data model, each changed field validated first.

### Example: a rating

```dart
// lib/library/rating.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Introspected()
@JsonClassDescription(
  'Stars from 0 to 5 the user sets, and a button that sends them to you',
)
class Rating {
  Rating({required this.label, this.stars = 0, this.onSend});

  @JsonPropertyDescription('What the user rates, a few words')
  @NotBlank()
  final String label;

  // Bound two ways: mutable, never final.
  @A2uiBinding()
  @Min(0)
  @Max(5)
  int stars;

  // No handler in the app: a tap sends the stars to the model.
  @A2uiAction()
  final SendRating? onSend;
}

@Introspected()
class SendRating {
  const SendRating();
}
```

```dart
// lib/library/rating_components.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'rating.dart';

@Configuration()
class RatingComponents {
  @Bean()
  A2uiComponent<Rating> rating() => A2uiComponent(
    (rating, ui) => Row(
      children: [
        Text(rating.label),
        for (var star = 1; star <= 5; star++)
          IconButton(
            tooltip: '$star of 5',
            icon: Icon(star <= rating.stars ? Icons.star : Icons.star_border),
            // Checked against @Min and @Max, then written to the data model.
            onPressed: () => ui.write(rating..stars = star),
          ),
        TextButton(onPressed: ui.run(rating.onSend), child: const Text('Send')),
      ],
    ),
  );
}
```

The binding is the same in a catalog built in code: `@A2uiBinding` is on
the class, and `ui.write` is the builder's, however the component was
declared.

What the model writes: the property is a binding, and the value is in
the surface's data model.

```json
{
  "version": "1.0",
  "createSurface": {
    "surfaceId": "rate-dune",
    "catalogId": "library:a2ui/v1",
    "sendDataModel": true,
    "dataModel": {"stars": 3},
    "components": [
      {
        "id": "root",
        "component": "Rating",
        "label": "Dune",
        "stars": {"@path": "/stars"},
        "onSend": {"event": {"name": "SendRating"}}
      }
    ]
  }
}
```

### ui.write

`ui.write(data)` takes this component's data, changed by the widget:

1. Each `@A2uiBinding` field whose value changed since the component was
   built is checked by the catalog's `BeanValidator`, that property
   alone.
2. A valid value is written to the path the model bound it to. The data
   model changes, and every component bound to it is built again, this
   one included.
3. A refused value is not written. It goes to the surface as
   `VALIDATION_FAILED` at `/components/<id>/<property>`, with a message
   such as `stars must be less than or equal to 5`.

It returns `true` when every changed value was written, `false` when
one was refused or the data has no bindings. Each refused write is
reported, every time: the same value refused twice is two errors. In a
conversation each one is sent to the model, also when it happens while
a reply streams or after a reply was cut off.

The property's schema is A2UI's `DataBinding`: a literal is refused. Its
description is the field's `@JsonPropertyDescription` followed by "A
data binding: the user changes it."

With `"sendDataModel": true` on the surface (the default instructions
ask for it on a surface with inputs), the data model goes to the model
with the next user message, action or error turn, so the model reads the
stars the user set. It goes with the latest message only, never into the
history.

### What fails at start

`@A2uiBinding` on a `final` field, which the widget could not change:
`@A2uiBinding Rating.stars: the field is final, so the widget cannot
change it` (the class's name, also for a component given a `name:`).

More: [Bindings](https://farum-azula.org/components/spring-boot-starter-flutter-ai/bindings).

## Functions

**Why.** A surface often needs a value the model should not compute
itself: a price in the user's currency, a temperature in another unit, a
check of a field, the state of something only the device knows. A2UI
lets a surface call a **function** of its catalog from a property, a
check or an action: `{"@call": "lateFee", "args": {"days": 3}}` in a
text. The renderer runs it on the device, with no round trip to the
model. A function the app allows may also be called by the model
itself: it asks the renderer to run it (A2UI's `callRendererFunction`)
and reads the value in its next turn, which is how an agent on a server
asks the device for something.

The starter's catalog has A2UI's basic functions (`formatString`,
`formatNumber`, `required`, `email`...); an application adds its own,
each one an `A2uiFunction` over an `@Introspected` class of arguments,
as a component is one over an `@Introspected` class of data.

### Example: a late fee and the copies on a shelf

The arguments of each function are a class, so the model is told their
names, descriptions and constraints, and the function gets them typed
and checked:

```dart
// lib/library/library_arguments.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Introspected()
@JsonClassDescription('The late fee of a book returned late')
class LateFee {
  const LateFee({required this.days});

  @JsonPropertyDescription('How many days late the book is')
  @Min(0)
  @Max(365)
  final int days;
}

@Introspected()
@JsonClassDescription('How many copies of a book are on the shelf')
class TitleQuery {
  const TitleQuery({required this.title});

  @JsonPropertyDescription('The title of the book')
  @NotBlank()
  final String title;
}
```

Programmatic: each function is an `A2uiFunction` bean (or one in the
`functions:` of a catalog built in code). Its name is what the model
writes; the type of its value comes from the function's (`String` is
`string`):

```dart
// lib/library/library_functions.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'library_arguments.dart';

@Configuration()
class LibraryFunctions {
  // The renderer alone calls it, the default.
  @Bean()
  A2uiFunction<LateFee, String> lateFee() => A2uiFunction(
    'lateFee',
    (fee) => '€${(fee.days * 0.25).toStringAsFixed(2)}',
  );

  // The model may call it too.
  @Bean()
  A2uiFunction<TitleQuery, int> copiesOnShelf() => A2uiFunction(
    'copiesOnShelf',
    (query) => query.title == 'Dune' ? 3 : 0,
    allowedCallers: AllowedCallers.rendererOrAgent,
  );
}
```

Declarative: `@A2uiFunctionMapping()` on a public method of a bean. The
starter makes the same `A2uiFunction` of it: its name is the method's
(or `name:`), its arguments the method's one parameter, its value the
method's result, or its `Future`'s:

```dart
// lib/library/shelves.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'library_arguments.dart';

@Component()
class Shelves {
  final Map<String, int> copies = {'Dune': 3, 'Emma': 0};

  @A2uiFunctionMapping()
  String lateFee(LateFee fee) => '€${(fee.days * 0.25).toStringAsFixed(2)}';

  @A2uiFunctionMapping(allowedCallers: AllowedCallers.rendererOrAgent)
  Future<int> copiesOnShelf(TitleQuery query) async =>
      copies[query.title] ??
      (throw FormatException('No book is titled ${query.title}'));
}
```

The two forms make the same catalog; an application uses one of them per
function (two functions of one name fail at start). The methods are
added only to the starter's catalog, never to an `A2uiCatalog` bean of
the app's own: there, pass `A2uiFunction` beans to `functions:`.

What the model writes: a call in a component's property, its arguments
literals or bindings into the data model. The renderer draws the
function's value:

```json
{
  "version": "1.0",
  "createSurface": {
    "surfaceId": "loan",
    "catalogId": "library:a2ui/v1",
    "dataModel": {"loan": {"days": 3}},
    "components": [
      {
        "id": "root",
        "component": "BookEdition",
        "format": {
          "@call": "lateFee",
          "args": {"days": {"@path": "/loan/days"}}
        }
      }
    ]
  }
}
```

A call bound to the data model runs again when the data changes. In
Express the same property is `lateFee(days=$/loan/days)`.

And a call of the model's own, for a function it may call:

```json
{
  "version": "1.0",
  "callRendererFunction": {
    "functionCallId": "shelf-1",
    "callFunction": {
      "@call": "copiesOnShelf",
      "catalogId": "library:a2ui/v1",
      "args": {"title": "Dune"}
    }
  }
}
```

A conversation sends the renderer's answer back as the next user turn:
`{"rendererFunctionResponse": {"functionCallId": "shelf-1", "value": 3}}`
inside its `a2ui` messages.

### A2uiFunction

| Parameter | What it is |
|---|---|
| `name` | What the model writes: an A2UI identifier, unique in the catalog, none of the basic catalog's |
| `function` | Gets the arguments, read and checked; returns the value or a `Future` of it |
| `description:` | What the model is told the function does; the arguments' `@JsonClassDescription` by default |
| `returnType:` | The type of its value; inferred: `string`, `number`, `boolean`, `array` (a list or a set), `object` (a map or an `@Introspected` class), `validationResult` (a `ValidationResult`, for a check), `void` (`void`, `Null`), else `any` |
| `allowedCallers:` | `AllowedCallers.rendererOnly` (the default), `rendererOrAgent`, `agentOnly` |

`@A2uiFunctionMapping` takes the same `name:`, `description:`,
`returnType:` and `allowedCallers:`.

A value of an `@Introspected` class goes out as its JSON (written with
the catalog's `ObjectMapper`); a `String`, a number, a `bool`, a list, a
map and a `ValidationResult` as they are.

### The arguments are checked first

The arguments' schema is their class's, in A2UI's types as a
component's properties are: a `String` is a `DynamicString` (a literal,
a binding or another call), a number a `DynamicNumber`, and each
field's constraints are added to its description (`It must satisfy
{"minimum":0,"maximum":365}.`). Before the function runs, the catalog
reads the call's arguments into the class with its `ObjectMapper` and
checks its constraints with its `BeanValidator`. Arguments that cannot
be read, or break a constraint, fail the call and the function does not
run:

- a call from the model gets `INVALID_FUNCTION_CALL`
  (`Invalid arguments of copiesOnShelf: title must not be blank`);
- a call from a surface is an `EXPRESSION_ERROR` on the surface
  (`Invalid arguments of lateFee: days must be less than or equal to
  365`). The property gets no value, so a required field also reports
  `VALIDATION_FAILED` (`format must not be null`) and the component is
  not drawn. A conversation sends both to the model to correct.

Arguments that do not match the schema (a missing or wrongly typed one)
are refused by A2UI before the starter reads them, with A2UI's message:
`Invalid function arguments for 'copiesOnShelf': Required property
"title" is missing at path #root`. A conversation refuses such a call
of the model in its reply already, as an error turn.

### Who may call it

A function is the renderer's alone by default, as in A2UI: the model's
`callRendererFunction` of it is refused (`allowedCallers is
rendererOnly`), also when it is nested in the arguments of a function
the model may call: in a conversation as an error turn, for an agent
elsewhere with `INVALID_FUNCTION_CALL`. `rendererOrAgent` lets both
call it; `agentOnly` the model alone (a surface's call of it is
refused). The prompts follow: both formats list every function with its
arguments and description, and the Express rule for standalone calls
names only those the model may call.

### A function that fails

A failure of the function, thrown or of its `Future`, is reported to
`FlutterError.reportError` with its stack trace. The caller gets a
message alone, never a stack trace:

- an `A2uiError`'s or an `Exception`'s own text, without its type, its
  first line only (`No book is titled Unknown` for `Unknown`, a title
  `copies` does not have);
- for anything else (an `Error`, a bug), none of its text:
  `The function copiesOnShelf failed.`

The code is `EXECUTION_ERROR` for the model's call; on a surface the
message is an `EXPRESSION_ERROR`.

### What fails

At start, with a `StateError`: a name that is no A2UI identifier; two
functions of one name; a function named as one of the basic catalog's;
arguments that are no `@Introspected` class with a constructor; an
argument whose JSON name is no A2UI identifier.

At build time (`dart run build_runner build`, every error in one
report), for `@A2uiFunctionMapping`: on a method of a class that is no
bean, on a private or static method, a getter or a setter; a method
without exactly one required positional parameter; a parameter that is
no `@Introspected` class (or an abstract one, or nullable); a method
returning a `Stream`; a name that is no A2UI identifier, a function of
the basic catalog, or the name of another function of the module.

An application without any function has none of this: its catalog
document and its prompts declare no function of the app.

More: [Functions](https://farum-azula.org/components/spring-boot-starter-flutter-ai/functions).

## Validation and errors

**Why.** A model makes mistakes: a blank title, a temperature of 70 °C,
a card with one edition where two are needed, a number written as a
word. Drawn as they are, they show the user something broken; thrown as
exceptions, they lose the whole reply. Reported with a path to the
property, they are something the model can correct in its next reply.

### What is checked

Each app component's data is made from the surface's components and data
model, as the renderer makes it, and checked by the catalog's
`BeanValidator`. Data that breaks a constraint is not drawn (an empty
placeholder takes its place), and each violation goes to the surface as
`VALIDATION_FAILED` at the property.

Data that cannot be made into the class is no exception either: a
binding to `"nineteen"` for an `int`, a required value missing. The
component is an empty placeholder, and each property that failed goes
to the surface as `VALIDATION_FAILED` at `/components/<id>/<property>`.

An action's context is checked when the action runs, and a written
binding at each write. A2UI checks first: a block of the reply that does
not match the catalogs' schemas (a value of the wrong type, an unknown
component or property) is refused with A2UI's own error.

### Example

With the `BookCard` of [Components](#components-and-children), a card
with a single edition breaks `@Length(min: 2, max: 4)`. At the end of
the reply the conversation shows an error entry and sends the model an
error turn:

```text
VALIDATION_FAILED on "dune": editions length must be between 2 and 4
```

with the path `/components/root/editions`. The model answers with the
surface corrected under the same `surfaceId`, and the card is drawn.

Programmatic, the same check of a surface as it is built now, for a
processor of your own or a test:

```dart
// lib/library/surface_check.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Logs what the app's components on [surface] break now, such as
/// "/components/root/editions: editions length must be between 2 and 4".
void logViolations(
  A2uiCatalog catalog,
  SurfaceModel<ComponentImplementation> surface,
) {
  for (final error in catalog.validate(surface)) {
    debugPrint('${error.path}: ${error.message}');
  }
}
```

`validate` returns one `VALIDATION_FAILED` error per violation and per
property that cannot be read. A component whose children have not all
arrived is not checked, nor is one the surface's root does not reach.
The errors it returns are yours to report.

### The codes

| Code | From | When |
|---|---|---|
| `VALIDATION_FAILED` | the starter | A constraint a component's data breaks; data that cannot be read as its class; a refused `@A2uiBinding` value; a refused action context |
| `VALIDATION_FAILED` | A2UI | A block of the reply that does not match its schema |
| `INVALID_ACTION` | the starter, for A2UI | An action A2UI refused to send when tapped |
| `INTEGRITY_ERROR`, `EXPRESSION_ERROR`, `EXECUTION_ERROR`, `CATALOG_ERROR`, `STATE_ERROR` and others | A2UI | A2UI's own errors: a surface that exists already, an expression that fails, a catalog the renderer does not support |
| `UNKNOWN_ERROR` | the starter | A refusal of A2UI's state with no path to point at |

### Paths and messages

The paths and messages use the property names the model wrote (see
[Property names](#property-names)):

| What | Path | Message |
|---|---|---|
| A constraint broken | `/components/<id>/<property>` (nested properties joined with `/`) | `<property> <message>`: `title must not be blank` |
| A value that cannot be read | `/components/<id>/<property>` | `<property>: <reason>` |
| A required value missing | `/components/<id>/<property>` | `<property> must not be null` |
| The class's constructor failed | `/components/<id>` | `<Component>: <reason>` |
| An action's context broken | `/components/<id>/<field>/event/context/<property>` | `<property> <message>` |
| An action's context unreadable | `/components/<id>/<field>/event/context` | `<field> context: <reason>` |
| A binding refused | `/components/<id>/<property>` | `<property> <message>` |
| An action refused at the tap | none | `The action <Name> of '<id>' could not be sent: <reason>` |

### While a reply streams

A reply streams for seconds, and its surfaces are half written meanwhile:
a card before its editions, a title not yet complete. So what the
renderer meets on the reply's own surfaces waits for the reply's end.
Then the reply's surfaces are checked again, and only what still fails
is shown and sent: a card streamed before its editions is no error. A
block A2UI refused is shown and sent at the end, unless the same reply
deleted its surface afterwards. What another surface meets, such as a
value the user refused on an earlier surface, does not wait.

### What is sent, and when

After a complete reply, the errors still standing go to the model in
one error turn. Within one reply each error is sent once. An error the
user causes (a value refused as they change it, an action refused as
they tap it) is sent every time it happens. At most `maxErrorTurns`
error turns follow one another (see [The conversation](#the-conversation)).
A reply that was cut off sends nothing it met.

In the view, errors are `error` entries and what was sent is `sent`
entries: diagnostics shown in debug builds only (see [The view](#the-view)).

More: [Validation and errors](https://farum-azula.org/components/spring-boot-starter-flutter-ai/validation-and-errors).

## The conversation

**Why.** Generative UI needs more than one request. It needs a prompt
that describes the catalog, a parser that reads surfaces out of a
streamed reply, a renderer, and a loop that sends the model what the
user did and what it got wrong. `A2uiConversation` is that loop, on the
AI starter's `ChatClient`, so the client's advisors, options and retries
apply.

Each turn, the user's text and the history go to the client with the
catalog's prompt. The reply is read as it streams; its text and its
surfaces are added to `entries` as they come.

### Example

Declarative: a bean holds the conversation, made of the
`ChatClientBuilder` and `A2uiCatalog` beans, and disposes it with the
application.

```dart
// lib/library/librarian.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Component()
class Librarian {
  Librarian(ChatClientBuilder builder, A2uiCatalog catalog)
    : conversation = A2uiConversation(builder.build(), catalog);

  final A2uiConversation conversation;

  @PreDestroy()
  void close() => conversation.dispose();
}
```

Programmatic: a client and a conversation built in code, here with
options of the client and a few settings of the conversation.

```dart
// lib/library/library_conversation.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

A2uiConversation libraryConversation(ChatModel model, A2uiCatalog catalog) =>
    A2uiConversation(
      ChatClient.builder(model)
          .defaultOptions(const ChatOptions(temperature: 0.2))
          .build(),
      catalog,
      instructions:
          '${A2uiConversation.defaultInstructions}\n'
          'You are the assistant of a small town library.\n',
      capabilities: const ModelCapabilities(contextWindow: 8192),
      components: {'BookCard', 'BookEdition'},
      maxErrorTurns: 1,
    );
```

The conversation writes each request's system text itself: its
instructions, the catalog's prompt, then how the data model works (see
[Instructions](#instructions)). That text replaces the client's
`defaultSystem`, so put what the model must know into `instructions:`.
To add to the system text from outside the conversation, give the
client an advisor, as example/ai_chat's `SettingsAdvisor` does.

### The constructor

| Parameter | Default | Meaning |
|---|---|---|
| `chat` (positional) | required | The model's `ChatClient` |
| `catalog` (positional) | required | The components the model may use |
| `instructions` | `A2uiConversation.defaultInstructions` | How the model is told to answer, before the catalog's prompt |
| `format` | the catalog's `replyFormat`: JSON, or Express for a small window | The format the model writes surfaces in, an `A2uiReplyFormat` (see [Small models](#small-models)) |
| `capabilities` | none | A `contextWindow` under 32000 tokens makes the format Express |
| `components` | every component | The names of the components the model may use (see [Pruning](#pruning-the-components-the-model-may-use)) |
| `sessions`, `sessionId` | none: the history in memory | The Spring AI session that keeps the history (see [Sessions and history](#sessions-and-history)) |
| `maxErrorTurns` | `2` | The most error turns in a row sent back to the model |

`A2uiConversation.remote(reply, catalog, {conversationId, maxErrorTurns})`
is the same conversation with the model on a server: see
[A conversation with an agent on a server](#a-conversation-with-an-agent-on-a-server).

| Member | What |
|---|---|
| `send(text, {media})` | Queues a turn of the user's text, with media such as a photo |
| `entries` | What the conversation shows, in order |
| `busy` | Whether a turn is running or waiting |
| `cancel()` | Stops the turn running |
| `dispose()` | Cancels the turn running and lets the renderer go |
| `processor` | The renderer of the model's surfaces |

`A2uiConversation` is a `ChangeNotifier`. Listen to it to rebuild, or
show it in an `A2uiConversationView`, which listens by itself.

### A turn

`send(text)` adds the user's entry at once and queues the turn. Turns
run one at a time, and `busy` is `true` while one runs or waits.

The request's system text is the instructions, then the catalog's prompt
(that of its `replyFormat`): the components, their schemas, and the
format with its rules; then `A2uiAgent.dataModelInstructions`. The
history follows, then the user's message. The data model of the surfaces
that send it goes with that latest message only.

The reply streams. Its text goes into one model entry that grows as it
comes; each surface becomes a surface entry as soon as its first message
is read. An error shown meanwhile goes after the model's text, which
stays in one entry. At the end, the user's message and the reply are
kept in the history, the reply's surfaces are checked again, and what
still fails goes to the model as the next turn.

A model that sees images can be sent a photo with the text:

```dart
// lib/library/cover_question.dart
import 'dart:typed_data';

import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

Future<void> askAboutCover(A2uiConversation conversation, Uint8List photo) =>
    conversation.send('Which book is this?', media: [Media.jpeg(photo)]);
```

### Instructions

`A2uiConversation.defaultInstructions` tells the model to answer in a
sentence or two and to show forms, choices, lists and cards as surfaces
of the app's catalog. It asks for a new `surfaceId` for each new surface.
It explains that a user turn of JSON whose `a2ui` holds the renderer's
messages is an action or an error, and that an error is corrected under
the same `surfaceId`.

The data model is taught after the catalog's prompt, whatever the
instructions say, since neither format's prompt teaches it
(`A2uiAgent.dataModelInstructions`):
- `sendDataModel` true on a surface with inputs (`"sendDataModel": true`
  in JSON, `surface("id", sendDataModel=true)` in Express);
- each input bound to a path of the surface's data model;
- where the user's values come back: the turn's
  `metadata.a2uiRendererDataModel`, as A2UI's specification has the
  renderer send them.

Give your own with `instructions:`, and add to the defaults rather than
replace them. [Small models](#small-models) shows instructions with an
example.

### What goes back to the model

The conversation sends a turn of its own, a user message of JSON whose
`a2ui` holds the renderer's messages, with the surfaces' data model, for
an action no handler handled, for the errors of the model's reply and
those the user caused, and for a function call of the renderer. Each
such turn adds a `sent` entry (`action SendRating`,
`error VALIDATION_FAILED`). In the history it is kept without the data
model.

### Error turns

An error turn sends the model the errors met, so that it corrects its
surfaces. `maxErrorTurns` (2 by default) bounds how many follow one
another: a model that cannot get a surface right is not asked forever.
Past the limit, errors are still shown as error entries, and not sent.
The count starts again when the user sends a text, when an action or a
function call goes to the model, and when the user causes a refusal.

A model corrects a surface under the same `surfaceId`, with
`updateComponents` or by sending the whole surface again. A surface sent
again whole replaces the old one, so a correction never ends in A2UI's
`Surface <id> already exists`.

### cancel() and dispose()

`cancel()` stops the turn running, for a stop button. Its request is
cancelled; the model's text so far stays in its entry and in the
history (the session's too); its surfaces stay as drawn. Nothing the
reply met is shown or sent. The surfaces it named are unfinished: they
report nothing more (not A2UI's own errors either, nor a component of
them first built later, off screen until then) until a complete reply
names them again. The turns queued behind it run, and an error the user
causes (a value refused as they change it, an action refused as they
tap it), on any surface, meanwhile or later, is still sent.

```dart
// lib/library/stop_button.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Stops the model's reply; disabled while no turn runs.
class StopButton extends StatelessWidget {
  const StopButton(this.conversation, {super.key});

  final A2uiConversation conversation;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: conversation,
    builder: (context, _) => IconButton(
      tooltip: 'Stop',
      icon: const Icon(Icons.stop),
      onPressed: conversation.busy ? conversation.cancel : null,
    ),
  );
}
```

`dispose()` cancels the turn running the same way, so its text so far
reaches the session, drops the queued turns, and lets the renderer and
its surfaces go. A second call does nothing. A conversation held by a
bean is disposed in a `@PreDestroy` method, as `Librarian` does.

### When something fails

A request that fails (the model's server unreachable, a bad key) shows
a failure entry, `The request failed: <error>`, in every build. An empty
reply shows `The model gave no reply.` and keeps nothing in the history.
A reply cut off, by `cancel()` or by a request that failed half way,
keeps what came, shows and sends nothing it met, and sends no error turn
of its own. Any other failure of a turn (the session could not be read)
shows `The turn failed: <error>`.

### Entries

`entries` is a list of `A2uiEntry`: its `kind`, its `text` (the model's
grows as it streams), or its `surface`.

| `A2uiEntryKind` | What | Shown by the view |
|---|---|---|
| `user` | The user's text | always |
| `model` | The model's text | always |
| `surface` | A surface the model made (`entry.surface`) | always |
| `sent` | What went to the model: an action (`action SendRating`), an error (`error VALIDATION_FAILED`), a surface's call of a function (`function lookupPrice`) | in debug builds |
| `error` | An error met in the model's reply, sent to it to correct; or the details of a handler's failure | in debug builds |
| `failure` | What failed: the request, an empty reply, the session, an action handler | always |

More: [The conversation](https://farum-azula.org/components/spring-boot-starter-flutter-ai/conversation).

## The view

**Why.** A conversation changes many times a second while a reply
streams: the text grows, a surface comes, an error is shown.
`A2uiConversationView` listens to it, keeps each surface's state across
those rebuilds, and keeps the newest entry in sight without taking the
list away from a user who scrolled up to read. It knows no design
library: you draw the texts.

### Example

Declarative, in a Spring widget whose bean holds the conversation, with
the texts drawn as Material bubbles and a field that is disabled while a
turn runs:

```dart
// lib/library/library_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'librarian.dart';

class LibraryScreen extends SpringStatelessWidget<(Librarian,)> {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final (librarian,) = beans;
    final conversation = librarian.conversation;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: A2uiConversationView(
              conversation,
              padding: const EdgeInsets.all(16),
              textBuilder: (context, entry) => Align(
                alignment: entry.kind == A2uiEntryKind.user
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Card(
                  color: entry.kind == A2uiEntryKind.failure
                      ? Theme.of(context).colorScheme.errorContainer
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(entry.text),
                  ),
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: conversation,
            builder: (context, _) => TextField(
              enabled: !conversation.busy,
              onSubmitted: conversation.send,
            ),
          ),
        ],
      ),
    );
  }
}
```

Programmatic, without the view: the conversation is a `ChangeNotifier`
with a list of entries, so any widget can show it.

```dart
// lib/library/plain_conversation_list.dart
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

class PlainConversationList extends StatelessWidget {
  const PlainConversationList(this.conversation, {super.key});

  final A2uiConversation conversation;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: conversation,
    builder: (context, _) => ListView(
      children: [
        for (final entry in conversation.entries)
          if (entry.surface case final surface?)
            A2uiSurface(key: ObjectKey(surface), surface: surface)
          else if (entry.kind != A2uiEntryKind.sent &&
              entry.kind != A2uiEntryKind.error)
            Text(entry.text),
      ],
    ),
  );
}
```

### The parameters

| Parameter | Default | Meaning |
|---|---|---|
| `conversation` (positional) | required | What it shows |
| `textBuilder` | `A2uiConversationView.defaultText`: a plain `Text`, the user's at the end of the line | Draws a text entry: `Widget Function(BuildContext context, A2uiEntry entry)` |
| `padding` | `EdgeInsets.all(8)` | Around the entries |
| `showDiagnostics` | `kDebugMode` | Whether the `sent` and `error` entries are shown |

### What it shows

Each surface is an `A2uiSurface` keyed by its surface model, so it keeps
its state (a text field's text, a scroll) while the list around it
changes. The user's and the model's texts go through `textBuilder`.

Failures are always shown: a failure entry is the user's to know, in
every build (the model's server unreachable, a bad key, no reply, the
session not saved, an action that failed).

Diagnostics are shown in debug builds only: what was sent to the model
(`sent`) and the errors it was asked to correct (`error`) are for
whoever builds the app. `showDiagnostics: true` shows them always,
`false` never.

### Following the newest entry

As entries come and the model's text grows, the view scrolls to the
end. Once the user scrolls up, it stops, so the text that comes no
longer moves what they are reading. It follows again when they scroll
back to the end, or when they send a text.

More: [The view](https://farum-azula.org/components/spring-boot-starter-flutter-ai/view).

## Sessions and history

**Why.** Without a session, the history lives in memory, as long as the
conversation object: a new conversation, or a restart of the app, starts
from nothing. With a Spring AI session the history is kept by a
`SessionService`, so a conversation made later on the same session goes
on where the last one stopped.

### Example

Declarative: the AI starter makes the `SessionService` bean when
`spring.ai.session.enabled` is `true` and the app has one
`SessionRepository` bean.

```yaml
# lib/resources/application.yml
spring:
  ai:
    session:
      enabled: true
```

```dart
// lib/library/reader_conversations.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Configuration()
class SessionConfiguration {
  // In memory, until the app closes. JdbcSessionRepository keeps the
  // sessions in a database instead.
  @Bean()
  SessionRepository sessionRepository() => InMemorySessionRepository();
}

@Component()
class ReaderConversations {
  ReaderConversations(this._builder, this._catalog, this._sessions);

  final ChatClientBuilder _builder;
  final A2uiCatalog _catalog;
  final SessionService _sessions;

  /// The reader's conversation: a new session the first time, the same
  /// one after. The caller disposes it.
  Future<A2uiConversation> open(String readerId) async {
    final id = 'library-$readerId';
    await _sessions.findOrCreate(CreateSessionRequest(id: id));
    return A2uiConversation(
      _builder.build(),
      _catalog,
      sessions: _sessions,
      sessionId: id,
    );
  }
}
```

Programmatic: any `SessionService`.

```dart
// lib/library/session_conversation.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

Future<A2uiConversation> sessionConversation(
  ChatClient chat,
  A2uiCatalog catalog,
) async {
  final sessions = DefaultSessionService(InMemorySessionRepository());
  await sessions.create(CreateSessionRequest(id: 'library-1'));
  return A2uiConversation(
    chat,
    catalog,
    sessions: sessions,
    sessionId: 'library-1',
  );
}
```

| Property | Default | Meaning |
|---|---|---|
| `spring.ai.session.enabled` | `false` | Puts the sessions' module into the build and makes the `SessionService` bean |
| `spring.ai.session.time-to-live` | 60 days | How long a session lives unless its request says |

### How the history and the session stay the same

The session must exist when the first turn runs. Its messages are read
before the first turn, and read again on the next turn after a read that
failed.

A turn is kept once the model replied: the user's message and the reply
together. An empty reply keeps neither; a reply cut off is kept as far
as it came.

The two messages go to the session in one `SessionService.appendEvents`
call, at the log's version. When another writer appended meanwhile, the
append is made again at the new version, three tries at most. Only then
are they kept in memory. So when the session does not save them, neither
is kept, and the next prompt never has a user message without its reply.
A failure entry says
`The reply is shown, but the session did not save it, so the model will not see it again: <error>`.

The surfaces' data model goes with the latest user message only, so the
history does not grow with it.

More: [The conversation](https://farum-azula.org/components/spring-boot-starter-flutter-ai/conversation).

## The tokens a conversation spent

**Why.** A provider bills by tokens, and every turn sends the catalog's
prompt and the history again, so the count of input tokens grows with
each turn (the catalog's prompt alone is about 4k tokens for the example
app's four components, the basic catalog left out). The AI starter
counts the tokens of every model call into the application's
`AiMeterRegistry` bean, when there is one
(see the AI starter's
[Observations](https://farum-azula.org/components/spring-boot-starter-ai/observations)).
Make that bean a state bean of the Flutter starter, and a Spring widget
shows the counts as they grow.

What is counted, and when:

- Every model call of the application, as its reply ends: each turn the
  user sends, each turn the conversation sends on its own (an action, an
  error turn), each round of tools, and any other call of the app (an
  embedding of a RAG advisor too: its `gen_ai.operation.name` tag is
  `embedding`, a turn's is `chat`).
- The counts change when a reply ends, not while it streams: the
  providers tell the usage at the end of the stream (Ollama in its last
  line, so a local model's counts are real too). An on-device
  `LocalChatModel` adapter is counted the same way, from the `Usage` its
  last response carries.
- A reply cut off (`cancel()`, a request that failed) has no usage, and
  is not counted.
- The meter has no tag of the conversation: in an app whose only model
  calls are the conversation's, the counts are the conversation's.
  `reset()` below starts again at zero, for a new conversation.

### Example

Declarative: the counter is a `@ChangeNotifierComponent` that implements
`AiMeterRegistry`. The starter's meter handler calls `increment` on the
bean the container hands out, its proxy, which notifies after it; a
`SpringStatelessWidget` whose `build` reads the getters rebuilds then.

```dart
// lib/library/conversation_tokens.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The tokens the models spent since the last reset.
@ChangeNotifierComponent()
class ConversationTokens implements AiMeterRegistry {
  int _input = 0;
  int _output = 0;
  int _total = 0;

  /// The tokens the models read: the prompts, cached ones included.
  int get input => _input;

  /// The tokens the models wrote, reasoning included.
  int get output => _output;

  /// Both, as the providers count them.
  int get total => _total;

  @override
  void increment(
    String name,
    num amount, {
    required Map<String, String> tags,
    String? description,
  }) {
    if (name != 'gen_ai.client.token.usage') {
      return;
    }
    switch (tags['gen_ai.token.type']) {
      case 'input':
        _input += amount.toInt();
      case 'output':
        _output += amount.toInt();
      case 'total':
        _total += amount.toInt();
    }
  }

  /// Starts again at zero, for a new conversation.
  void reset() {
    _input = 0;
    _output = 0;
    _total = 0;
  }
}
```

```dart
// lib/library/token_bar.dart
import 'package:library_app/library/conversation_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The tokens spent, and a button that starts again at zero.
class TokenBar extends SpringStatelessWidget<(ConversationTokens,)> {
  const TokenBar({super.key});

  @override
  Widget build(BuildContext context) {
    final (tokens,) = beans;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${tokens.input} in · ${tokens.output} out · '
          '${tokens.total} tokens',
        ),
        IconButton(
          tooltip: 'Reset',
          icon: const Icon(Icons.restart_alt),
          onPressed: tokens.reset,
        ),
      ],
    );
  }
}
```

The bar goes anywhere under the application, here in the app bar of a
page that shows the `Librarian`'s conversation of
[The conversation](#the-conversation):

```dart
// lib/library/library_page.dart
import 'package:library_app/library/librarian.dart';
import 'package:library_app/library/token_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The conversation, with the tokens it spent in the app bar.
class LibraryPage extends SpringStatelessWidget<(Librarian,)> {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (librarian,) = beans;
    return Scaffold(
      appBar: AppBar(title: const Text('Library'), actions: const [TokenBar()]),
      body: Column(
        children: [
          Expanded(child: A2uiConversationView(librarian.conversation)),
          TextField(onSubmitted: librarian.conversation.send),
        ],
      ),
    );
  }
}
```

A count rebuilds the bar only: the page does not list the counter. With
the `ConversationTokens` bean in the app, the AI starter makes its
`chatModelMeterObservationHandler`, and the models of `spring.ai.*`
report to it.

Programmatic: a `ChangeNotifier` of your own, and a model made in code
whose own registry counts into it. The page makes the model from the AI
starter's Ollama beans (`spring.ai.model.chat: ollama`, as in the
[Quick start](#quick-start)) and shows the counts with a
`ListenableBuilder`:

```dart
// lib/library/token_count.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The same counts in a ChangeNotifier of its own, made in code.
class TokenCount extends ChangeNotifier implements AiMeterRegistry {
  int input = 0, output = 0, total = 0;

  @override
  void increment(
    String name,
    num amount, {
    required Map<String, String> tags,
    String? description,
  }) {
    if (name != 'gen_ai.client.token.usage') {
      return;
    }
    switch (tags['gen_ai.token.type']) {
      case 'input':
        input += amount.toInt();
      case 'output':
        output += amount.toInt();
      case 'total':
        total += amount.toInt();
    }
    notifyListeners();
  }

  void reset() {
    input = output = total = 0;
    notifyListeners();
  }
}
```

```dart
// lib/library/counted_library_page.dart
import 'package:library_app/library/token_count.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The beans of [CountedLibraryPage].
typedef CountedLibraryPageBeans = (
  OllamaApi,
  OllamaProperties,
  ObjectMapper,
  A2uiCatalog,
);

/// A page that makes its own model, conversation and counter.
class CountedLibraryPage extends SpringStatefulWidget<CountedLibraryPageBeans> {
  const CountedLibraryPage({super.key});

  @override
  State<CountedLibraryPage> createState() => _CountedLibraryPageState();
}

class _CountedLibraryPageState
    extends SpringState<CountedLibraryPage, CountedLibraryPageBeans> {
  final tokens = TokenCount();
  late final A2uiConversation conversation;

  @override
  void initState() {
    super.initState();
    final (
      api,
      properties,
      mapper,
      catalog,
    ) = beans;
    // The model's own registry: its calls are counted into tokens.
    final model = OllamaChatModel(
      api,
      properties.chat.toOptions(),
      mapper,
      observationRegistry: ObservationRegistry(
        handlers: [ChatModelMeterObservationHandler(tokens)],
      ),
    );
    conversation = A2uiConversation(ChatClient.create(model), catalog);
  }

  @override
  void dispose() {
    conversation.dispose();
    tokens.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: ListenableBuilder(
        listenable: tokens,
        builder: (context, _) => Text(
          '${tokens.input} in · ${tokens.output} out · '
          '${tokens.total} tokens',
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Reset',
          icon: const Icon(Icons.restart_alt),
          onPressed: tokens.reset,
        ),
      ],
    ),
    body: Column(
      children: [
        Expanded(child: A2uiConversationView(conversation)),
        TextField(onSubmitted: conversation.send),
      ],
    ),
  );
}
```

The model's own registry sees this page's model only: the application's
`AiMeterRegistry` bean, if any, does not count its calls, and this
counter counts no other model's.

### Tests

`MockChatModel` is observed like a provider's model (as a
`LocalChatModel` adapter is): replacing the `ChatModel` bean, it reports
to the application's `ObservationRegistry`, where the starter's meter
handler counts into the `ConversationTokens` bean.
`respondStream(chunks, usage:)` scripts a streamed reply with its usage
on the last response, as a provider's stream ends. A widget test checks
the numbers on screen, with the `Librarian` of
[The conversation](#the-conversation):

```dart
// test/token_bar_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:library_app/library/librarian.dart';
import 'package:library_app/library/token_bar.dart';
import 'package:library_app/spring_gen/main.spring.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

void main() {
  final model = MockChatModel();
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<ChatModel>(model)], // in place of the provider's
  );

  setUp(() {
    app.markDirty(); // fresh beans for every test: the counts at zero
    model.reset();
  });

  testWidgets('the tokens of each reply on screen, and a reset', (
    tester,
  ) async {
    final conversation = app.getBean<Librarian>().conversation;
    await tester.pumpWidget(
      SpringScope(
        applicationContext: app.context,
        child: const MaterialApp(home: Scaffold(body: TokenBar())),
      ),
    );
    expect(find.text('0 in · 0 out · 0 tokens'), findsOneWidget);

    model.respondStream(
      ['Dune, ', 'by Frank Herbert.'],
      usage: const Usage(promptTokens: 1200, completionTokens: 80),
    );
    await tester.runAsync(() => conversation.send('A book for the rain?'));
    await tester.pump();
    expect(find.text('1200 in · 80 out · 1280 tokens'), findsOneWidget);

    await tester.runAsync(() => conversation.send('And another?'));
    await tester.pump();
    expect(find.text('2400 in · 160 out · 2560 tokens'), findsOneWidget);

    await tester.tap(find.byTooltip('Reset'));
    await tester.pump();
    expect(find.text('0 in · 0 out · 0 tokens'), findsOneWidget);
  });
}
```

`send` completes when the turn has ended, so the counts are in once it
does; the second reply is the script's last answer, repeated.

A widget test has no class form, but the counter does. As a
`@SpringBootTest` class, the generator writing its runner into
`test/spring_gen/`:

```dart
// test/conversation_tokens_class_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:library_app/library/conversation_tokens.dart';
import 'package:library_app/library/librarian.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import 'spring_gen/conversation_tokens_class.test.spring.dart';

@SpringBootTest()
class ConversationTokensTest {
  @TestBean(type: ChatModel) // in place of the provider's
  final model = MockChatModel();

  @Autowired()
  late Librarian librarian;

  @Autowired()
  late ConversationTokens tokens;

  @BeforeEach()
  void reset() {
    model.reset();
    tokens.reset();
  }

  @Test()
  Future<void> countsEachStreamedReply() async {
    model.respondStream(
      ['Dune, ', 'by Frank Herbert.'],
      usage: const Usage(promptTokens: 1200, completionTokens: 80),
    );
    await librarian.conversation.send('A book for the rain?');
    expect((tokens.input, tokens.output, tokens.total), (1200, 80, 1280));
  }
}

void main() {
  // No testWidgets in the file: set up Flutter's binding for the beans.
  TestWidgetsFlutterBinding.ensureInitialized();
  runSpringTests();
}
```

More: [The tokens a conversation spent](https://farum-azula.org/components/spring-boot-starter-flutter-ai/conversation#the-tokens-a-conversation-spent).

## Small models

**Why.** The catalog's prompt is long: about 4k tokens for four
components with the basic catalog left out. A small local model has a
small context window, follows long grammars poorly, and picks badly
among many components. Three things help: a compact format, a pruned
catalog, and an example in the instructions.

### Formats: JSON and Express

A model writes its surfaces in one of A2UI's two formats, inside its
reply. **JSON** is the default (`A2uiAgent.defaultFormat`, which also
shows the `text` and `label` values as they stream):

```a2ui
Here is a book for a rainy evening.
<a2ui-json>
[
  {
    "version": "1.0",
    "createSurface": {
      "surfaceId": "dune",
      "catalogId": "library:a2ui/v1",
      "components": [
        {
          "id": "root",
          "component": "BookCard",
          "title": "Dune",
          "author": "Frank Herbert",
          "editions": ["e1", "e2"]
        },
        {
          "id": "e1",
          "component": "BookEdition",
          "format": "Hardcover"
        },
        {
          "id": "e2",
          "component": "BookEdition",
          "format": "Paperback"
        }
      ]
    }
  }
]
</a2ui-json>
```

**Express** is A2UI's compact format, which takes fewer tokens to
describe and to answer in. One statement per line; children may be
written in place, actions as `Event("ReserveEdition")`, and bindings as
`$/stars`:

```text
Here is a book for a rainy evening.
<a2ui>
surface("dune")
root = BookCard(title="Dune", author="Frank Herbert", editions=[BookEdition(format="Hardcover", onReserve=Event("ReserveEdition")), BookEdition(format="Paperback", onReserve=Event("ReserveEdition"))])
surface("rate-dune", sendDataModel=true)
$/stars = 0
root = Rating(label="Dune", stars=$/stars, onSend=Event("SendRating"))
</a2ui>
```

The conversation chooses Express when its `capabilities` give a
`contextWindow` under `A2uiConversation.smallWindow` (32000 tokens), and
JSON otherwise. `format:` chooses one whatever the window:

```dart
// lib/library/formats.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Express, because the window is under 32k tokens.
A2uiConversation byWindow(ChatClient chat, A2uiCatalog catalog) =>
    A2uiConversation(
      chat,
      catalog,
      capabilities: const ModelCapabilities(contextWindow: 8192),
    );

/// Express, chosen outright.
A2uiConversation express(ChatClient chat, A2uiCatalog catalog) =>
    A2uiConversation(
      chat,
      catalog,
      format: const A2uiAgentReplyFormat(ExpressFormatFactory()),
    );
```

For every conversation of the application, the format is a bean, which
replaces the starter's `a2uiReplyFormat`:

```dart
// lib/library/express_configuration.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@Configuration()
class ExpressConfiguration {
  @Bean()
  A2uiReplyFormat expressFormat() =>
      const A2uiAgentReplyFormat(ExpressFormatFactory());
}
```

A notation of your own is given the same way: a subclass of
`InferenceFormatFactory`, which makes the format's prompt and its parser
(`InferenceFormat`, `PromptGenerator` and `Parser` of
[`a2ui_agent`](https://pub.dev/packages/a2ui_agent), which the app then
lists itself), in `A2uiAgentReplyFormat(MyFormatFactory())`. The starter
still checks each reply against the catalog. Implement `A2uiReplyFormat`
itself only to do without A2UI's agent package.

The conversation does not ask the model for its window: you pass it. On
Ollama the window is `spring.ai.ollama.chat.num-ctx`. Pass it on with
`@Value`, as the [Quick start](#quick-start) does, or read it from the
model's options:

```dart
// lib/library/capabilities.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The window of spring.ai.ollama.chat.num-ctx, or null for another
/// provider (which keeps the JSON format).
ModelCapabilities? capabilitiesOf(ChatModel model) =>
    switch (model.defaultOptions) {
      OllamaChatOptions(:final numCtx?) => ModelCapabilities(
        contextWindow: numCtx,
      ),
      _ => null,
    };
```

### Fewer components

`components:` keeps the prompt to the components the model may use (see
[Pruning](#pruning-the-components-the-model-may-use)). With only the
app's own components named, the whole basic catalog is left out.

### An example in the instructions

A small model follows an example better than a grammar. Add one per
component to the default instructions, in the format the conversation
uses:

```dart
// lib/library/library_instructions.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

const libraryInstructions =
    '''
${A2uiConversation.defaultInstructions}
- The root of each surface is a BookCard. Never use Column, Row or Text.
- Answer with one short sentence, then the surface. An example:

The user writes: Recommend a book about whales.
You answer:
Here is a book for you.
<a2ui>
surface("book-whales")
root = BookCard(title="Moby-Dick", author="Herman Melville", editions=[BookEdition(format="Paperback", onReserve=Event("ReserveEdition")), BookEdition(format="E-book", onReserve=Event("ReserveEdition"))])
</a2ui>
''';
```

Pass it as `instructions: libraryInstructions`. With `qwen3:1.7b`, the
example app's instructions of this kind gave a `BookCard` with no error
in six runs of six.

More: [The conversation](https://farum-azula.org/components/spring-boot-starter-flutter-ai/conversation),
[The catalog](https://farum-azula.org/components/spring-boot-starter-flutter-ai/catalog).

## Media

**Why (a security control).** A2UI's basic `Image`, `Video` and
`AudioPlayer` load their URL as soon as they are drawn, with no tap. The
model writes that URL. A model, or a prompt injected into what it read
(a web page, a document, a tool's result), could write
`https://tracker.example/p.png?q=<what the conversation holds>`, and
drawing it would send that text to that server without the user doing
anything. So the media components are off until you list the origins
they may load.

Off means three things. The conversation leaves them out of the model's
prompt and refuses them in its replies. And the renderer draws an empty
placeholder for any URL, also for a surface rendered without a
conversation (by [an agent elsewhere](#an-agent-elsewhere)).

### Allowing origins

Declarative, a property:

```yaml
# lib/resources/application.yml
spring:
  ai:
    a2ui:
      media:
        allowed-origins:
          - https://covers.example.org
          - https://media.example.org:8443
```

Programmatic, a catalog you build:

```dart
// lib/library/media_catalog.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

A2uiCatalog mediaCatalog(
  List<A2uiComponent<Object>> components,
  ObjectMapper mapper,
) => A2uiCatalog(
  components,
  mapper,
  allowedMediaOrigins: ['https://covers.example.org'],
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);
```

| Property | Default | Meaning |
|---|---|---|
| `spring.ai.a2ui.media.allowed-origins` | empty: no media | The origins (`https://host` or `https://host:port`) whose URLs the media components load |

With an origin allowed, the media components are in the model's prompt,
and each draws its URL only when the URL's origin is one of those
listed: `https`, the same host and the same port. With
`https://covers.example.org` allowed:

| URL | Drawn |
|---|---|
| `https://covers.example.org/dune.png` | yes |
| `https://covers.example.org:8443/dune.png` | no: another port |
| `http://covers.example.org/dune.png` | no: not https |
| `https://tracker.example/p.png?q=secret` | no: another host |

A `Video` is drawn only when its `url` and its `posterUrl` both are of
allowed origins.

`Video` and `AudioPlayer` play on Android, iOS, macOS and the web
(compiled to JavaScript or to WebAssembly), where the `video_player`
plugin has a player. On Windows and Linux they draw their fallback, the
sign of a media that cannot be played, and the rest of the surface as
anywhere; a package that registers a `video_player` implementation for
those platforms makes them play there too. `Image` is drawn everywhere.

### What fails at start

An origin is `https://host` or `https://host:port`, nothing more (a
trailing `/` is allowed). Another scheme, a path, user information, a
query or a fragment fails the start with an `ArgumentError` that names
`allowedMediaOrigins (spring.ai.a2ui.media.allowed-origins)` and says
`is not an https origin (https://host or https://host:port)`.

### Redirects and uploads

The media players follow redirects (Flutter's `NetworkImage`,
`video_player`). An origin you allow must have no open redirect: a URL
of it that redirects anywhere would load any server's URL, with what the
URL holds. And it must serve no content its users upload, since the
model could show anything an attacker put there. Allow the origin of a
server you control, such as your own image service, not a public file
host.

This list is apart from the HTTP clients' allowed addresses
(`spring.http.clients.allowed-addresses`): the media players load with
Flutter's own image and video code, and neither list opens anything for
the other.

More: [Media](https://farum-azula.org/components/spring-boot-starter-flutter-ai/media).

## An agent elsewhere

**Why.** The model may be prompted by a server, an **agent**, rather
than by the app: a server can hold the provider's key, tools and data
the app must not have. The surfaces still have to be drawn with the
app's components and checked against their classes, and the agent still
has to hear about actions and errors.

With an agent of the AI starter (`A2uiAgent`, see its
[A2UI](../spring_boot_starter_ai/README.md#a2ui)), the app keeps its
conversation and its view: `A2uiConversation.remote` talks to the agent
instead of a model. With any other agent, two things connect the app to
it: the catalog's **document**, which the agent reads, and the catalog's
**processor**, whose `outbound` the app sends to the agent.

### A conversation with an agent on a server

The server has the `a2uiAgent` bean behind a controller of its own (the
AI starter's [A2UI](../spring_boot_starter_ai/README.md#a2ui)),
and the same components, as `A2uiComponentSchema` beans without widgets
or as the app's. The app turns on the AI starter's client of the agent,
`A2uiAgentClient`, an HTTP service of the group `a2ui`:

```yaml
# lib/resources/application.yml
spring:
  application:
    name: library            # the same catalog id as the server's
  ai:
    a2ui:
      remote-agent:
        enabled: true        # the client's build switch
  http:
    serviceclient:
      a2ui:
        base-url: https://library.example.org/assistant
```

```dart
// lib/library/remote_assistant.dart
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

// Declarative: the conversation of the A2uiAgentClient and A2uiCatalog
// beans, shown in an A2uiConversationView as before.
@Component()
class RemoteAssistant {
  RemoteAssistant(A2uiAgentClient client, A2uiCatalog catalog)
    : conversation = A2uiConversation.remote(client.reply, catalog);

  final A2uiConversation conversation;

  @PreDestroy()
  void close() => conversation.dispose();
}

// Programmatic: any function that answers a turn with the agent's events,
// here an agent in the same process.
A2uiConversation localConversation(A2uiAgent agent, A2uiCatalog catalog) =>
    A2uiConversation.remote(agent.reply, catalog);
```

| Parameter | Default | Meaning |
|---|---|---|
| `reply` (positional) | required | The agent's reply to one turn: `client.reply` or `agent.reply` |
| `catalog` (positional) | required | The components the app draws |
| `conversationId` | none: a new conversation | The id of a conversation the agent issued before, to continue it |
| `maxErrorTurns` | `2` | The most turns in a row that send the agent the errors the user caused |

The agent issues the conversation's id: the first turn goes without
one, the agent's reply starts with the id of the new conversation
(`conversationId` keeps it), and each next turn sends it. The agent
continues only a conversation it issued, of the same user; one it no
longer knows (a restart without sessions, one evicted) is a failure
entry, and the next turn starts a new conversation.

Each turn posts the user's text, or the renderer's messages, with the
data model of the surfaces created with `sendDataModel` and the
renderer's capabilities: the ids of the catalogs it draws
(`supportedCatalogIds`), so the server refuses a catalog it does not
know. The model's text, its surfaces and the diagnostics arrive as the
agent's events and become the same entries as in a local conversation.

The server validates the model's surfaces and corrects them with the
model, so the app does not send it again the constraint violations of
the model's surfaces. It sends the errors the user caused (a value
written that breaks a constraint), the other errors its renderer meets,
the actions no handler took and the function calls. An
action with a handler is still handled in the app. `chat`, `sessions`
and `instructions` are the server's: `chat` throws a `StateError` on a
remote conversation, and media cannot be sent with a turn.

### The catalog's document

`catalog.document()` is A2UI's catalog document of the app's components:
the catalog's id and each component's schema. Write it from a test of
the application, so that it changes with the components, and give the
file to the agent. A component's name and its properties are A2UI
identifiers (or the catalog would have failed at start), so the document
always reads back with A2UI's `Catalog.fromJson`. The test is in both
forms in [Testing](#testing).

### The processor

`catalog.processor()` is a renderer of the app's catalogs, A2UI's
`MessageProcessor`:

| Parameter | Gets |
|---|---|
| `outbound` | Every message for the agent (a `RendererToAgentMessage`): each action no handler handled, as an `ActionMessage`; each error a surface meets, once, as an `ErrorMessage`; the renderer's function calls, and its answers to the agent's `callRendererFunction` |
| `unhandled` | The actions no handler handled |
| `handlerFailed` | An action whose handler failed, with the error |

The errors that reach `outbound` are a block the renderer refused, a
constraint a component's data breaks, data that cannot be read as its
class, a value or an action's context refused, `INVALID_ACTION`, and an
A2UI expression that failed. There is no conversation in between:
nothing waits for the end of a reply, and nothing limits how many error
messages follow one another.

### Example

A screen that renders an agent's surfaces received over a WebSocket
(`dart:io`, so not on the web), with the `a2uiCatalog` bean:

```dart
// lib/library/remote_library_page.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

class RemoteLibraryPage extends SpringStatefulWidget<(A2uiCatalog,)> {
  const RemoteLibraryPage({super.key});

  @override
  State<RemoteLibraryPage> createState() => _RemoteLibraryPageState();
}

class _RemoteLibraryPageState
    extends SpringState<RemoteLibraryPage, (A2uiCatalog,)> {
  late final MessageProcessor<ComponentImplementation> processor;
  final surfaces = <SurfaceModel<ComponentImplementation>>[];
  WebSocket? socket;

  @override
  void initState() {
    super.initState();
    final (catalog,) = beans;
    processor = catalog.processor(
      // Actions no handler took, errors, function calls: to the agent.
      outbound: (message) => socket?.add(jsonEncode(message.toJson())),
    );
    processor.model.onSurfaceCreated.subscribe(
      (surface) => setState(() => surfaces.add(surface)),
    );
    processor.model.onSurfaceDeleted.subscribe(
      (id) => setState(() => surfaces.removeWhere((s) => s.id == id)),
    );
    unawaited(connect());
  }

  Future<void> connect() async {
    final connected = await WebSocket.connect('wss://agent.example.org/a2ui');
    socket = connected;
    connected.listen((data) => receive('$data'));
  }

  // The agent's A2UI messages, as JSON text.
  void receive(String text) {
    try {
      processor.processMessages(jsonDecode(text));
    } on A2uiError {
      // A refused block went to outbound as an ErrorMessage already.
    }
  }

  @override
  void dispose() {
    unawaited(socket?.close());
    processor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      for (final surface in surfaces)
        A2uiSurface(key: ObjectKey(surface), surface: surface),
    ],
  );
}
```

Programmatic: the same page with a catalog built in code (the
`libraryCatalog()` of [Components](#components-and-children)) instead of
the `A2uiCatalog` bean; its processor is made the same way.

The media rule holds here too: the media components draw nothing unless
the URL's origin is allowed, so tell the agent the same. An action with
a handler is handled in the app and never reaches the agent. To send the
agent the data model of the surfaces that asked for it
(`sendDataModel: true`), read it with A2UI's
`processor.getRendererDataModel()`.

More: [An agent elsewhere](https://farum-azula.org/components/spring-boot-starter-flutter-ai/remote-agent).

## Keys

**Why.** A provider's API key compiled into an app, or written into its
configuration, belongs to anyone who has the app: it can be read out of
the binary or the traffic, and it is billed to you. The AI starter warns
of each key it finds set in a Flutter build, once at start. For a public
app, keep the key on a server.

The server holds the key behind an OpenAI-compatible endpoint, and the
app's `spring.ai.openai.base-url` points at it, with no key:

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: openai
    openai:
      base-url: https://ai.library.example/v1
      chat:
        model: library-assistant    # a name the server maps to a model
```

The server knows who calls from the user's own token, sent where a key
would go. An `ApiKey` bean named `openAiApiKey` gives it, read again on
each request:

```dart
// lib/assistant_key.dart
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The signed-in reader: the app's own state, set by its login screen.
@Component()
class SignedInReader {
  String? accessToken;
}

@Configuration()
class AssistantKey {
  @Bean()
  ApiKey openAiApiKey(SignedInReader reader) =>
      ApiKey.of(() => reader.accessToken);
}
```

**That endpoint must authenticate its users and limit what each may
use** (requests, tokens, models). One that forwards whatever reaches it
is an open relay that spends your key for anyone who finds it.

A model on the user's own machine, such as Ollama on `localhost`, needs
no key.

More: [Keys and endpoints](https://farum-azula.org/components/spring-boot-starter-flutter-ai/keys-and-endpoints).

## Testing

**Why.** A real model answers differently each time and costs time and
tokens. In tests, `MockChatModel` from the AI starter answers with the
replies the test wrote, A2UI blocks included, with no network. The app's
own catalog, components and handlers run as in the app.

```yaml
# pubspec.yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  spring_boot_starter_ai: ^0.12.5      # MockChatModel: package:spring_boot_starter_ai/testing.dart
  spring_boot_starter_test: ^0.12.5
```

### A widget test of the app

`springBootTest` starts the application, and `BeanOverride<ChatModel>`
puts the scripted model in place of the provider's. This test uses the
`Librarian` of [The conversation](#the-conversation) and the components,
handler and `Reservations` of [Actions](#actions-and-action-handlers),
in an app named `library_app`:

```dart
// test/library_test.dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:library_app/library/librarian.dart';
import 'package:library_app/library/reservations.dart';
import 'package:library_app/spring_gen/main.spring.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

void main() {
  final model = MockChatModel();
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<ChatModel>(model)],
  );

  setUp(() {
    app.markDirty(); // fresh beans for every test: a new conversation
    model.reset();
  });

  // The model's reply: a sentence, then one surface in A2UI's JSON.
  String bookReply(String catalogId) {
    final surface = {
      'version': '1.0',
      'createSurface': {
        'surfaceId': 'dune',
        'catalogId': catalogId,
        'components': [
          {
            'id': 'root',
            'component': 'BookCard',
            'title': 'Dune',
            'author': 'Frank Herbert',
            'editions': ['e1', 'e2'],
          },
          {
            'id': 'e1',
            'component': 'BookEdition',
            'format': 'Hardcover',
            'onReserve': {
              'event': {'name': 'ReserveEdition'},
            },
          },
          {'id': 'e2', 'component': 'BookEdition', 'format': 'Paperback'},
        ],
      },
    };
    return 'Here is a book.\n<a2ui-json>\n${jsonEncode([surface])}\n</a2ui-json>';
  }

  // The model's stream, the parsing and the handlers run on real time,
  // which a widget test's fake clock does not.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }

  testWidgets('a book from the model; a reservation handled by the app', (
    tester,
  ) async {
    model.respondStream([bookReply(app.getBean<A2uiCatalog>().id)]);
    final conversation = app.getBean<Librarian>().conversation;
    await tester.pumpWidget(
      SpringScope(
        applicationContext: app.context,
        child: MaterialApp(
          home: Scaffold(body: A2uiConversationView(conversation)),
        ),
      ),
    );

    await tester.runAsync(() => conversation.send('A book for the rain?'));
    await settle(tester);
    expect(find.text('Dune'), findsOneWidget);

    await tester.tap(find.text('Hardcover'));
    await settle(tester);
    expect(app.getBean<Reservations>().reserved, {'Dune': 'Hardcover'});
    expect(model.prompts, hasLength(1)); // handled in the app: no new turn
  });
}
```

`respondStream(chunks)` answers the next request with those chunks,
streamed; `respond(text)` answers a call whole; the last answer repeats
once the script is used up. `model.prompts` holds every prompt asked:
`prompts.last.systemMessage!.text` has the catalog's prompt, and
`prompts.last.messages.last.text` the last user turn (an action or an
error turn is JSON there). For a conversation that uses Express, the
scripted reply is written the same way, between `<a2ui>` and `</a2ui>`.

Worth a test each, on top of this one: a reply that breaks a constraint
(a second prompt holding `VALIDATION_FAILED` and the path), a tap on an
action without a handler (a second prompt holding its name), a failed
request (`model.respondBy((prompt) => throw StateError('offline'))`,
then a failure entry), `cancel()` in the middle of a reply.

A Flutter widget test has no declarative form: the `@Test` methods of a
`@SpringBootTest` class take no `WidgetTester`. Drawing a surface and
tapping it stays a `testWidgets` with `springBootTest`, as above.

### The catalog, in both forms

What needs no widget (the catalog, its names, its schemas, its document)
is tested in either form. Programmatic:

```dart
// test/catalog_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:library_app/spring_gen/main.spring.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final app = springBootTest(springApplication);

  test('the components are named after their classes', () {
    final catalog = app.getBean<A2uiCatalog>();
    expect(
      [for (final component in catalog.components) catalog.nameOf(component)],
      unorderedEquals(['BookCard', 'BookEdition']),
    );
  });

  test('the catalog document, for an agent elsewhere', () {
    final catalog = app.getBean<A2uiCatalog>();
    File('lib/resources/a2ui/catalog.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(catalog.document()),
      );
  });
}
```

Declarative, a test class; the generator writes its runner into
`test/spring_gen/`:

```dart
// test/catalog_class_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import 'spring_gen/catalog_class.test.spring.dart';

@SpringBootTest()
class CatalogTest {
  @Autowired()
  late A2uiCatalog catalog;

  @Test()
  void namesTheComponentsAfterTheirClasses() => expect(
    [for (final component in catalog.components) catalog.nameOf(component)],
    unorderedEquals(['BookCard', 'BookEdition']),
  );

  @Test()
  void writesTheDocument() => File('lib/resources/a2ui/catalog.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(catalog.document()),
    );
}

void main() {
  // No testWidgets in the file: set up Flutter's binding for the beans.
  TestWidgetsFlutterBinding.ensureInitialized();
  runSpringTests();
}
```

### A catalog without the application

A catalog built in code needs no application at all, only the generated
introspection. Here with the quick start's `WeatherCard`, moved to
`lib/weather_card.dart` of an app named `weather_app`:

```dart
// test/weather_card_test.dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:weather_app/spring_gen/main.spring.introspection.dart';
import 'package:weather_app/weather_card.dart';

void main() {
  testWidgets('a catalog built in code draws the weather card', (
    tester,
  ) async {
    final catalog = A2uiCatalog(
      [A2uiComponent<WeatherCard>((card, ui) => Text(card.city))],
      ObjectMapper(
        introspector: Introspector(introspections: $applicationIntrospections),
      ),
      id: 'weather:a2ui/v1',
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final surface = {
      'version': '1.0',
      'createSurface': {
        'surfaceId': 'oslo',
        'catalogId': catalog.id,
        'components': [
          {
            'id': 'root',
            'component': 'WeatherCard',
            'city': 'Oslo',
            'temperature': 7,
          },
        ],
      },
    };
    final model = MockChatModel()
      ..respondStream([
        'Rain in Oslo.\n<a2ui-json>\n${jsonEncode([surface])}\n</a2ui-json>',
      ]);
    final conversation = A2uiConversation(ChatClient.create(model), catalog);
    addTearDown(conversation.dispose);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: A2uiConversationView(conversation))),
    );
    await tester.runAsync(() => conversation.send('The weather in Oslo?'));
    await tester.pump();

    expect(find.text('Oslo'), findsOneWidget);
  });
}
```

### Live tests

A test against a real model is skipped unless its variable is set. The
example app's live tests ask a local Ollama for a book about the sea and
for three books for a long train journey, and expect a `BookCard` each,
with no error and no error turn:

```sh
OLLAMA_LIVE=1 flutter test test/live/                   # once
OLLAMA_LIVE=1 OLLAMA_RUNS=6 flutter test test/live/     # six times each
```

With `qwen3:1.7b` they pass six times of six. These are the only live
tests of the starter so far, on Ollama only.

More: [Testing](https://farum-azula.org/components/spring-boot-starter-flutter-ai/testing).

## Examples

- [`example/example.dart`](example/example.dart): the smallest app, the
  [Quick start](#quick-start): a weather card as an `A2uiComponent`
  bean and an `A2uiConversation` on Ollama in an `A2uiConversationView`.
  Its [README](example/README.md) shows the same catalog built in code.
- [example/ai_chat](../../../example/ai_chat): the full app. A chat with
  run-time settings and a generative UI mode with a weather card, a
  list, book cards whose editions are reserved by an action handler, and
  a rating bound two ways; tested on a scripted model and against
  Ollama.

More: [Examples](https://farum-azula.org/components/spring-boot-starter-flutter-ai/examples).

## Documentation

The whole guide, page by page:
[farum-azula.org/components/spring-boot-starter-flutter-ai](https://farum-azula.org/components/spring-boot-starter-flutter-ai).
The A2UI packages, the third-party packages they bring and what each
does in the app:
[Dependencies](https://farum-azula.org/components/spring-boot-starter-flutter-ai/dependencies).
