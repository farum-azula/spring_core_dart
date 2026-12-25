## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- **Fixed:** pub.dev lists the package for every platform (Android, iOS, Linux, macOS, web, Windows) and for WebAssembly, on which it already ran. Its main library no longer imports the two libraries that cost it the tags: A2UI's agent package (`antlr4`) and the `video_player` plugin. They are behind two libraries of their own, `a2ui_agent.dart` and `a2ui_basic_widgets.dart`, and the `a2uiCatalog` bean has both, so an application that uses that bean changes nothing. On Windows and Linux, which `video_player` has no player for, `Video` and `AudioPlayer` draw their fallback.
- **Breaking:** an `A2uiCatalog` built in code is given the widgets of A2UI's basic catalog and the format the model writes its surfaces in. The old call still compiles: an `A2uiConversation` of that catalog throws a `StateError` when it is made, which names each part missing and its import (`A2uiConversation.remote` and a conversation with its own `format:` need the widgets only, a catalog used for its `document()` neither).

  ```dart
  // before
  A2uiCatalog(components, mapper);

  // after
  import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
  import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';

  A2uiCatalog(
    components,
    mapper,
    basicWidgets: const A2uiMaterialWidgets(),
    replyFormat: const A2uiAgentReplyFormat(),
  );
  ```

  An `A2uiCatalog` `@Bean` method of the application takes the starter's two beans as parameters, without an import: `A2uiBasicWidgets basicWidgets, A2uiReplyFormat replyFormat`, passed on as `basicWidgets: basicWidgets, replyFormat: replyFormat`.
- **Breaking:** the `format` of an `A2uiConversation` is an `A2uiReplyFormat`: `format: const ExpressFormatFactory()` becomes `format: const A2uiAgentReplyFormat(ExpressFormatFactory())`, with `import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';`.
- **Breaking:** `A2uiAgent`, `InferenceFormatFactory`, `ExpressFormatFactory`, `DirectJsonFormatFactory` and `CatalogConfig` are exported by `package:spring_boot_starter_flutter_ai/a2ui_agent.dart`, not by the main library.
- **Breaking:** `A2uiConversation.defaultFormat` is removed: it is `A2uiAgent.defaultFormat`, `format: const A2uiAgentReplyFormat(A2uiAgent.defaultFormat)`.
- **Added:** `A2uiBasicWidgets`, what builds each component of the basic catalog, by its name: a bean of yours replaces the starter's `a2uiBasicWidgets` (`A2uiMaterialWidgets`), to draw the basic catalog in another design. One that leaves a component out, or names one the basic catalog has not, is a `StateError` that names it.
- **Added:** `A2uiReplyFormat`: a bean of yours replaces the starter's `a2uiReplyFormat` for every conversation, such as `A2uiAgentReplyFormat(ExpressFormatFactory())`. A notation of your own is an `InferenceFormatFactory` of `a2ui_agent` in the same class, `A2uiAgentReplyFormat(MyFormatFactory())`.

## 0.12.5

- **Changed:** the repository is now `farum-azula/spring_dart`; the package's `repository` and the links of its README point there. Nothing in the code changed.

## 0.12.4

