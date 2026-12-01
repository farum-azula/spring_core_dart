# spring_boot_starter_flutter_ai

Generative UI in Spring Boot Flutter apps, on A2UI. The model writes a
surface of the application's components; each component is a bean over
an `@Introspected` class, and its builder gets that class, not JSON.

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

> **Tested live on Ollama only, so far** (`qwen3:1.7b`; see
> [example/ai_chat](../example/ai_chat/README.md)). It is built on the
> Flutter team's A2UI packages from labs.flutter.dev (`a2ui_core`,
> `a2ui_flutter`, `a2ui_agent`, `json_schema_builder`), which are before
> 1.0 and bring a few third-party packages
> ([docs/dependencies.md](../docs/dependencies.md#2-exceptions)).

**Documentation:** [farum-azula.org/components/spring-boot-starter-flutter-ai](https://farum-azula.org/components/spring-boot-starter-flutter-ai)

```yaml
# pubspec.yaml
dependencies:
  spring_boot_starter_flutter_ai: ^0.11.0

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.11.0
```

The package re-exports the AI starter and the Flutter starter, and the
A2UI types its API takes and returns (`InferenceFormatFactory`,
`ExpressFormatFactory`, `DirectJsonFormatFactory`, `A2uiRendererError`,
`CatalogImplementation`, `OpenUrlCallback`, ...): an app lists it alone.
The AI starter's `Image` (a generated image) and `TextInput` (a decision
model's input) are the names it leaves out, so that they are Flutter's
widget and service where `flutter/widgets.dart` or
`flutter/services.dart` is imported; reach the AI starter's through a
prefix:

```dart
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart' as ai;

ai.Image? cover;
```

```dart
@Introspected()
class BookCard {
  const BookCard({
    required this.title,
    required this.author,
    required this.editions,
  });

  @JsonPropertyDescription('The title of the book')
  @NotBlank()
  final String title;

  @NotBlank()
  final String author;

  @Length(min: 2, max: 4)
  final List<BookEdition> editions;
}

@Configuration()
class LibraryComponents {
  @Bean()
  A2uiComponent<BookCard> bookCard() => A2uiComponent(
    (card, ui) => BookCardView(card, editions: ui.children(card.editions)),
  );
}
```

Programmatic, without beans:

```dart
final catalog = A2uiCatalog([A2uiComponent<BookCard>(...)], mapper);
final processor = catalog.processor();
```

## What is built

- **Components:** `A2uiComponent<T>` beans; a field of another component's
  class (or a list of them) holds its children, built with
  `ui.children(...)`; `ui.parent<P>()` finds the parent's data. A
  component's name is its class's from the generated introspection (a
  release web build, which minifies `Type.toString()`, keeps it), or
  the `name:` it is given; `catalog.nameOf(component)` gives it. A name
  must be an A2UI identifier (UAX #31: a letter or `_` first, then
  letters, digits or `_`), or the catalog fails at start.
- **The catalog** (`a2uiCatalog`): the components and A2UI's basic
  catalog; each component's schema is its class's, in A2UI's types
  (`DynamicString`, `DynamicNumber`, `DynamicBoolean`,
  `DynamicStringList`, `ComponentId`, `ChildList`), its descriptions from
  `@JsonClassDescription` and `@JsonPropertyDescription`, the constraints
  added to them; its id `spring.ai.a2ui.catalog-id` (default
  `<spring.application.name>:a2ui/v1`). `catalog.processor()` renders
  surfaces with `A2uiSurface`. The application's own `A2uiCatalog` bean
  replaces the starter's, for what the constructor takes and the
  properties do not (`openUrl:`, `locale:`).
- **Property names:** a property is named as the `ObjectMapper` names it:
  its `@JsonProperty` name, or else its field's name in the class's
  `@JsonNaming`, or else in `spring.json.property-naming-strategy`. The
  schema tells the model those names, the catalog reads the model's
  components by them, an action's context too, and the errors are at
  them (`/components/<id>/display_label`). A component's property name
  must be an A2UI identifier (UAX #31), or the catalog fails at start: a
  field `amount$`, a `@JsonProperty('display-label')`, a kebab-case
  naming strategy.

- **Actions:** `@A2uiAction()` on a field whose type, an `@Introspected`
  class, is the action's context; the model writes the event of that
  class's name with its context (bindings resolved when the component is
  built); `ui.run(edition.onReserve)` runs it from a gesture (`null`, not
  tappable, when the model gave none). An `A2uiActionHandler<C>` bean gets
  the typed context and the event, whose `source<T>()` and `parent<T>()`
  are the typed data of the tapped component and its parent (the very
  item tapped in a template list). Only the action of an app
  component's `@A2uiAction` field of class `C` reaches the handler: the
  same event from another component (a basic `Button` the model wrote)
  goes to the model, as does an action without a handler (the
  processor's `unhandled` callback, and its `outbound` as an
  `ActionMessage`, without the catalog's dispatch metadata); a handled
  action goes nowhere else. The context is checked by the
  `BeanValidator` before the handler runs: a violation, or a context that
  cannot be read as `C`, is refused as `VALIDATION_FAILED` at the action
  (`/components/<id>/<field>/event/context/...`). The action's schema
  names only the event's `name` and `context`: anything else the model
  writes (its own `metadata`) is refused with the reply; an action A2UI
  still refuses at the tap is `INVALID_ACTION` on its surface. A handler
  that throws is reported to `FlutterError.reportError` and to the
  processor's `handlerFailed`, not to the model; the conversation shows
  the user a failure ("The action ReserveEdition failed."), its details
  in an error entry.

- **Bindings:** `@A2uiBinding()` on a mutable field: the model must give
  a data binding; `ui.write(rating..stars = value)` validates the changed
  fields and writes them to the surface's data (a refused one goes to the
  surface as `VALIDATION_FAILED`, at each write). On a `final` field it
  fails at start.
- **Validation:** each component's data goes through the `BeanValidator`;
  data that breaks a constraint is not drawn, and the violation goes to
  the surface as `VALIDATION_FAILED` with its path, so the conversation
  sends it to the model to correct. Data that cannot be made into the
  class (a binding to `"nineteen"` for an `int`, a required value
  missing) is no exception either: the component is an empty
  placeholder and each property that failed goes to the surface as
  `VALIDATION_FAILED` at `/components/<id>/<property>`. A component
  whose children have not arrived yet waits for them, unchecked;
  `catalog.validate(surface)` checks a surface as it is built now.
- **The conversation:** `A2uiConversation(chatClient, catalog)` (a
  `ChangeNotifier`): `send(text, media: [...])` queues a turn, the
  catalog's prompt (A2UI's, from `a2ui_agent`) goes in the system text,
  the reply is read as it streams into `entries` (the model's text, each
  surface as it comes), an action without a handler and a surface the
  renderer cannot take go back to the model as the next turn, with the
  surfaces' data. What the renderer meets while the reply streams waits
  for its end: the reply's surfaces are checked again then, and only what
  still fails is shown and sent (a card streamed before its answers is
  no error); a block the A2UI state refused (a value of the wrong type,
  an unknown component or property) is shown and sent then, unless the
  reply deleted its surface after. A surface the model sends again whole
  to correct an error replaces the old one. `cancel()` stops the turn
  running (its request cancelled, its text so far kept, in the session
  too); `dispose()` cancels it the same way. A reply cut off (cancelled,
  or its request failed) shows and sends nothing it met and sends no
  error turn of its own: the surfaces it named are unfinished and report
  nothing (not A2UI's own errors, such as an expression that fails, nor a
  component of them first built later, off screen until then) until a
  complete reply names them again. An error the user causes (a value
  refused as they change it, an action refused as they run it), on any
  surface, while the reply streams or after it, is still sent. An error
  shown while the reply streams goes after the model's text, which stays
  in one entry.

```dart
final conversation = A2uiConversation(chatClientBuilder.build(), catalog);
await conversation.send('Recommend three books for a rainy evening');
// conversation.entries: user, model text, A2uiSurface(surface: ...)
conversation.cancel(); // a "stop" button: the reply ends where it is
```

- **History, small models, the view:** `sessions:` and `sessionId:` keep
  the history in a Spring AI session (read before the first turn, again
  after a read that failed; each turn appended once the model replied,
  the user's message with the reply, so an empty reply keeps neither, in
  memory or in the session; the two are appended to the session in one
  `appendEvents` (again at the log's new version when another writer
  appended meanwhile), then kept in memory, so when the session did not
  save them neither is in memory either, and a failure entry says the
  reply is shown but not saved); the surfaces' data goes with the latest
  user message only, not into the history; a model whose
  `ModelCapabilities.contextWindow` is
  under 32k tokens gets A2UI's compact Express format; `components:`
  prunes the catalogs to the components named: the basic catalog keeps
  only the guidance and examples of the components kept, and is left out
  of the prompt when none of them is. `A2uiConversationView` shows the
  texts and the surfaces (no design library: `textBuilder` draws the
  bubbles), follows the newest entry unless the user scrolled up, and
  shows what was sent to the model and the errors it was asked to
  correct (`sent`, `error`) in debug builds only (`showDiagnostics`); a
  failure (`failure`: the model's server unreachable, a bad key, no
  reply, the session not saved, an action that failed) is always shown.
- **The catalog's document:** `catalog.document()`, A2UI's catalog JSON for
  an agent elsewhere; write it to `lib/resources/a2ui/catalog.json` from a
  test of the application, so it changes with the components. The app
  renders that agent's surfaces with `catalog.processor(outbound: ...)`,
  whose `outbound` sends the agent the actions no handler handled, the
  renderer's function calls, and each error its surfaces meet, once, as
  an `ErrorMessage`: a block it refused, a constraint broken, data that
  cannot be read as its class, a value or an action's context refused,
  `INVALID_ACTION`, an A2UI expression that failed.

## Media: off by default (a security control)

A2UI's basic `Image`, `Video` and `AudioPlayer` load their URL as soon
as they are drawn, with no tap. A model (or a prompt injected into what
it reads) could make the app call any server, with what the conversation
holds in the URL. So they are off until you list the origins they may
load: the conversation leaves them out of the model's prompt and refuses
them in its replies, and the renderer draws an empty placeholder for any
URL (also for a surface rendered without a conversation). An origin
listed (`https://host` or `https://host:port`; https only, anything else
fails the start) lets them load the URLs of that origin, and only those.
The media players follow redirects (`NetworkImage`, `video_player`), so
an origin you allow must have no open redirect (a URL of it would load
any server's, with what the URL holds) and serve no content its users
upload (the model could show anything an attacker put there).

Declarative, a property:

```yaml
spring:
  ai:
    a2ui:
      media:
        allowed-origins:
          - https://covers.example.org
```

Programmatic:

```dart
final catalog = A2uiCatalog(
  components,
  mapper,
  allowedMediaOrigins: ['https://covers.example.org'],
);
```

## Examples

- [`example/example.dart`](example/example.dart): the smallest app, a
  weather card as an `A2uiComponent` bean, an `A2uiConversation` on
  Ollama in an `A2uiConversationView`; its
  [README](example/README.md) shows the same catalog built in code.
- [example/ai_chat](../example/ai_chat): the full app, a chat with
  run-time settings and a generative UI mode (book cards whose editions are reserved with an action, a
  rating bound two ways), tested on a scripted model and against Ollama.

## Keys

A provider's key in the app is the app's to anyone who has it (the AI
starter warns of each at start). For a public app, keep it on a server:
the server holds the key behind an OpenAI-compatible endpoint, and the
app's `spring.ai.openai.base-url` points at it, with no key. That
endpoint must authenticate its users and limit what each may use (rate,
tokens, models): one that forwards whatever reaches it is an open relay
that spends your key for anyone who finds it.
