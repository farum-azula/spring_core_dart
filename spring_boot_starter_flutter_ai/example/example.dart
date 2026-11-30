// Generative UI in a Flutter app on Spring Boot: a local model on Ollama
// answers with the app's own widget, a weather card drawn from typed data
// (an `@Introspected` class), not from JSON. The model and its window
// come from spring.ai.* in example/lib/resources/application.yml; the
// generator writes the rest (example/spring_gen/example.spring.dart, from
// `dart run build_runner build`).
//
//   ollama pull qwen3:1.7b
//
// The full app (a chat with run-time settings, book cards whose editions are reserved with an action, a
// rating bound two ways) is the repository's example/ai_chat.
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'spring_gen/example.spring.dart';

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
/// of. (Programmatic, without beans:
/// `A2uiCatalog([A2uiComponent<WeatherCard>(...)], mapper)`, see the
/// README.)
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
