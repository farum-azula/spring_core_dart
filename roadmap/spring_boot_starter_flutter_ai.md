# spring_boot_starter_flutter_ai

Flutter tools on [Spring AI](spring_ai.md): generative UI over A2UI, and
the Flutter side of local models. Released with the family's next
version (the owner, 30 November 2026; until then not published), in
`publish.yml` and CI, tested live on Ollama only, so far. The `a2ui_*`
packages of labs.flutter.dev and the third-party packages they bring are
allowed for it (the owner, 30 November 2026). Its API follows the
`a2ui_*` packages, which are 0.x.

Reference application: the rewrite of Snap Cards (a quiz from a PDF or a
photo), filmed for the video that shows the framework.

## Dependencies

`spring_boot_starter_ai`, `spring_boot_starter_flutter`, and the Flutter
team's A2UI packages (publisher `labs.flutter.dev`, repository
`a2ui-project/a2ui`, Apache-2.0): `a2ui_core` (messages, data model,
bindings), `a2ui_flutter` (rendering, the basic catalog), `a2ui_agent`
(the catalog's prompt, parsing the reply as it streams). Protocol **A2UI
v1.0**. `genui` is discontinued (replaced by these three) and not used.

pub.dev takes a package's platforms and its WebAssembly tag from what its
main library imports, and two of these would cost them: `a2ui_agent`
(`antlr4`) and `a2ui_flutter`'s basic widgets (`video_player`). The main
library has interfaces, `A2uiReplyFormat` and `A2uiBasicWidgets`; their
implementations are the libraries `a2ui_agent.dart` and
`a2ui_basic_widgets.dart`, which the auto-configuration gives the
catalog. `test/library_graph_test.dart` keeps it so. The AI starter is
split the same way: `a2ui.dart`, and `a2ui_agent.dart` for `A2uiAgent`.

## Components are beans over introspected data

The owner prefers beans to an annotation on the widget (28 November
2026): one `A2uiComponent<T>` bean per component, `T` an `@Introspected`
class, a function from the data to the widget. Nothing new is generated.

```dart
/// A quiz question with its answer options and a progress counter.
@Introspected()
class QuizCard {
  const QuizCard({required this.question, required this.questionIndex,
      required this.totalQuestions, required this.answers});

  /// The question text.
  @NotBlank()
  final String question;

  /// Zero-based index of the question; shown as questionIndex + 1.
  @Min(0)
  final int questionIndex;

  @Min(1)
  final int totalQuestions;

  /// The answer options of this question.
  @Length(min: 3, max: 3)
  @OneCorrectAnswer()            // the application's own Constraint
  final List<QuizAnswer> answers;
}

/// One tappable answer option of a QuizCard.
@Introspected()
class QuizAnswer {
  const QuizAnswer({required this.answer, required this.index,
      required this.isCorrect, required this.onPick});

  @NotBlank()
  final String answer;

  @Min(0)
  final int index;

  final bool isCorrect;

  /// What a tap on the answer does.
  @A2uiAction()
  final PickAnswer onPick;
}

@Bean()
A2uiComponent<QuizCard> quizCard() =>
    A2uiComponent((card, ui) => QuizCardView(card, answers: ui.children(card.answers)));

@Bean()
A2uiComponent<QuizAnswer> quizAnswer() => A2uiComponent(
  (answer, ui) => QuizAnswerView(answer, card: ui.parent<QuizCard>()!, onTap: ui.run(answer.onPick)),
);

@Bean()
A2uiActionHandler<PickAnswer> pickAnswer(QuizSession session) => A2uiActionHandler(
  (pick, event) => session.pick(event.parent<QuizCard>()!, event.source<QuizAnswer>()),
);
```

- **The schema** is `JsonSchemaGenerator`'s over `T` (descriptions from
  `@JsonPropertyDescription` / `@JsonClassDescription`, keywords from the
  constraints), mapped to A2UI's
  types: `String` → `DynamicString`, numbers → `DynamicNumber`, `bool` →
  `DynamicBoolean`. A constraint JSON Schema cannot say (an application's
  own `Constraint`) adds its message to the property's description.
- **Children come from the types**: a field `List<C>` or `C?` whose `C` is
  a registered component is a `ChildList` / `ComponentId`. No wrapper
  type, no annotation; the field holds the children's typed data, and
  `ui.children(card.answers)` builds them.
- **Actions**: `@A2uiAction()` on a field of an `@Introspected` context
  type (it cannot be told from the type alone). The event is named after
  the type; the schema narrows `Action` to it and to the context's schema.
  `ui.run(answer.onPick)` runs it (synchronously, from the gesture); a
  nullable field the model left out gives `null` (not tappable). An
  `A2uiActionHandler<C>` bean handles it locally, with
  `event.source<T>()` / `event.parent<T>()` (the typed data of the tapped
  component and its parent, found by `sourceComponentId`, so a context
  never repeats indexes the model could get wrong); without a handler the
  action goes to the model as the next turn, with the surface's data.
