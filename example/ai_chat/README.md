# AI Chat

The full app of `spring_boot_starter_flutter_ai` (its smallest one is
the package's `example/example.dart`). A Flutter app on Spring AI for
Dart: a chat with a local model on
[Ollama](https://ollama.com), set up at run time, and a **generative UI**
mode in which the model answers with the app's own widgets (A2UI). It
runs on macOS against `qwen3:1.7b`, a model of 1.7 billion parameters
that answers in a second or two.

- **Chat:** the answer streams into its bubble as the model writes it
  (or comes whole, if you turn streaming off); the conversation is a
  session of Spring AI's `SessionService`, so the model remembers the
  earlier turns; **New conversation** (the icon in the bar) starts a new
  session.
- **Settings** (the sheet behind the slider icon): mode, model name,
  system prompt, temperature, top-p, max tokens, thinking on or off,
  streaming on or off. Every change applies to the next message: each
  request reads them, nothing restarts.
- **Generative UI:** the model answers with a sentence and a surface of
  the app's catalog, drawn by the app's Material widgets:

  | Component | What it shows |
  |---|---|
  | `WeatherCard` | A city's weather: a card of flat fields (strings, a number) |
  | `InfoList` | A titled list: its items are a `List<String>` |
  | `BookCard` + `BookEdition` | A book whose editions are components of their own (`List<BookEdition>`); a tap runs the `ReserveEdition` action, which a bean of the app handles: the reservation is kept in `Reservations`, the model is not asked again |
  | `Rating` | Stars bound two ways to the surface's data (`@A2uiBinding`); its `SendRating` action has no handler in the app, so the conversation sends it to the model as the next turn, with the data |

  Two A2UI functions come with the components. `fahrenheit` (an
  `A2uiFunction` bean in `FunctionBeans`) turns a Celsius temperature
  into text: a `WeatherCard` whose `summary` is
  `fahrenheit(degrees=21)` shows `70 °F`, run on the device.
  `reservationOf` (an `@A2uiFunctionMapping` method of `Reservations`)
  gives the format reserved of a book; the model may call it too
  (`callRendererFunction`), since the reservations are on the device.

  Try the suggestions on the empty screen: the weather in Paris, the
  steps to brew green tea, a book about the sea, a rating.

## Run it

You need Flutter 3.50 and Ollama, with the model pulled:

```sh
ollama pull qwen3:1.7b
ollama serve            # if the Ollama app is not running already
```

Then, in this folder:

```sh
flutter pub get
dart run build_runner build   # writes lib/spring_gen/
flutter run -d macos
```

The app calls Ollama at `http://127.0.0.1:11434`
(`spring.ai.ollama.base-url` in `lib/resources/application.yml`); the
macOS sandbox lets it with the `com.apple.security.network.client`
entitlement (`macos/Runner/*.entitlements`).

## Tests

```sh
flutter test                                      # no network: a scripted model
OLLAMA_LIVE=1 flutter test test/live/              # against the real Ollama
OLLAMA_LIVE=1 OLLAMA_RUNS=6 flutter test test/live/ # the books run six times
```

- `test/chat_screen_test.dart`: the answer streamed into its bubble, the
  settings sent as the request's options, the session's memory, a new
  conversation, streaming off. The model is `MockChatModel`
  (`package:spring_boot_starter_ai/testing.dart`), put in place of the
  Ollama bean with `BeanOverride<ChatModel>`.
- `test/generative_ui_test.dart`: the mode chosen in the settings sheet,
  a weather card from the model's reply, the settings in its request, a
  reservation handled in the app, a new conversation, a rating sent to the
  model.
- `test/generative_ui_instructions_test.dart`: each example of the
  instructions, given as the model's reply in Express, makes its surfaces
  with no error (three BookCards for three books).
- `test/functions_test.dart`: `fahrenheit` drawn in a weather card's
  summary, `reservationOf` called by the model and its answer sent back
  as the next turn.
- `test/programmatic_catalog_test.dart`: the weather card without the
  application (below).
- `test/live/ollama_live_test.dart`: both modes through the screens
  against the real model, the app started by its `SpringApplicationWidget`
  as `main` does (its context, and the HTTP client's idle connection to
  Ollama, closes with the widget, so a test ends without waiting); a book
  about the sea and three books for a long train journey (a request the
  instructions have no example of), each a BookCard and no error,
  `OLLAMA_RUNS` times, each run printing a `LIVE` line of the titles it
  got. Skipped unless `OLLAMA_LIVE` is set. With `qwen3:1.7b` and
  `OLLAMA_RUNS=6`: the book about the sea 6/6 and the three books 6/6, no
  error and no error turn.

Flutter widget tests have no declarative form (a `@SpringBootTest`
class): the scripted ones start the application with
`springBootTest(...)`, which lets them put `MockChatModel` in place of the
model.

## Two ways: declarative and programmatic

| | Declarative | Programmatic |
|---|---|---|
| The chat client | `ChatService` gets the `ChatClientBuilder` bean, set up from `spring.ai.*` | `GenerativeUi` builds one in code: `ChatClient.builder(chatModel)` |
| An A2UI component | `@Bean() A2uiComponent<WeatherCard> weatherCard()` in `ComponentBeans`; the starter's `a2uiCatalog` bean gathers them | `A2uiCatalog([A2uiComponent<WeatherCard>(...)], mapper, basicWidgets: const A2uiMaterialWidgets(), replyFormat: const A2uiAgentReplyFormat())` in `test/programmatic_catalog_test.dart`, with no application at all |
| An action | an `A2uiActionHandler<ReserveEdition>` bean | `A2uiCatalog(..., handlers: [...])` |
| A function | `@A2uiFunctionMapping()` on `Reservations.reservationOf` | an `A2uiFunction<Celsius, String>` bean, `fahrenheit`, in `FunctionBeans` (or `A2uiCatalog(..., functions: [...])`) |

The settings reach the two clients two ways as well. The chat passes
them to each request (`.options(settings.options)`, `.system(...)`). The
generative UI's `A2uiConversation` builds its requests itself, so they go
in through an advisor on its client (`SettingsAdvisor`): the system prompt
before the conversation's own, the options under the request's.

## Another provider

The provider is a build switch: `spring.ai.model.chat: ollama` puts only
Ollama's code into the app. Another provider is another name and its
model, then a new build (`dart run build_runner build`). Any
OpenAI-compatible server, for example (LM Studio, vLLM, or a server of
your own that holds a provider's key):

```yaml
# lib/resources/application.yml
spring:
  ai:
    model:
      chat: openai
    openai:
      base-url: http://127.0.0.1:1234
      chat:
        model: qwen3-1.7b
```

Or a provider's own API, such as Anthropic's:

```yaml
spring:
  ai:
    model:
      chat: anthropic
    anthropic:
      chat:
        model: claude-sonnet-5-5
```

Its key is the catch. A Flutter app reads no OS environment variables,
and the generator offers no property that looks like a secret to
`--dart-define` (a define is compiled into the app, readable by whoever
has it). For a try on your own machine, a build can allow one by name:

```yaml
# build.yaml
targets:
  $default:
    builders:
      spring_core_dart_generator:spring_core_dart:
        options:
          dart_defines_secrets: [spring.ai.anthropic.api-key]
```

```sh
flutter run -d macos --dart-define=SPRING_AI_ANTHROPIC_APIKEY=...
```

The starter warns about the key at start. For an app you give to others,
keep the key on a server behind an OpenAI-compatible endpoint, as the
first example does, or give it at run time through an `anthropicApiKey`
bean (an `ApiKey`, see the AI starter's README).

With another provider the settings' model, temperature, top-p and max
tokens still apply (`OllamaChatOptions` carries them as every provider's
portable options); `think` is Ollama's own and is left out. The model name
starts as the provider's `chat.model`. Without Ollama's `num-ctx`, the
generative UI uses A2UI's JSON format instead of Express: a large model
needs no compact one.

## A small model and generative UI

Three things make `qwen3:1.7b` answer with the right components:

- `num-ctx: 8192` (application.yml): room for the catalog's prompt, about
  4k tokens. `GenerativeUi` passes the window as `ModelCapabilities`;
  under 32k tokens the conversation writes A2UI's compact Express format.
- `components:` prunes the prompt to the app's own components: A2UI's
  basic catalog (rows, text fields, its functions, its guidance and
  examples) is not in it at all.
- `generativeUiInstructions` adds one example per component and one of
  three books (three BookCard surfaces, each its own surfaceId), with the
  rule to answer in the user's language. Without the examples the model
  wrote tags of its own, or copied the basic catalog's examples. The
  examples' books count too: with "The Martian" as the one-book example,
  about one reply in five to "a book about the sea" wrote
  `title="The Sea,"`, the comma inside the quotes, a parse error the
  model then corrected; with "Moby-Dick" for a book about whales, none in
  36 tries.

While the reply streams, the starter holds what the renderer meets (a
card that came before its editions, a text half written) until the reply
is complete and checks the surfaces again then, so only a real error is
shown and sent to the model; a surface the model sends again to correct
it replaces the old one. The view follows the newest entry, and shows
what was sent to the model and the errors in debug builds only; a failed
request (Ollama not running, the model not pulled) is shown in every
build.

## Files

| File | What it shows |
|---|---|
| `lib/main.dart` | `@SpringBootApplication`, `SpringApplicationWidget` |
| `lib/resources/application.yml` | The app widget, its theme and window; the provider, the model and its defaults; sessions on |
| **Settings** | |
| `settings/chat_settings.dart` | A state bean (`@ChangeNotifierComponent`): the values of the next request, seeded from the model's defaults; `options` as `OllamaChatOptions` |
| `settings/chat_mode.dart` | Chat or generative UI |
| `settings/settings_drawer.dart` | The settings sheet, a `SpringStatelessWidget<(ChatSettings,)>` |
| `settings/slider_setting.dart`, `settings/text_setting.dart` | A number and a text setting |
| **Chat** | |
| `chat/chat_service.dart` | The declarative client: `ChatClientBuilder` with `SessionMemoryAdvisor`, the settings per request |
| `chat/session_configuration.dart` | The `InMemorySessionRepository` bean the sessions are kept in |
| `chat/chat_conversation.dart` | The chat's state: `extends ChangeNotifier` with `@NotifyListeners()`, notifying per streamed piece itself |
| `chat/chat_message.dart` | One message |
| `chat/chat_screen.dart` | The messages and the field |
| **Generative UI** | |
| `generative_ui/generative_ui.dart` | The `A2uiConversation`, its programmatic client, the Express format, the pruned catalog |
| `generative_ui/settings_advisor.dart` | The settings in each request of a client, as an advisor bean |
| `generative_ui/generative_ui_instructions.dart` | The rules and examples a small model follows |
| `generative_ui/generative_ui_screen.dart` | The starter's `A2uiConversationView` with the app's bubbles |
| `generative_ui/prompt_suggestions.dart` | What to ask, on the empty screen |
| `generative_ui/reservations.dart` | The reservations, one per title, written by the action handler |
| `generative_ui/components/component_beans.dart` | Every component as an `A2uiComponent` bean, and the `ReserveEdition` handler |
| `generative_ui/components/<name>.dart` | The data of a component: an `@Introspected` class, its schema for the model (`@JsonClassDescription`, `@JsonPropertyDescription`, constraints, `@A2uiAction`, `@A2uiBinding`) |
| `generative_ui/components/<name>_view.dart` | Its widget |
| **Shared** | |
| `home/home_page.dart`, `home/mode_body.dart` | The page and the screen of the mode |
| `home/new_conversation_button.dart`, `home/settings_button.dart` | The bar's buttons |
| `messages/` | The bubble and the field both modes use |
