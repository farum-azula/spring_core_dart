# spring_boot_starter_flutter_ai: example

A local model on [Ollama](https://ollama.com) answers with the app's own
widget: a weather card, drawn from a typed `WeatherCard` object instead
of JSON. This page is the whole app: its configuration, its code, how to
run it, and the same catalog built in code, without beans.

The package keeps the code as [`example.dart`](example.dart) and the
configuration as
[`lib/resources/application.yml`](lib/resources/application.yml). In an
app of your own they are `lib/main.dart` and
`lib/resources/application.yml`.

## Run it

You need Flutter 3.50 or later and Ollama, with the model pulled:

```sh
ollama pull qwen3:1.7b
ollama serve            # unless the Ollama app is running already
```

Make an app and add the starter, the generator and `material_ui`, which
has Material's widgets since Flutter 3.50:

```sh
flutter create weather_app
cd weather_app
```

```yaml
# pubspec.yaml
dependencies:
  material_ui: ^1.11.0
  spring_boot_starter_flutter_ai: ^0.12.5

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.5
```

Put the two files below in place, then generate the code and run:

```sh
dart run build_runner build   # writes lib/spring_gen/main.spring.dart
flutter run -d macos          # or -d windows, -d linux
```

On macOS the sandbox refuses network calls until the app may make them:
add `com.apple.security.network.client` (`<true/>`) to
`macos/Runner/DebugProfile.entitlements` and
`macos/Runner/Release.entitlements`.

Ask "What is the weather in Paris?": the model's sentence streams in,
then the card is drawn by the app's builder.

## The configuration

The model and its context window come from the AI starter's properties.
The generator embeds the files of `lib/resources/` into the generated
code, so they need no `flutter: assets:` entry.

```yaml
# lib/resources/application.yml
# A local Ollama (`ollama serve`) with its model (`ollama pull qwen3:1.7b`).
spring:
  application:
    # Names the catalog the model is told of: weather:a2ui/v1.
    name: weather
  ai:
    model:
      chat: ollama             # the provider in the build: no other one's code
    ollama:
      base-url: http://localhost:11434
      chat:
        model: qwen3:1.7b
        think: false           # a small model answers faster without thinking first
        num-ctx: 8192          # room for the catalog's prompt
```

## The code

```dart
// lib/main.dart
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'spring_gen/main.spring.dart';

/// The data of the component: the model writes it, the class is its
/// schema (the descriptions and the constraints told to the model).
@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  /// The card.
  const WeatherCard({
    required this.city,
    required this.temperature,
    this.summary,
  });

  /// The city.
  @JsonPropertyDescription('The city')
  @NotBlank()
  final String city;

  /// The temperature in degrees Celsius.
  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final int temperature;

  /// A sentence about the day.
  @JsonPropertyDescription('One short sentence about the day')
  final String? summary;
}

/// The component, declared as a bean: the starter's `a2uiCatalog` bean
/// gathers every `A2uiComponent` bean into the catalog the model is told
/// about. The same catalog built in code, without beans, is in this
/// example's README.
@Configuration()
class WeatherComponents {
  /// The card's widget, built from its data.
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

/// The conversation: a `ChatClient` of the `ChatClientBuilder` bean that
/// answers in the catalog's components.
@Component()
class Assistant {
  /// The conversation on [builder]'s client; a window under 32k tokens
  /// ([numCtx], Ollama's `num-ctx`) gets A2UI's compact Express format.
  Assistant(
    ChatClientBuilder builder,
    A2uiCatalog catalog,
    @Value(r'${spring.ai.ollama.chat.num-ctx}') int numCtx,
  ) : conversation = A2uiConversation(
        builder.build(),
        catalog,
        instructions: _instructions,
        capabilities: ModelCapabilities(contextWindow: numCtx),
        // Only the app's components: none of A2UI's basic catalog.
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

  /// What the page shows.
  final A2uiConversation conversation;

  /// Ends the conversation with the application.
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

/// The conversation's entries (the texts and the cards) and a field to
/// ask.
class WeatherPage extends SpringStatelessWidget<(Assistant,)> {
  /// Creates the page.
  const WeatherPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (assistant,) = beans;
    return Scaffold(
      appBar: AppBar(title: const Text('spring_boot_starter_flutter_ai')),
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

`WeatherCard` is the component's data, an `@Introspected` class: the
model writes it, and the class is its schema. `@JsonClassDescription`
and `@JsonPropertyDescription` describe it to the model; `@NotBlank`,
`@Min` and `@Max` are told to the model too, and a card that breaks one
is not drawn: the conversation sends the model the error to correct.

`WeatherComponents` declares the component as a bean of type
`A2uiComponent<WeatherCard>`, a function from the data to its widget.
The starter's `a2uiCatalog` bean gathers every such bean into the
catalog the model is told about.

`Assistant` holds the `A2uiConversation`, on a `ChatClient` of the
`ChatClientBuilder` bean. The window of `num-ctx`, under 32k tokens,
makes the prompt A2UI's compact Express format; `components:` keeps only
the app's components in it; and the example in the instructions shows
the small model the answer it wants. `@PreDestroy` disposes the
conversation with the application.

`main` runs the application in a `SpringApplicationWidget`, and
`WeatherPage`, a `SpringStatelessWidget` that gets the `Assistant` bean,
shows the conversation in an `A2uiConversationView` (which follows the
newest entry) with a field to ask.

## The same catalog, built in code

Without beans: the page builds the catalog and the conversation itself.
The `ObjectMapper` that reads the model's data into `WeatherCard` is
made from the generated introspection (`$applicationIntrospections`),
and the model is the `ChatModel` bean of `spring.ai.*`. The widgets of
A2UI's basic catalog and the format the model writes its surfaces in,
which the starter's bean has, come from two libraries of their own.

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

class WeatherPage extends SpringStatefulWidget<(ChatModel,)> {
  const WeatherPage({super.key});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends SpringState<WeatherPage, (ChatModel,)> {
  final catalog = A2uiCatalog(
    [
      A2uiComponent<WeatherCard>(
        (card, ui) => Card(
          child: ListTile(
            title: Text(card.city),
            subtitle: card.summary == null ? null : Text(card.summary!),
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
    appBar: AppBar(title: const Text('spring_boot_starter_flutter_ai')),
    body: Column(
      children: [
        Expanded(child: A2uiConversationView(conversation)),
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(onSubmitted: conversation.send),
        ),
      ],
    ),
  );
}
```

In a widget test, the same catalog works with no application at all,
and `MockChatModel` from `package:spring_boot_starter_ai/testing.dart`
takes the place of the model (see the package's README, Testing).

## The full app

[example/ai_chat](../../../../example/ai_chat) is the full app: a chat with
run-time settings and a generative UI mode with book cards whose
editions are reserved by an action handler, a rating bound two ways,
and tests on a scripted model and against Ollama.
