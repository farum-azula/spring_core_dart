import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/foundation.dart'
    show ErrorDescription, FlutterError, FlutterErrorDetails, internal;
import 'package:flutter/widgets.dart' show BuildContext, SizedBox, Widget;
import 'package:spring_boot_dart/spring_boot_dart.dart'
    show BeanValidator, ObjectMapper, SpringLog;
import 'package:spring_boot_starter_ai/a2ui.dart'
    show
        A2uiActionHandler,
        A2uiCatalogSchema,
        A2uiComponentSchema,
        A2uiFunction;
import 'package:spring_boot_starter_flutter_ai/src/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_component.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_reply_format.dart';

/// The application's A2UI catalog: its [components], and A2UI's basic
/// catalog beside them (`Row`, `Column`, `List`, `Card`, `Text`,
/// `Button`, `TextField` and the other basic components), for the
/// renderer ([processor]) and the model's prompt. A conversation
/// describes it to the model, checks the model's replies against it and
/// draws the surfaces with it, so all three agree on one set of names and
/// properties.
///
/// What the model is told and what its replies are checked against is
/// the catalog's [schema], the AI starter's `A2uiCatalogSchema` of the
/// same components without their widgets: an agent on a server
/// (`A2uiAgent`) holds the same schema, so the app draws what it writes.
/// This catalog adds the widgets: each component's builder, and the basic
/// catalog's Flutter widgets. A component of [schemas] (a schema without
/// a widget, such as one only a server's model writes for another client)
/// is drawn as nothing, and logged once.
///
/// Each component's schema is its data class's, its properties named as
/// [mapper] names them and mapped to A2UI's types: a `String` a
/// `DynamicString` (a literal, a data binding or a function call), a
/// number a `DynamicNumber`, a `bool` a `DynamicBoolean`, a
/// `List<String>` a `DynamicStringList`, a field of another component's
/// class a `ComponentId`, a list of them a `ChildList`, an `@A2uiAction`
/// field an action, an `@A2uiBinding` field a `DataBinding`, anything
/// else a `DynamicValue`. A2UI's types carry no JSON Schema keywords, so
/// each field's constraints are added to its description
/// (`It must satisfy {"maximum":60}.` for `@Max(60)`); the catalog checks
/// them itself before a component is drawn.
///
/// The basic catalog's media components ([mediaComponents]) load their
/// URL as soon as they are drawn, with no tap: they draw an empty
/// placeholder unless the URL's origin is one of [allowedMediaOrigins]
/// (none by default), and a conversation leaves them out of the model's
/// prompt while there is none.
///
/// The application's [functions] are in the catalog beside its
/// components: what the surfaces call by name from their dynamic values,
/// checks and actions, and, for a function the model may call, what the
/// model asks the renderer to run (see `A2uiFunction`). Their schemas are
/// their arguments' classes', in A2UI's types as a component's properties
/// are.
///
/// With the starter the catalog is a bean, `a2uiCatalog`, made of every
/// `A2uiComponent`, `A2uiActionHandler` and `A2uiFunction` bean (an
/// `A2uiComponentSchema` bean without a widget among [schemas]) and every
/// `@A2uiFunctionMapping` method of a bean, the `ObjectMapper` bean,
/// the `BeanValidator` bean when there is one, its id
/// `spring.ai.a2ui.catalog-id` (by default `spring.ai.a2ui.catalog-url`,
/// else `<spring.application.name>:a2ui/v1`, `app:a2ui/v1` without a
/// name) and its media origins `spring.ai.a2ui.media.allowed-origins`. The
/// `A2uiBasicWidgets` bean draws its basic catalog, and the
/// `A2uiReplyFormat` bean is its [replyFormat]. Its
/// [schema] is the `a2uiCatalogSchema` bean. An `A2uiCatalog` bean of the
/// application replaces it, for the constructor's options that have no
/// property (`openUrl`, `locale`); the `spring.ai.a2ui.*` properties then
/// no longer apply, and the `@A2uiFunctionMapping` methods are not added
/// (the `A2uiFunction` beans are injected as here):
///
/// ```dart
/// @Configuration()
/// class LibraryCatalogConfiguration {
///   @Bean()
///   A2uiCatalog libraryCatalog(
///     List<A2uiComponent<Object>> components,
///     List<A2uiActionHandler<Object>>? handlers,
///     List<A2uiFunction<Object, Object?>>? functions,
///     ObjectMapper mapper,
///     BeanValidator? validator,
///     A2uiBasicWidgets basicWidgets,
///     A2uiReplyFormat replyFormat,
///   ) => A2uiCatalog(
///     components,
///     mapper,
///     handlers: handlers ?? const [],
///     functions: functions ?? const [],
///     validator: validator,
///     basicWidgets: basicWidgets,
///     replyFormat: replyFormat,
///     id: 'library:a2ui/v1',
///     locale: 'en-GB',
///   );
/// }
/// ```
///
/// Built in code, a catalog needs no application, only a mapper that
/// knows the data classes (see [A2uiComponent]), and the two parts that
/// are in libraries apart: the widgets of the basic catalog, to draw
/// surfaces, and the reply format, for a conversation that asks the model
/// itself. A catalog asked for one it was not given throws a `StateError`
/// that names the import (a conversation, every one it lacks at once):
///
/// ```dart
/// import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
/// import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
/// import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
///
/// A2uiCatalog weatherCatalog(
///   List<A2uiComponent<Object>> components,
///   ObjectMapper mapper,
/// ) => A2uiCatalog(
///   components,
///   mapper,
///   basicWidgets: const A2uiMaterialWidgets(),
///   replyFormat: const A2uiAgentReplyFormat(),
/// );
/// ```
///
/// More: the README's "The catalog".
final class A2uiCatalog {
  /// The catalog [id] of [components], their data read with [mapper],
  /// which must know their classes (an introspector with them).
  ///
  /// - [id]: the catalog's id, which the model names in each surface;
  ///   `app:a2ui/v1` by default.
  /// - `basicWidgets`: what the basic catalog's components are drawn with
  ///   (`A2uiMaterialWidgets`, of
  ///   `package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart`).
  ///   Without them the catalog describes itself ([document], [schemaOf])
  ///   and draws nothing: [basic], [processor] and an `A2uiConversation`
  ///   throw a `StateError`.
  /// - `replyFormat`: how a model asked by the app itself writes its
  ///   surfaces (`A2uiAgentReplyFormat`, of
  ///   `package:spring_boot_starter_flutter_ai/a2ui_agent.dart`). Without
  ///   it, an `A2uiConversation` with a `ChatClient` and no `format` of its
  ///   own throws a `StateError`.
  /// - [schemas]: components the model may use that the app has no widget
  ///   of (each drawn as nothing, and logged once).
  /// - [handlers]: the `A2uiActionHandler` of each action context class.
  /// - [functions]: the application's functions (see `A2uiFunction`).
  /// - [validator]: what checks the components' data, the written bindings
  ///   and the actions' contexts; by default a `BeanValidator` of
  ///   [mapper]'s introspector.
  /// - [openUrl]: what opens a link of the basic catalog's `openUrl`
  ///   function; without it, that function fails. Give it only for a
  ///   model you trust, since the model chooses the link.
  /// - [locale]: the basic catalog's locale, `en-US` by default.
  /// - [allowedMediaOrigins]: the origins (`https://host` or
  ///   `https://host:port`) whose URLs the media components load; none by
  ///   default.
  ///
  /// The components are checked by the [schema], and each of these throws
  /// a `StateError`: a data class that is no `@Introspected` class with a
  /// constructor; a name, given or the class's, that is no A2UI identifier
  /// (UAX #31: a letter or `_` first, then letters, digits or `_`); two
  /// components of one name; a property name that is no A2UI identifier
  /// (a `@JsonProperty('display-label')`, a kebab case naming strategy);
  /// an `@A2uiBinding` field that is final; an `@A2uiAction` field whose
  /// type is no `@Introspected` class with a constructor; two action
  /// context classes of one name; two handlers of one context class; a
  /// handler of a class no component has an `@A2uiAction` field of (it
  /// would never run); a function whose name is no A2UI identifier, or is
  /// the name of another function or of a function of the basic catalog;
  /// a function whose arguments are no `@Introspected` class with a
  /// constructor, or have a property name that is no A2UI identifier. An
  /// origin with another scheme, a path, user information, a query or a
  /// fragment (a trailing `/` aside) throws an `ArgumentError`. A failure
  /// of a function or an action handler is reported to
  /// `FlutterError.reportError`.
  A2uiCatalog(
    List<A2uiComponent<Object>> components,
    ObjectMapper mapper, {
    String id = 'app:a2ui/v1',
    this._basicWidgets,
    this._replyFormat,
    List<A2uiComponentSchema<Object>> schemas = const [],
    List<A2uiActionHandler<Object>> handlers = const [],
    List<A2uiFunction<Object, Object?>> functions = const [],
    BeanValidator? validator,
    OpenUrlCallback? openUrl,
    String locale = 'en-US',
    Iterable<String> allowedMediaOrigins = const [],
  }) : components = List.unmodifiable(components),
       schema = A2uiCatalogSchema(
         [...components, ...schemas],
         mapper,
         id: id,
         handlers: handlers,
         functions: functions,
         validator: validator,
         openUrl: openUrl,
         locale: locale,
         allowedMediaOrigins: allowedMediaOrigins,
         reportFailure: _reportFailure,
       ) {
    final widgets = {
      for (final component in components) schema.nameOf(component): component,
    };
    implementation = CatalogImplementation(
      id: id,
      protocolVersion: A2uiProtocolVersion.v1_0,
      components: [
        for (final api in schema.implementation.components.values)
          ComponentImplementation(
            name: api.name,
            schema: api.schema,
            builder: switch (widgets[api.name]) {
              final component? => (context, node, props, buildChild) => _build(
                component,
                context,
                node,
                buildChild,
              ),
              null => _withoutWidget(api.name),
            },
          ),
      ],
      functions: schema.implementation.functions.values.toList(),
    );
  }