- **Two-way bindings**: `@A2uiBinding()` on a mutable field; the schema
  requires a data binding (`{"@path": ...}`), the widget writes with
  `ui.write(rating..stars = value)`, and the changed bound fields are
  validated and written to the surface's data (as Spring's `DataBinder`
  binds a form to a mutable object).
- **Validation**: the data object goes through the `Validator`; a
  violation leaves a placeholder and goes to the model as
  `VALIDATION_FAILED` with its path, so it corrects the component.
- **No string keys** anywhere in the application's code.
- **Errors at start**: `@A2uiAction()` on a type that is not introspected
  or outside a component class, `@A2uiBinding()` on a `final` field, two
  action types of one name, two handlers of one type, a component type
  registered twice.

Not now: an `@A2uiComponent` annotation on the widget (declined by the
owner for now; it would generate the same bean).

## The catalog

All `A2uiComponent` beans and the basic catalog, as an
`a2ui_core` `CatalogImplementation` registered with the renderer
(`MessageProcessor`) and the prompt (`A2uiGenerator`, behind the
catalog's `A2uiReplyFormat`). Its id is
automatic, from the application's package (`snap_cards:a2ui/v1`); a
property may set another. The build also writes its document to the
resources (`a2ui/catalog.json`) for an agent elsewhere.

## The conversation

`A2uiConversation(chatClient, catalog: …)`: the catalog's prompt snippet
added by an advisor, the reply parsed while it streams (`StreamedAnswer`:
text, then each surface as it arrives), turns queued, the history in a
session (Spring AI's session API), actions without a handler sent back,
`componentsOf<T>()` for what the model built. `send(text:, image:)`.
`A2uiConversationView` renders its parts. For a model with a small
window (its `ModelCapabilities`), the compact Express format and a catalog
pruned to the components asked for.

Security: the model's messages are untrusted input; the basic catalog's
`openUrl` works only with a callback the application passes, for a
trusted agent.

## In spring_boot_starter_flutter (decided, 28 November 2026)

`AssetResource.nativeLocation()`: where a bundled asset is for native
code, without copying — `AssetFile(path)` inside the installed app on
iOS, macOS, Windows and Linux, `AndroidAsset(name)` inside the APK (opened
with `AssetManager.openFd`; the asset must not be compressed), `AssetUrl`
on the web. Pure Dart from Flutter's `flutter_assets` layout, a test per
layout. For any native library that only opens a path (model engines,
a bundled SQLite database, PDFium); engines that read assets themselves
are just given the asset name.

## Decided: no A2UI agent package for servers

(The owner, 29 November 2026.) A public app whose keys stay on a server
does it with what exists: its server (the web and AI starters, or any
proxy) holds the key and serves an OpenAI-compatible endpoint, and the
app's `spring.ai.openai.base-url` points at it with no key, so
`A2uiConversation` still builds the prompt and reads the reply; or the
server uses `a2ui_agent` (pure Dart) itself and sends the app A2UI
messages.

## Tests and docs

Schema snapshots of the catalog, rendering with recorded model answers,
the start errors above; site pages marked experimental, with the Snap
Cards quiz as the worked example.

## Status (29 November 2026, nothing committed)

Built (3 tests): the package (`publish_to: none`, in tool/version.dart's
family, docs/packages.md, the dependency and affected checks);
`A2uiComponent<T>` beans, children from the types (`ui.children`,
`ui.parent`), `A2uiCatalog` (the basic catalog beside, the schema in
A2UI's types, constraints in the descriptions, `spring.ai.a2ui.catalog-id`),
surfaces rendered with the components' typed data (made with the
introspected constructor, so the children's data are the objects the
builder hands back).

Allowed (the owner, 29 November 2026: the starter is not published): the
A2UI packages and the THIRD-PARTY packages they bring, antlr4
(lingyu.li), decimal, email_validator and rational (no verified
publisher), preact_signals (rodydavis.com); recorded in
tool/check_dependencies.dart and docs/dependencies.md, to look at again
before the starter is ever published.

Decided (the owner, 29 November 2026): descriptions come from
`@JsonPropertyDescription` and `@JsonClassDescription` (Jackson's, in the
core, read by `JsonSchemaGenerator`), not from doc comments; built, and
the structured output, tools and MCP schemas get them too.

Built since: actions (`@A2uiAction` fields, the event named after the
context's class, its context resolved at build, `ui.run`,
`A2uiActionHandler<C>` beans with `source<T>()` / `parent<T>()`, the
unhandled ones to a callback; 6 tests).

Built since: `A2uiConversation` (a `ChatClient` with the catalog's
prompt, the reply streamed into entries, unhandled actions and renderer
errors sent back as turns; 7 tests).

Built since: bindings (`@A2uiBinding`, `ui.write`, a `final` field
refused at start) and validation (`BeanValidator`, a violation not drawn
and sent as `VALIDATION_FAILED`); 9 tests.

Built since: the history in a Spring AI session, Express for a
`contextWindow` under 32k, `components:` pruning, `A2uiConversationView`,
`catalog.document()` (written from an application's test, not by the
build: the schema needs the application's introspection); 13 tests.

Not built, on purpose: an agent package for servers (see above).
