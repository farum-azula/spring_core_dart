# spring_boot_starter_flutter_ai: example

A local model on [Ollama](https://ollama.com) answers with the app's own
widget: a weather card, drawn from typed data instead of JSON.

[`example.dart`](example.dart) is the whole app:

- `WeatherCard` is an `@Introspected` class: the data the model writes.
  Its schema for the model is the class's: `@JsonClassDescription` and
  `@JsonPropertyDescription` its descriptions, `@NotBlank`, `@Min` and
  `@Max` its constraints (data that breaks one is not drawn, and the
  conversation asks the model to correct it).
- `WeatherComponents` declares the component as a bean,
  `A2uiComponent<WeatherCard>`: a function from the data to its widget.
  The starter's `a2uiCatalog` bean gathers every such bean.
- `Assistant` holds the `A2uiConversation`, on a `ChatClient` of the
  `ChatClientBuilder` bean (the model from `spring.ai.*` in
  [`lib/resources/application.yml`](lib/resources/application.yml)): the
  window of `num-ctx` makes the prompt A2UI's compact Express format,
  `components:` keeps only the app's components in it, and one example
  shows the small model the answer it wants.
- `WeatherPage` shows the conversation in `A2uiConversationView` (it
  follows the newest entry) with a field to ask.

The generator writes `spring_gen/example.spring.dart` from it
(`dart run build_runner build`).

## Programmatic, without beans

The same catalog and conversation in code, for a widget test or an app
that builds them itself:

```dart
final catalog = A2uiCatalog(
  [
    A2uiComponent<WeatherCard>(
      (card, ui) => ListTile(title: Text(card.city)),
    ),
  ],
  ObjectMapper(
    introspector: Introspector(introspections: $applicationIntrospections),
  ),
  id: 'weather:a2ui/v1',
);
final conversation = A2uiConversation(
  ChatClient.create(chatModel),
  catalog,
  capabilities: const ModelCapabilities(contextWindow: 8192),
);
await conversation.send('What is the weather in Paris?');
```

## Run it

```sh
ollama pull qwen3:1.7b
ollama serve            # if the Ollama app is not running already
```

`example.dart` lives inside the package, which has no platform folders:
copy it into an app made with `flutter create` (as `lib/main.dart`, with
`application.yml` in `lib/resources/`), add the starter (see the
package's README) and `material_ui`, then `dart run build_runner build`
and `flutter run`.

The full app, with a chat and run-time settings, book cards whose editions
are components of their own with an action, a rating bound two ways,
and its tests (scripted and against Ollama), is
[example/ai_chat](../../example/ai_chat).