  /// The basic catalog's components that load a URL as soon as they are
  /// drawn: off unless [allowedMediaOrigins] has the URL's origin (both
  /// URLs' origins for a `Video` with a `posterUrl`).
  static const mediaComponents = A2uiCatalogSchema.mediaComponents;

  /// The catalog without its widgets: what the model is told of, what its
  /// replies are checked against, and what makes each component's data.
  /// An agent on a server given this schema (`A2uiAgent`) writes what this
  /// catalog draws.
  final A2uiCatalogSchema schema;

  /// The application's components that have a widget, as given
  /// (unmodifiable).
  final List<A2uiComponent<Object>> components;

  /// A2UI's basic catalog: the [schema]'s, which the model is told of, drawn
  /// by the constructor's `basicWidgets`, its media components only for the
  /// URLs of [allowedMediaOrigins]. Throws a [StateError] for a catalog
  /// without `basicWidgets`, or whose `basicWidgets` leave out one of its
  /// components or draw one it has not.
  late final CatalogImplementation basic = _drawnBasic(
    _basicWidgets ?? (throw _builtWithout(const [_CatalogPart.basicWidgets])),
  );

  final A2uiBasicWidgets? _basicWidgets;
  final A2uiReplyFormat? _replyFormat;

  /// How a model the app asks itself writes its surfaces, for an
  /// `A2uiConversation` that names no `format`. Throws a [StateError] for a
  /// catalog without one.
  A2uiReplyFormat get replyFormat =>
      _replyFormat ?? (throw _builtWithout(const [_CatalogPart.replyFormat]));