- **Changed:** A2UI 0.11 (a2ui_core ^0.11.0, a2ui_agent ^0.7.0, a2ui_flutter ^0.7.0) with the same behaviour as spring_boot_starter_ai. a2ui_flutter 0.7.0 draws with `material_ui` instead of `package:flutter/material.dart`, and the basic `Text` renders simple Markdown (emphasis, strong text, strikethrough, code spans, headings and list items of body text) unless the surface is wrapped in `A2uiMarkdown`.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- A2UI without widgets moves to spring_boot_starter_ai (its library `package:spring_boot_starter_ai/a2ui.dart`), which this starter exports as before, with the AI starter's main library. The catalog's checks, the `spring.ai.a2ui.*` properties, `A2uiAction`, `A2uiBinding`, `A2uiActionHandler`, `A2uiFunction` and `@A2uiFunctionMapping` are the AI starter's; this starter keeps what draws: the widgets of the components, `A2uiConversation`, `A2uiConversationView` and the Flutter basic catalog. `spring.ai.a2ui.enabled` is on unless `false`, which leaves A2UI's beans and code out of the build.
- **Added:** `A2uiConversation.remote(reply, catalog, {conversationId, maxErrorTurns})`: the same conversation and view with the model on a server, behind the AI starter's `A2uiAgent`. `reply` is the AI starter's `A2uiAgentClient.reply` (the HTTP service group `a2ui`, `spring.ai.a2ui.remote-agent.enabled: true`) or any function that answers a turn with the agent's events. The agent issues the conversation's id in its first reply, which `conversationId` keeps and each next turn sends; one the agent no longer knows is a failure entry, and the next turn starts a new conversation. Each turn sends the user's text or the renderer's messages, the data model of the surfaces created with `sendDataModel` and the renderer's capabilities with its `supportedCatalogIds`. The agent checks the model's surfaces, so the conversation does not send it their constraint violations again; it sends the errors the user caused, the other renderer errors, the actions no handler took and the function calls.
- **Added:** `A2uiComponent<T>` is an `A2uiComponentSchema<T>` with a widget builder; `A2uiComponent.of(schema, builder)` draws a schema shared with a server. `A2uiCatalog` takes `schemas:` (components without a widget) and gives `schema`, its `A2uiCatalogSchema`; the starter's catalog takes every `A2uiComponentSchema` bean that is no `A2uiComponent`, and the bean `a2uiCatalogSchema` is the catalog's `schema`. A component without a widget is drawn as an empty box, and the first time it is drawn a warning naming it is logged.
- **Breaking:** `A2uiConversation.defaultInstructions` no longer asks for `sendDataModel`: the conversation appends `A2uiAgent.dataModelInstructions` after the catalog's prompt, whatever the instructions say, so instructions of an application's own teach the data model too.
- **Breaking:** `A2uiCatalog.validate` also reports a media URL of an origin not in `spring.ai.a2ui.media.allowed-origins`, which the conversation then sends the model to correct; the renderer still drew nothing for it.
- **Breaking:** `A2uiConversation.chat` throws a `StateError` on a remote conversation, which has no `ChatClient`.
- The starter no longer lists `json_schema_builder` among its own dependencies; the A2UI packages still bring it.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- An application declares its own A2UI catalog functions: an `A2uiFunction<A, R>` bean (or one in the new `functions:` of `A2uiCatalog`), whose arguments are an `@Introspected` class (their schema in A2UI's types, each field's constraints in its description, the arguments read with the catalog's `ObjectMapper` and checked by its `BeanValidator` before the function runs) and whose value is `R` (or a `Future` of it), its `returnType` inferred from `R`; or `@A2uiFunctionMapping()` on a public method of a bean, which the starter makes the same function (its name, description, return type and callers in the annotation). A surface calls it from its values, checks and actions; with `allowedCallers: AllowedCallers.rendererOrAgent` or `agentOnly` the model may also call it through `callRendererFunction`, and a conversation sends it the answer as the next turn. Arguments refused are `INVALID_FUNCTION_CALL` for the model's call and an `EXPRESSION_ERROR` on a surface; a failure is reported to `FlutterError.reportError` with its stack trace, and the caller gets only the first line of an `A2uiError`'s or an `Exception`'s message, `The function <name> failed.` for an `Error`, never a stack trace (`EXECUTION_ERROR` for the model's call, an `EXPRESSION_ERROR` on a surface). Both prompts list the functions, and the catalog document has them. A name that is no A2UI identifier, two functions of one name, a name of the basic catalog's, arguments that are no `@Introspected` class fail the start; the build (`spring_core_dart_generator`) refuses `@A2uiFunctionMapping` on a non-bean, a method without one required positional `@Introspected` parameter, a `Stream` result and those names, every error in one report. `AllowedCallers`, `A2uiReturnType` and `ValidationResult` are exported; `A2uiCatalog.functions` and `argumentsSchemaOf` give them back. The README's "Functions".
- Breaking: moves to `a2ui_core` 0.10, `a2ui_agent` 0.6 and `a2ui_flutter` 0.6 (the Flutter team's A2UI of 2026-12-01), which an application that pins the three older versions has to follow: a component may now nest function calls to any depth up to A2UI's own limit of 50 (a reply with six nested calls was refused, A2UI's limit being five), a function call nested in the arguments of a `callRendererFunction` is checked as the agent's (every function of the basic catalog is the renderer's alone, so the model's call of one is refused as before).
- Fix: the Express prompt marked the property of an application component that holds a list of children `(static)`, which told the model it could not be a template over the data model, and a property that holds a single child `(static)` instead of `(component ID)`: the two schemas are now A2UI's `ChildList` and `ComponentId` by reference, as the basic catalog writes them (the prompt of `a2ui_agent` tells them from literal values by the name of the reference alone).
- Fix: `A2uiConversation.defaultInstructions` asked for `"sendDataModel": true` on a surface with inputs in JSON notation only, and the Express prompt of `a2ui_agent` never teaches `surface("id", sendDataModel=true)`, so a model answering in Express did not know how to ask for the data model; the instructions now give both notations.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- Docs: the README's JSON examples are pretty-printed.

## 0.11.1

- Fix: `ui.child` (and `ui.children`) throws an `ArgumentError` for data that is no child of the component (its parent's, a component's elsewhere); it drew that component inside this one, its parent recursing into itself.
- An `A2uiActionHandler` of a context class no component has an `@A2uiAction` field of stops the start: it would never run.
- Fix: the start-up errors of `@A2uiBinding` and `@A2uiAction` fields name the class, also of a component given a `name:`, and the one of a data class that is no `@Introspected` class names `A2uiComponent<T>` (it printed an empty name).
- Fix: the `sent` entry of a surface's function call says `function <name>`; it was the message's runtime type, minified in a release web build.
- Docs: the README is a guide: a quick start (the weather card on a local Ollama), then a section per feature (why, examples written both ways, what fails or is refused, the properties, a link to the site's page), every example checked by the analyzer; the example's README is the whole app, with the same catalog built in code. The dartdoc's examples are complete (no `BookCardView`, `...` or `mapper` from nowhere), and its statements that the code contradicted are corrected (constraints go into a property's description; the catalog bean takes the action handlers, the `ObjectMapper` and the validator too; text after an A2UI block starts a new entry; and others).
- Docs: the README's "The tokens a conversation spent": the input, output and total tokens on screen, from a `@ChangeNotifierComponent` that implements `AiMeterRegistry` shown by a `SpringStatelessWidget` (`reset()` for a new conversation), and the same with a `ChangeNotifier` and a model made in code with its own `ObservationRegistry`; what is counted (every model call of the app as its reply ends, not while it streams; a reply cut off is not); a widget test checking the numbers on screen and a `@SpringBootTest` class, on `MockChatModel` replacing the `ChatModel` bean (`respondStream(..., usage:)`), which the AI starter now observes.

## 0.11.0

- The application's own `A2uiCatalog` bean replaces the starter's
  `a2uiCatalog` (`openUrl:`, `locale:`). `A2uiError`,
  `A2uiValidationError` and `A2uiErrorDetail`, the failures a
  conversation reports, are exported.
- **Breaking:** `A2uiComponent.componentName` is removed: a component's
  name came from `Type.toString()`, which a release web build minifies
  (`minified:cb`, dart2wasm `ClassNNN`). The name is now the `name:`
  given or the data class's name from the generated introspection;
  `A2uiCatalog.nameOf(component)` gives it. Action events are named
  after the context class's introspected name too, and handlers are
  found by their context's `Type`.
- **Breaking:** the basic catalog's media components (`Image`, `Video`,
  `AudioPlayer`), which load their URL as soon as they are drawn, are off
  by default: left out of the model's prompt and refused in its replies,
  and drawn as an empty placeholder for any URL. The new property
  `spring.ai.a2ui.media.allowed-origins` (`allowedMediaOrigins:` in code;
  https origins only, empty by default) lets them load the URLs of the
  origins listed (`A2uiCatalog.mediaComponents`,
  `A2uiCatalog.allowedMediaOrigins`).
- **Breaking:** an action reaches an `A2uiActionHandler<C>` only from an
  application component's `@A2uiAction` field of class `C`, run by
  `ui.run`; the same event from any other component (a basic `Button`
  the model wrote) goes to the model. The context is validated first: a
  violation, or a context that cannot be read as `C`, is refused as
  `VALIDATION_FAILED` at `/components/<id>/<field>/event/context`. A
  handler that throws is reported to `FlutterError.reportError` and to
  `processor(handlerFailed: ...)`, which the conversation shows the user
  as a `failure` entry ("The action ReserveEdition failed."), its details
  in an `error` entry, a diagnostic (it was lost before).
- **Breaking:** `A2uiEntryKind.failure`, a new kind: a failure (the
  request failed, an empty reply, the session not read or not saved, an
  action handler that threw), shown by
  `A2uiConversationView` whatever `showDiagnostics` says. Before, it was
  an `error` entry, hidden in release builds.
- **Breaking:** the AI starter's `Image` and `TextInput` are no longer
  re-exported: they clashed with Flutter's `Image` widget
  (`package:flutter/widgets.dart`) and `TextInput` service
  (`package:flutter/services.dart`). Reach them with an import prefix
  (`import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart' as ai;`).
- **Breaking:** `A2uiComponentContext`'s constructor is internal (the
  catalog makes it) and takes a runner of actions instead of an
  `Expando` of them.
- **Breaking:** `A2uiCatalog.processor(outbound: ...)` no longer turns on
  A2UI's unified outbound, which sent `outbound` every action, those an
  app handler had handled too, with the catalog's dispatch token in their
  metadata. `outbound` gets an `ActionMessage` only for the actions no
  handler handled, without the token (as `unhandled` gets them), besides
  each error its surfaces meet and the renderer's function calls.
- **Breaking:** an `@A2uiAction` field's schema takes no key it does not
  name (`additionalProperties: false` on the action and on its event):
  `metadata` the model writes is refused with its reply. A2UI threw on it
  at the tap before, the handler not running, with only a `FlutterError`
  report. An action A2UI still refuses at the tap is `INVALID_ACTION` on
  its surface (the conversation sends it to the model), no longer a
  `FlutterError` report.
- **Breaking:** a component's name (its `name:` or its data class's) that
  is no A2UI identifier (UAX #31) fails the catalog's constructor with a
  `StateError`, and so does a property name of a component that is none
  (a field `amount$`, a `@JsonProperty('display-label')`, a kebab-case
  naming strategy), the message naming the property and its field;
  `Catalog.fromJson(catalog.document())` threw on them later.
- **Breaking:** a component's properties, and an action context's, are
  named as the `ObjectMapper` names them (`@JsonProperty`, then
  `@JsonNaming`, then `spring.json.property-naming-strategy`), in the
  schema and as read. The catalog read a component's properties by
  their Dart names while the schema gave the JSON names: a model writing
  the schema's `display_label` got "label must not be null", and the
  error turns after it. The schema of an action's context ignored the
  mapper's naming strategy, which reads the context: under `SNAKE_CASE`
  the model wrote `extraDays` and the handler got `null`. The errors are
  at the JSON names too (`/components/<id>/display_label`).
- **Fixed:** a reply cut off by a failed request showed the blocks the
  state had refused and at once sent them as an error turn, a second
  request right after a network failure. A reply cut off (cancelled, or
  its request failed) shows and sends nothing it met: the surfaces it
  named are unfinished and report nothing (A2UI's own errors neither,
  such as an expression that fails, nor a component of them first built
  later, off screen in a lazy list) until a complete reply names them
  again; what the user does on them is still reported.
- **Fixed:** `cancel()` dropped the errors waiting to be sent, which were
  never the cancelled reply's own: a value the user had refused on
  another surface while the reply streamed was lost. While a reply
  streams, only what its own surfaces meet waits for its end, and of
  that, what the user did (a value refused as they changed it, an action
  refused as they ran it) is still sent when the reply is cut off.
- **Fixed:** a value of an `@A2uiBinding` field refused as the user
  changed it was reported once per surface: once dropped with a reply
  cut off, the same change was never reported again. Each refused write
  goes to the surface, as each refused tap does, and the conversation
  sends each one to the model: a refusal the user caused is a new action,
  so it starts the count of error turns (`maxErrorTurns`) again.
- **Fixed:** `processor(outbound: ...)` gave an agent elsewhere only the
  blocks the renderer refused: a constraint broken, a refused value or
  action context, `INVALID_ACTION` and A2UI's expression errors reached
  only the surface's `onError`. Each error a surface meets goes to
  `outbound` as an `ErrorMessage`, once (a refused block, which A2UI
  gives both, too); the conversation sends them in its own error turns,
  not twice.
- **Fixed:** an error shown while a reply streamed (the user's, on
  another surface) split the model's text into two entries; the text
  stays in one entry, the error after it.
- **Fixed:** a refusal of a surface that a later block of the same reply
  deleted (or deleted and made again) was still shown and sent.
- Re-exported, so an app lists this package alone:
  `InferenceFormatFactory`, `ExpressFormatFactory`,
  `DirectJsonFormatFactory`, `A2uiRendererError`, `CatalogImplementation`,
  `OpenUrlCallback`.
- `A2uiConversation.cancel()` stops the turn running: its request is
  cancelled, the text so far stays (in the session too), nothing it met
  is shown or sent to the model, not even by a component of it first
  built later, until a complete reply names its surface again; the turns
  queued behind it run, and an error the user caused, meanwhile or
  later, is still sent.
- **Fixed:** the handler of an action in a template list (a `ChildList`
  bound to a data path) got the data of the last item built, not of the
  item tapped: the source and parent data are kept per node instance.
- **Fixed:** a block the A2UI state refused (a value of the wrong type,
  an unknown component or property) was lost when an earlier block of
  the same reply had touched its surface; it is reported at the reply's
  end (unless the surface was replaced). Only the catalog's own checks of
  a component's data are checked again then.
- **Fixed:** data that cannot be made into a component's class (a binding
  to `"nineteen"` for an `int`, a required value missing) threw in the
  widget's build and lost the reply from the history. The component is
  an empty placeholder, each failure is `VALIDATION_FAILED` at
  `/components/<id>/<property>` (in `validate(surface)` too), and the
  reply is in the history before the reply is checked. A component whose
  required child is still on its way waits for it.
- **Fixed:** the catalog, a singleton, kept the errors it had reported
  and the data of the latest components by surface id for good, shared
  between conversations: a second conversation with a surface of the
  same id did not get its errors. That state is each surface's own now,
  held weakly and dropped with the surface.
- **Fixed:** `dispose()` did not cancel the request in flight; it does,
  as `cancel()` does (the text so far goes into the session, which it
  did not before), and may be called twice. (The AI starter's tool loop, in every
  `ChatClient` by default, passes the cancel on to the model's stream at
  its next chunk; the turn itself ends at once.)
- **Fixed:** the history in memory and the session went out of step: an
  empty reply took the user's message out of memory but not out of the
  session (a turn is kept once the model replied, the user's message
  with the reply); a session read that failed was never tried again; a
  session append that failed left the turn in memory but not in the
  session, and said "The turn failed" though the reply was shown. The
  user's message and the reply are appended to the session in one
  `SessionService.appendEvents` (again at the log's new version when
  another writer appended meanwhile), then kept in memory: when the
  session did not save them, neither is kept (no user message left
  without its reply, two in a row in the next prompt), and a `failure`
  entry says "The reply is shown, but the session did not save it ...".
- **Fixed:** the surfaces' data model went into every user message kept
  in the history, which grew without bound; it goes with the latest user
  message only.
- README: the server endpoint that keeps a provider's key must
  authenticate its users and limit their use, or it is an open relay; a
  media origin allowed must have no open redirect and serve no content
  its users upload, since the media players follow redirects.
- `Size` is `dart:ui`'s in a file importing this package; the validation constraint on a length is the core's `Length`, so nothing is hidden for it.
- First version: A2UI components as beans
  (`A2uiComponent<T>` over an `@Introspected` class), the application's
  catalog (`A2uiCatalog`: the components and the basic catalog, the
  schema from the class, `@JsonPropertyDescription` its descriptions),
  surfaces rendered with the typed data of their components; actions
  (`@A2uiAction`, `A2uiActionHandler<C>` with the tapped component's and
  its parent's typed data); bindings (`@A2uiBinding`, `ui.write`) and
  validation of the components' data; `A2uiConversation`, a `ChatClient`
  answering in the catalog's components, its reply streamed (the history
  in a session, Express for a small window, a pruned catalog);
  `A2uiConversationView`; `catalog.document()`.
- **Fixed:** no false `VALIDATION_FAILED` while a reply streams. A
  component whose children have not arrived (a card before its answers)
  is drawn unchecked; what the renderer meets while the reply streams is
  held until the reply is complete, then the reply's surfaces are
  checked again (`A2uiCatalog.validate(surface)`: a surface's components
  as built now) and only what still fails is shown and sent to the model.
- **Fixed:** a correction no longer loops on `INTEGRITY_ERROR` "Surface …
  already exists": a `createSurface` of a surface the conversation sent an
  error about replaces it (the old one deleted, the new one created), and
  `defaultInstructions` say how to correct (`updateComponents` for the same
  surfaceId, or the whole surface again). A block the state refuses no
  longer ends the reply: the blocks after it are read.
- **Fixed:** `components:` prunes the basic catalog's prompt too: the
  guidance and examples that name a component left out go (its "use Row
  and Column", its forms of `TextField`s), and with none of its
  components kept the basic catalog is out of the prompt (no functions,
  no examples).
- **Changed:** `A2uiConversationView` follows the conversation, scrolling
  to the newest entry as entries come and the model's text grows, unless
  the user scrolled up; it shows the entries of what was sent to the model
  and the errors (`sent`, `error`) in debug builds only, or as
  `showDiagnostics` says.
- The example app is the repository's `example/ai_chat` (package
  `ai_chat`); `example/example.dart` is the smallest app, a weather card
  on Ollama, its README showing the catalog built in code.
