/// Generative UI in Spring Boot Flutter apps: the model answers with a
/// sentence and a surface, a small piece of UI made of the app's own
/// widgets. The model writes the surface as data in A2UI, a protocol for
/// agents that describe UI, and the Flutter team's A2UI packages draw it.
///
/// Each component the model may use is an [A2uiComponent] over an
/// `@Introspected` class: the class's fields are what the model fills in,
/// their descriptions and constraints are what the model is told, and the
/// component's builder gets an instance of the class, typed and checked,
/// never a map of JSON. The parts:
///
/// - [A2uiComponent]: one component, a function from its data to a
///   widget.
/// - [A2uiCatalog]: the app's components and A2UI's basic catalog, their
///   schemas for the model, their renderer. The starter makes it as the
///   `a2uiCatalog` bean, of every `A2uiComponent` bean.
/// - [A2uiAction] and [A2uiActionHandler]: what a tap on a component
///   does, handled in the app or sent to the model.
/// - [A2uiBinding]: an input the user sets, written back to the surface's
///   data.
/// - [A2uiFunction] and [A2uiFunctionMapping]: a function the surfaces
///   call from their values, checks and actions, and the model too when
///   it is allowed.
/// - [A2uiConversation]: the turns with a `ChatClient`, which also sends
///   the model the actions and the errors it should know of; or, with
///   [A2uiConversation.remote], with an agent on a server.
/// - [A2uiConversationView]: the widget that shows a conversation.
///
/// ```dart
/// @Introspected()
/// @JsonClassDescription("A card with one city's weather")
/// class WeatherCard {
///   const WeatherCard({required this.city, required this.temperature});
///
///   @NotBlank()
///   final String city;
///
///   @JsonPropertyDescription('The temperature in degrees Celsius')
///   @Min(-90)
///   @Max(60)
///   final int temperature;
/// }
///
/// @Configuration()
/// class WeatherComponents {
///   @Bean()
///   A2uiComponent<WeatherCard> weatherCard() => A2uiComponent(
///     (card, ui) => Text('${card.city}: ${card.temperature} °C'),
///   );
/// }
///
/// @Component()
/// class Assistant {
///   Assistant(ChatClientBuilder builder, A2uiCatalog catalog)
///     : conversation = A2uiConversation(builder.build(), catalog);
///
///   final A2uiConversation conversation;
///
///   @PreDestroy()
///   void close() => conversation.dispose();
/// }
/// ```
///
/// A page shows the `Assistant`'s conversation in an
/// [A2uiConversationView] and passes what the user typed to its `send`.
/// The whole app, with its configuration and a local model: the README's
/// "Quick start".
///
/// Two more libraries hold what the `a2uiCatalog` bean has already and a
/// catalog built in code is given: the widgets of A2UI's basic catalog,
/// `A2uiMaterialWidgets` (an [A2uiBasicWidgets]), in
/// `package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart`, and
/// the formats a model writes its surfaces in, `A2uiAgentReplyFormat` (an
/// [A2uiReplyFormat]), in
/// `package:spring_boot_starter_flutter_ai/a2ui_agent.dart`, with the
/// `A2uiAgent` of a server.
///
/// The catalog without widgets, the actions, bindings and functions
/// (`A2uiCatalogSchema`) are the AI starter's, so a server and an app
/// share one catalog.
///
/// This library also exports the AI starter (`spring_boot_starter_ai`, and
/// its A2UI library `package:spring_boot_starter_ai/a2ui.dart`),
/// the Flutter starter (`spring_boot_starter_flutter`) and the A2UI types
/// its API takes and returns, so an app lists and imports this package
/// alone. Three names are left out: the AI starter's `Image` and
/// `TextInput`, which clash with Flutter's `Image` widget and `TextInput`
/// service (import the AI starter with a prefix for them), and the core's
/// AOP `Advisor` (`Advisor` here is Spring AI's).
library;

// Nothing here, nor behind it, may import a2ui_agent (antlr4) or
// a2ui_flutter's basic_catalog.dart (video_player): pub.dev takes the
// package's platforms and its WebAssembly tag from this library's imports.
// They are behind a2ui_agent.dart and a2ui_basic_widgets.dart, and the
// auto-configuration (test/library_graph_test.dart).

// Of the A2UI packages, the types this package's API takes and returns
// (the others come with the AI starter): an app lists this package alone.
export 'package:a2ui_core/a2ui_core.dart' show AgentToRendererMessage;
export 'package:a2ui_flutter/a2ui_flutter.dart'
    show
        A2uiSurface,
        CatalogImplementation,
        ChildWidgetBuilder,
        ComponentImplementation,
        ComponentProps,
        ComponentWidgetBuilder;
// The AI starter's A2UI without widgets (the catalog's schema, the actions,
// bindings and functions, an agent's client) and the A2UI types
// its API takes and returns: a library of its own in the AI starter.
export 'package:spring_boot_starter_ai/a2ui.dart';
// The AI starter's `Image` (a generated image) and `TextInput` (a decision
// model's input) are hidden: Flutter has an `Image` widget
// (`package:flutter/widgets.dart`) and a `TextInput` service
// (`package:flutter/services.dart`). The AI starter's are reached through
// an import with a prefix:
// `import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart' as ai;`
// then `ai.Image`, `ai.TextInput`.
export 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    hide Image, TextInput;
// The core's AOP `Advisor` is hidden, as in the AI starter: `Advisor`
// here is Spring AI's.
export 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart'
    hide Advisor;

export 'src/a2ui_basic_widgets.dart';
export 'src/a2ui_catalog.dart';
export 'src/a2ui_component.dart';
export 'src/a2ui_conversation.dart';
export 'src/a2ui_conversation_view.dart';
export 'src/a2ui_reply_format.dart';