  /// The format of a conversation that asks the model itself: its own
  /// [format], else [replyFormat]. Throws a [StateError] that names every
  /// part such a conversation needs and the catalog has not, the widgets
  /// too, so that they are added in one go.
  @internal
  A2uiReplyFormat conversationFormat(A2uiReplyFormat? format) {
    final missing = [
      if (_basicWidgets == null) _CatalogPart.basicWidgets,
      if ((format ?? _replyFormat) == null) _CatalogPart.replyFormat,
    ];
    if (missing.isNotEmpty) {
      throw _builtWithout(missing);
    }
    return format ?? replyFormat;
  }

  /// The application's catalog as A2UI's `CatalogImplementation`: each
  /// component of the [schema] with its builder (one of [components], or
  /// nothing for a schema without a widget).
  late final CatalogImplementation implementation;

  // The components without a widget a surface used: each logged once.
  final _withoutWidgets = <String>{};

  static const _log = SpringLog('spring_boot_starter_flutter_ai.a2ui');

  /// The catalog's id: the model names it in each surface it writes (its
  /// `catalogId`).
  String get id => schema.id;

  /// The application's functions, as given (unmodifiable).
  List<A2uiFunction<Object, Object?>> get functions => schema.functions;

  /// What reads the components' data and their actions' contexts, and
  /// names their properties: the schema, what is read back and the paths
  /// of errors use its names (a field's `@JsonProperty`, else its class's
  /// `@JsonNaming`, else the mapper's naming strategy).
  ObjectMapper get mapper => schema.mapper;

  /// What checks the components' data, the values written to their
  /// bindings and the actions' contexts.
  BeanValidator get validator => schema.validator;

  /// The https origins whose URLs the media components ([mediaComponents])
  /// load, each as `https://host` or `https://host:port`; empty (the
  /// default) for no media.
  Set<String> get allowedMediaOrigins => schema.allowedMediaOrigins;

  /// The catalogs a renderer takes: [basic], then [implementation].
  List<CatalogImplementation> get catalogs => [basic, implementation];

  /// The name the model writes for [component], one of [components] (or
  /// of the constructor's `schemas`): its own name, or its data class's
  /// from the generated introspection. Throws an [ArgumentError] for a
  /// component that is not one of this catalog's (the same object).
  ///
  /// The names of the app's own components, which a conversation's
  /// `components` takes to leave the basic catalog out of the prompt:
  ///
  /// ```dart
  /// Set<String> appComponentNames(A2uiCatalog catalog) => {
  ///   for (final component in catalog.components) catalog.nameOf(component),
  /// };
  /// ```
  String nameOf(A2uiComponentSchema<Object> component) =>
      schema.nameOf(component);

  /// A renderer of the catalogs, its messages to the agent to [outbound].
  ///
  /// The action of an application component's `@A2uiAction` field goes to
  /// the `A2uiActionHandler` of that field's class, with the typed context
  /// (checked by the [validator] first) and the event, and nowhere else;
  /// any other action (one without a handler, or of a basic component),
  /// without the catalog's own metadata, goes to [unhandled] (the
  /// conversation sends it to the model) and, as an `ActionMessage`, to
  /// [outbound]. A handler that fails is reported to
  /// `FlutterError.reportError` and to [handlerFailed]. Also to [outbound],
  /// as an `ErrorMessage`, each error a surface meets (a failure of a
  /// component's data once, an error the user causes each time): a block
  /// the renderer could not take, a constraint a component's data breaks,
  /// data that cannot be read as its class, a value or an action's context
  /// refused, an action A2UI refused (`INVALID_ACTION`), an A2UI
  /// expression that failed; and the renderer's function calls to the
  /// agent. An agent elsewhere (see [document]) gets all it is sent from
  /// [outbound] alone.
  ///
  /// What the processor's surfaces are sent is theirs: another processor
  /// (another conversation) with a surface of the same id reports its own
  /// errors, and a surface's state goes with it. The caller disposes the
  /// processor.
  ///
  /// ```dart
  /// MessageProcessor<ComponentImplementation> agentRenderer(
  ///   A2uiCatalog catalog,
  ///   void Function(Object? json) sendToAgent,
  /// ) => catalog.processor(
  ///   outbound: (message) => sendToAgent(message.toJson()),
  ///   handlerFailed: (action, error) =>
  ///       debugPrint('The action ${action.name} failed: $error'),
  /// );
  /// ```
  ///
  /// More, with a page that renders an agent's surfaces: the README's "An
  /// agent elsewhere".
  MessageProcessor<ComponentImplementation> processor({
    void Function(RendererToAgentMessage message)? outbound,
    void Function(A2uiRendererAction action)? unhandled,
    void Function(A2uiRendererAction action, Object error)? handlerFailed,
  }) => schema.processorOf(
    catalogs,
    outbound: outbound,
    unhandled: unhandled,
    handlerFailed: handlerFailed,
  );

  /// Whether [error] is one this catalog sent to a surface for a
  /// component's data (a constraint it breaks, or data that cannot be read
  /// as its class): an error [validate] checks again. A conversation
  /// checks these again at the end of a reply instead of reporting them.
  @internal
  bool isViolation(A2uiRendererError error) => schema.isViolation(error);

  /// Whether [error] is one this catalog sent to a surface for what the
  /// user did: a value of an `@A2uiBinding` field refused as they changed
  /// it, an action refused as they ran it (its context, or
  /// `INVALID_ACTION`). Each change or tap is checked anew. A conversation
  /// reports these also on a surface a cut-off reply left unfinished.
  @internal
  bool isUsersDoing(A2uiRendererError error) => schema.isUsersDoing(error);

  /// The constraints the application's components on [surface] break as
  /// the surface is built now, and the URLs of its basic media components
  /// of origins not allowed (see `A2uiCatalogSchema.validate`). Each
  /// component's data is made from the surface's components and data
  /// model, as the renderer makes it, and checked by the [validator]. The
  /// result has one `VALIDATION_FAILED` error per violation, at the
  /// component's property (the error the renderer sends to the surface);
  /// one per property whose data cannot be read as the component's class
  /// (a binding to "nineteen" for an `int`, a required value missing); and
  /// one at the component when its class's constructor fails. A component
  /// whose children have not all arrived is not checked, nor is one the
  /// surface's root does not reach.
  ///
  /// A component checked while the model's reply streams may break a
  /// constraint only for a moment (a card before its editions, a text not
  /// yet written), so the conversation checks its surfaces again with
  /// this once the reply is complete. The errors returned are the
  /// caller's to report: a build of the component does not send them to
  /// the surface again.
  ///
  /// ```dart
  /// void logViolations(
  ///   A2uiCatalog catalog,
  ///   SurfaceModel<ComponentImplementation> surface,
  /// ) {
  ///   for (final error in catalog.validate(surface)) {
  ///     debugPrint('${error.path}: ${error.message}');
  ///   }
  /// }
  /// ```
  List<A2uiRendererError> validate(
    SurfaceModel<ComponentImplementation> surface,
  ) => schema.validate(surface);

  /// The application's catalog as A2UI's catalog document (the catalog's
  /// id and each of its components' schema; the basic catalog is not in
  /// it), for an agent elsewhere (a server that prompts the model), the
  /// same as [schema]'s. Its names are A2UI identifiers (or the catalog
  /// would have failed at start), so it reads back with A2UI's
  /// `Catalog.fromJson`. The app renders the agent's surfaces with
  /// [processor], its `outbound` sending the agent the actions no handler
  /// handled and every error its surfaces meet.
  ///
  /// ```dart
  /// void writeCatalogDocument(A2uiCatalog catalog) =>
  ///     File('lib/resources/a2ui/catalog.json')
  ///       ..createSync(recursive: true)
  ///       ..writeAsStringSync(
  ///         const JsonEncoder.withIndent('  ').convert(catalog.document()),
  ///       );
  /// ```
  ///
  /// The test that calls it, in both forms: the README's "Testing".
  Map<String, Object?> document() => schema.document();

  /// The JSON schema of [component]'s properties, in A2UI's types: what
  /// the model is told of it. Throws an [ArgumentError] for a component
  /// that is not one of this catalog's.
  Map<String, Object?> schemaOf(A2uiComponentSchema<Object> component) =>
      schema.schemaOf(component);

  /// The JSON schema of [function]'s arguments, in A2UI's types: what the
  /// model is told of them. Throws an [ArgumentError] for a function that
  /// is not one of this catalog's (the same object).
  Map<String, Object?> argumentsSchemaOf(
    A2uiFunction<Object, Object?> function,
  ) => schema.argumentsSchemaOf(function);

  // The widget of [node], a component of [component]: its data made from
  // the node's properties and checked, or an empty placeholder when it
  // cannot be made or breaks a constraint (each failure sent to the
  // surface).
  Widget _build(
    A2uiComponent<Object> component,
    BuildContext context,
    ComponentNode<ComponentImplementation> node,
    ChildWidgetBuilder buildChild,
  ) {
    final data = schema.dataOf(node);
    if (data == null) {
      return const SizedBox.shrink();
    }
    return component.build(
      data,
      A2uiComponentContext(
        context,
        buildChild,
        schema,
        owner: data,
        parent: schema.parentOf(node),
      ),
    );
  }

  // The builder of the component [name] the app has no widget of: an
  // empty placeholder, the first use logged.
  ComponentWidgetBuilder _withoutWidget(String name) =>
      (context, node, props, buildChild) {
        if (_withoutWidgets.add(name)) {
          _log.warning(
            'The A2UI component $name has no widget: the catalog has its '
            'schema but no A2uiComponent<$name>, so it is drawn as '
            'nothing. Add an A2uiComponent bean of its data class (or '
            'A2uiComponent.of its schema) to draw it.',
          );
        }
        return const SizedBox.shrink();
      };

  // The schema's basic catalog with the builders of [widgets]: its id, its
  // functions and its components' schemas are those the model is told of,
  // whatever draws them. A component without a widget would be a surface
  // drawn with a hole, and a widget of no component one never drawn.
  CatalogImplementation _drawnBasic(A2uiBasicWidgets widgets) {
    final basic = schema.basic;
    final builders = widgets.builders;
    final missing = basic.components.keys.where(
      (name) => !builders.containsKey(name),
    );
    final unknown = builders.keys.where(
      (name) => !basic.components.containsKey(name),
    );
    if (missing.isNotEmpty || unknown.isNotEmpty) {
      throw StateError(
        [
          'The basicWidgets of the A2uiCatalog $id (${widgets.runtimeType}) '
              "are not those of A2UI's basic catalog.",
          if (missing.isNotEmpty)
            'They have no builder of ${missing.join(', ')}, which the model '
                'is told of.',
          if (unknown.isNotEmpty)
            'The basic catalog has no ${unknown.join(', ')}: a component of '
                'your own is an A2uiComponent.',
        ].join(' '),
      );
    }
    return CatalogImplementation(
      id: basic.id,
      components: [
        for (final api in basic.components.values)
          ComponentImplementation(
            name: api.name,
            schema: api.schema,
            allowedParents: api.allowedParents,
            allowedChildren: api.allowedChildren,
            builder: _guardingMedia(api.name, builders[api.name]!),
          ),
      ],
      functions: basic.functions.values.toList(),
      themeSchema: basic.themeSchema,
      schemaId: basic.schemaId,
      title: basic.title,
      description: basic.description,
      protocolVersion: basic.protocolVersion,
      instructions: basic.instructions,
      schemaDialect: basic.schemaDialect,
      definitions: basic.definitions,
    );
  }

  // The [builder] of the basic component [name]; of a media component, only
  // for the URLs of the allowed origins.
  ComponentWidgetBuilder _guardingMedia(
    String name,
    ComponentWidgetBuilder builder,
  ) => mediaComponents.contains(name)
      ? (context, node, props, buildChild) => schema.mayDraw(name, props)
            ? builder(context, node, props, buildChild)
            : const SizedBox.shrink()
      : builder;

  // The error of a catalog asked for the [parts] it was built without: what
  // each is, and the code that gives them.
  StateError _builtWithout(List<_CatalogPart> parts) => StateError(
    [
      'The A2uiCatalog $id was built without '
          '${parts.map((part) => '${part.name} (${part.what})').join(' and ')}. '
          'A catalog built in code is given them:',
      for (final part in parts)
        "import 'package:spring_boot_starter_flutter_ai/${part.library}';",
      'A2uiCatalog(..., '
          '${parts.map((part) => '${part.name}: ${part.value}').join(', ')})',
      'An A2uiCatalog @Bean method is given the beans as its parameters '
          '(${parts.map((part) => '${part.type} ${part.name}').join(', ')}), '
          'and the a2uiCatalog bean of the starter has them.',
    ].join('\n'),
  );

  // A failure of an application's function or action handler, as Flutter
  // reports errors.
  static void _reportFailure(Object error, StackTrace stack, String context) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'spring_boot_starter_flutter_ai',
          context: ErrorDescription(context),
        ),
      );
}

// A part of a catalog that is in a library apart: the constructor's
// argument of its name, and where the starter's own is.
enum _CatalogPart {
  basicWidgets(
    what: "what draws the components of A2UI's basic catalog",
    type: 'A2uiBasicWidgets',
    library: 'a2ui_basic_widgets.dart',
    value: 'const A2uiMaterialWidgets()',
  ),
  replyFormat(
    what: 'how the model of an A2uiConversation writes its surfaces',
    type: 'A2uiReplyFormat',
    library: 'a2ui_agent.dart',
    value: 'const A2uiAgentReplyFormat()',
  );

  const _CatalogPart({
    required this.what,
    required this.type,
    required this.library,
    required this.value,
  });

  final String what;
  final String type;
  final String library;
  final String value;
}
