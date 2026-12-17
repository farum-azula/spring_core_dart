import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:json_schema_builder/json_schema_builder.dart' show Schema;
import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        BeanValidator,
        ConstraintViolation,
        IntrospectedParameter,
        Introspection,
        JsonMappingException,
        JsonNaming,
        JsonProperty,
        JsonSchemaGenerator,
        ListType,
        MapType,
        ObjectMapper,
        SetType,
        SpringLog,
        TypeInfo;
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_actions.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_component_schema.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_function.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart'
    show DefaultToolExecutionExceptionProcessor;

/// The application's A2UI catalog without a UI toolkit: its [components],
/// and A2UI's basic catalog beside them ([basic]: `Row`, `Column`, `List`,
/// `Card`, `Text`, `Button`, `TextField` and the other basic components),
/// for the model's prompt and the checks of its replies. An agent on a
/// server (`A2uiAgent`) describes it to the model and checks the replies
/// against it; a client draws the surfaces with the same names and
/// properties (the Flutter AI starter's `A2uiCatalog` holds one of these).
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
/// (`It must satisfy {"maximum":60}.` for `@Max(60)`); [validate] checks
/// them on a surface.
///
/// The basic catalog's media components ([mediaComponents]) load their
/// URL as soon as they are drawn, with no tap: a URL whose origin is not
/// one of [allowedMediaOrigins] (none by default) is refused by
/// [validate], and an agent leaves them out of the model's prompt while
/// there is none. A catalog document marks the URL properties of its own
/// components with [urlKeyword] (`"x-a2ui-url": "media"` for what a
/// renderer loads, `"link"` for what it opens: spring_boot_starter_telegram's
/// photos, files and links), and they are checked the same way, against
/// [allowedMediaOrigins] and [allowedLinkOrigins] (none by default).
///
/// The application's [functions] are in the catalog beside its
/// components: what the surfaces call by name from their dynamic values,
/// checks and actions, and, for a function the model may call, what the
/// model asks the renderer to run (see [A2uiFunction]). Their schemas are
/// their arguments' classes', in A2UI's types as a component's properties
/// are.
///
/// With the starter (`spring.ai.a2ui.enabled: true`) the catalog is a
/// bean, `a2uiCatalogSchema`, made of every [A2uiComponentSchema],
/// [A2uiActionHandler] and [A2uiFunction] bean and every
/// `@A2uiFunctionMapping` method of a bean, the `ObjectMapper` bean, the
/// `BeanValidator` bean when there is one, its id
/// `spring.ai.a2ui.catalog-id` (else `spring.ai.a2ui.catalog-url`, else
/// `<spring.application.name>:a2ui/v1`) and its media origins
/// `spring.ai.a2ui.media.allowed-origins`. An `A2uiCatalogSchema` bean of
/// the application replaces it:
///
/// ```dart
/// // Declarative: the components are beans, the starter makes the catalog.
/// @Configuration()
/// class WeatherComponents {
///   @Bean()
///   A2uiComponentSchema<WeatherCard> weatherCard() =>
///       const A2uiComponentSchema();
/// }
///
/// // Programmatic: a catalog of its own, its mapper knowing the classes.
/// A2uiCatalogSchema weatherCatalog(ObjectMapper mapper) => A2uiCatalogSchema(
///   const [A2uiComponentSchema<WeatherCard>()],
///   mapper,
///   id: 'weather:a2ui/v1',
/// );
/// ```
///
/// More: the README's "A2UI".
final class A2uiCatalogSchema {
  /// The catalog [id] of [components], their data read with [mapper],
  /// which must know their classes (an introspector with them).
  ///
  /// - [id]: the catalog's id, which the model names in each surface;
  ///   `app:a2ui/v1` by default.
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
  /// - [allowedLinkOrigins]: the origins whose URLs the properties a
  ///   catalog document marks `"x-a2ui-url": "link"` may hold; none by
  ///   default.
  /// - [reportFailure]: where a failure of an application's function or
  ///   action handler goes, with its stack trace and what was running
  ///   (`while running the A2UI function lateFee`); the log by default.
  ///   The Flutter AI starter gives `FlutterError.reportError`.
  ///
  /// The components are checked here, and each of these throws a
  /// `StateError`: a data class that is no `@Introspected` class with a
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
  /// fragment (a trailing `/` aside) throws an `ArgumentError`.
  A2uiCatalogSchema(
    List<A2uiComponentSchema<Object>> components,
    this.mapper, {
    this.id = 'app:a2ui/v1',
    List<A2uiActionHandler<Object>> handlers = const [],
    List<A2uiFunction<Object, Object?>> functions = const [],
    BeanValidator? validator,
    OpenUrlCallback? openUrl,
    String locale = 'en-US',
    Iterable<String> allowedMediaOrigins = const [],
    Iterable<String> allowedLinkOrigins = const [],
    void Function(Object error, StackTrace stack, String context)?
    reportFailure,
  }) : components = List.unmodifiable(components),
       functions = List.unmodifiable(functions),
       validator =
           validator ?? BeanValidator(introspector: mapper.introspector),
       allowedMediaOrigins = Set.unmodifiable(
         allowedMediaOrigins.map(
           (origin) => _origin(
             origin,
             'allowedMediaOrigins (spring.ai.a2ui.media.allowed-origins)',
           ),
         ),
       ),
       allowedLinkOrigins = Set.unmodifiable(
         allowedLinkOrigins.map(
           (origin) => _origin(
             origin,
             'allowedLinkOrigins (spring.ai.a2ui.links.allowed-origins)',
           ),
         ),
       ),
       _reportFailure = reportFailure ?? _logFailure,
       basic = BasicCatalog.v1_0(openUrl: openUrl, locale: locale) {
    for (final component in components) {
      final introspection = mapper.introspector.forType(component.dataType);
      if (introspection == null || introspection.constructor == null) {
        throw StateError(
          'The data of the A2uiComponent<${component.dataType}>'
          '${component.name == null ? '' : ' "${component.name}"'} is no '
          '@Introspected class with a constructor',
        );
      }
      final entry = _Component(
        component,
        component.name ?? introspection.className,
        introspection,
      );
      if (!isValidUax31Identifier(entry.name)) {
        final whose = component.name == null
            ? "; it is its data class's name: give the component another "
                  'with name:'
            : '';
        throw StateError(
          'The A2uiComponent name "${entry.name}" is no A2UI identifier '
          '(UAX #31: a letter or "_" first, then letters, digits or "_")'
          '$whose',
        );
      }
      if (_byName.containsKey(entry.name)) {
        throw StateError('Two A2uiComponent beans are named ${entry.name}');
      }
      _entries[component] = entry;
      _byType[component.dataType] = entry;
      _byName[entry.name] = entry;
    }
    _byName.values.forEach(_checkFields);
    for (final handler in handlers) {
      final type = handler.contextType;
      final name = mapper.introspector.forType(type)?.className ?? '$type';
      if (_handlers.containsKey(type)) {
        throw StateError('Two A2uiActionHandler beans handle $name');
      }
      // A handler of a context no component's action has would never run.
      if (!_contexts.containsKey(type)) {
        throw StateError(
          'The A2uiActionHandler of $name handles no action: no component '
          'of the catalog has an @A2uiAction field of class $name',
        );
      }
      _handlers[type] = handler;
    }
    functions.forEach(_checkFunction);
    implementation = Catalog<ComponentApi, FunctionImplementation>(
      id: id,
      protocolVersion: A2uiProtocolVersion.v1_0,
      components: [
        for (final entry in _byName.values)
          ComponentApi(
            name: entry.name,
            schema: Schema.fromMap(_checkedSchema(entry)),
          ),
      ],
      functions: [
        for (final entry in _functions.values)
          _CatalogFunction(
            name: entry.function.name,
            argumentSchema: Schema.fromMap(entry.schema),
            returnType: entry.returnType,
            description: entry.function.description ?? entry.description,
            allowedCallers:
                entry.function.allowedCallers == AllowedCallers.rendererOnly
                ? null
                : entry.function.allowedCallers,
            run: (args) => _execute(entry, args),
          ),
      ],
    );
  }

  /// The basic catalog's components that load a URL as soon as they are
  /// drawn: refused unless [allowedMediaOrigins] has the URL's origin (both
  /// URLs' origins for a `Video` with a `posterUrl`).
  static const mediaComponents = {'Image', 'Video', 'AudioPlayer'};

  /// The JSON Schema keyword with which a catalog document marks a
  /// property of its component that holds a URL: `"x-a2ui-url": "media"`
  /// for one a renderer loads as soon as it draws it (a photo, a file),
  /// checked against [allowedMediaOrigins]; any other value (`"link"`)
  /// for one it opens (a button's link, a link in a text), checked
  /// against [allowedLinkOrigins]. The keyword may be on a property of an
  /// object, or of the items of an array, at any depth. A value with no
  /// scheme and no host (a file id of the renderer's own) is no URL, and
  /// passes.
  ///
  /// ```json
  /// "photo": {
  ///   "$ref": "common_types.json#/$defs/DynamicString",
  ///   "x-a2ui-url": "media"
  /// }
  /// ```
  static const urlKeyword = 'x-a2ui-url';

  // The URL properties of each media component.
  static const _mediaUrls = {
    'Image': ['url'],
    'Video': ['url', 'posterUrl'],
    'AudioPlayer': ['url'],
  };

  // The extension of an action's metadata that names the dispatch of an
  // application component's action, so its handler knows the component.
  static const _dispatchKey = 'springA2uiDispatch';

  // A2UI's code of an action it refuses to send.
  static const _invalidActionCode = 'INVALID_ACTION';

  static const _log = SpringLog('spring_boot_starter_ai.a2ui');

  /// The catalog's id: the model names it in each surface it writes (its
  /// `catalogId`).
  final String id;

  /// The application's components, as given (unmodifiable).
  final List<A2uiComponentSchema<Object>> components;

  /// The application's functions, as given (unmodifiable).
  final List<A2uiFunction<Object, Object?>> functions;

  /// What reads the components' data and their actions' contexts, and
  /// names their properties: the schema, what is read back and the paths
  /// of errors use its names (a field's `@JsonProperty`, else its class's
  /// `@JsonNaming`, else the mapper's naming strategy).
  final ObjectMapper mapper;

  /// What checks the components' data, the values written to their
  /// bindings and the actions' contexts.
  final BeanValidator validator;

  /// The https origins whose URLs the media components ([mediaComponents])
  /// load, each as `https://host` or `https://host:port`; empty (the
  /// default) for no media.
  final Set<String> allowedMediaOrigins;

  /// The https origins whose URLs the properties a catalog document marks
  /// as links ([urlKeyword]) may hold, each as `https://host` or
  /// `https://host:port`; empty (the default) for no links.
  final Set<String> allowedLinkOrigins;

  /// A2UI's basic catalog, v1.0: its components' schemas and its
  /// functions.
  final Catalog<ComponentApi, FunctionImplementation> basic;

  /// The application's catalog as A2UI's `Catalog`: each of [components]
  /// with its schema, each of [functions] with its arguments' schema and
  /// what runs it.
  late final Catalog<ComponentApi, FunctionImplementation> implementation;

  final void Function(Object error, StackTrace stack, String context)
  _reportFailure;

  final _entries = Map<A2uiComponentSchema<Object>, _Component>.identity();
  final _byType = <Type, _Component>{};
  final _byName = <String, _Component>{};
  final _handlers = <Type, A2uiActionHandler<Object>>{};
  final _contexts = <Type, _Context>{};
  final _functions = <String, _Function>{};
  // What each built object is: the node of a component's data, the parent
  // data of a child node, the action of a context, the writable bindings
  // of a data object's @A2uiBinding fields with the values they had. All
  // held weakly, with the objects they describe.
  final _nodes = Expando<ComponentNode<ComponentApi>>('A2UI node');
  final _parents = Expando<Object>('A2UI parent');
  final _actions = Expando<_Action>('A2UI action');
  final _bindings = Expando<Map<String, (WritableBinding<Object?>, Object?)>>(
    'A2UI bindings',
  );
  // Each surface's own: the errors sent to it, the actions in flight.
  final _surfaces = Expando<_SurfaceState>('A2UI surface');
  // The properties each component's schema marks as URLs (urlKeyword).
  final _markedUrls = Expando<List<_MarkedUrl>>('A2UI marked URLs');
  // The errors this catalog's checks of a component's data sent.
  final _violations = Expando<bool>('A2UI violation');
  // The errors this catalog sent for what the user did: a value refused
  // as they changed it, an action refused as they ran it.
  final _usersDoing = Expando<bool>('A2UI error of the user');
  // The JSON name of each property of a class, by its Dart name.
  final _jsonNames = Map<Introspection<Object>, Map<String, String>>.identity();
  // The schemas of the components' classes and their actions' contexts,
  // their properties named as the mapper names them.
  late final _schemas = JsonSchemaGenerator(
    introspector: mapper.introspector,
    namingStrategy: mapper.namingStrategy,
  );
  var _dispatches = 0;

  /// The catalogs a headless renderer takes: [basic], then
  /// [implementation].
  List<Catalog<ComponentApi, FunctionImplementation>> get catalogs => [
    basic,
    implementation,
  ];

  /// The name the model writes for [component], one of [components]: its
  /// own name, or its data class's from the generated introspection.
  /// Throws an [ArgumentError] for a component that is not one of this
  /// catalog's (the same object).
  ///
  /// ```dart
  /// Set<String> appComponentNames(A2uiCatalogSchema catalog) => {
  ///   for (final component in catalog.components) catalog.nameOf(component),
  /// };
  /// ```
  String nameOf(A2uiComponentSchema<Object> component) =>
      (_entries[component] ??
              (throw ArgumentError.value(
                component,
                'component',
                'is not a component of this catalog',
              )))
          .name;

  /// Whether a component of the catalog is named [name].
  bool hasComponent(String name) => _byName.containsKey(name);

  /// A renderer of [catalogs] (this catalog's, or a UI toolkit's
  /// implementations of them), its messages to the agent to [outbound].
  ///
  /// The action of an application component's `@A2uiAction` field goes to
  /// the `A2uiActionHandler` of that field's class, with the typed context
  /// (checked by the [validator] first) and the event, and nowhere else;
  /// any other action (one without a handler, or of a basic component),
  /// without the catalog's own metadata, goes to [unhandled] (a
  /// conversation sends it to the model) and, as an `ActionMessage`, to
  /// [outbound]. A handler that fails is reported (see the constructor's
  /// `reportFailure`) and to [handlerFailed]. Also to [outbound], as an
  /// `ErrorMessage`, each error a surface meets (a failure of a
  /// component's data once, an error the user causes each time): a block
  /// the renderer could not take, a constraint a component's data breaks,
  /// data that cannot be read as its class, a value or an action's context
  /// refused, an action A2UI refused (`INVALID_ACTION`), an A2UI
  /// expression that failed; and the renderer's function calls to the
  /// agent.
  ///
  /// What the processor's surfaces are sent is theirs: another processor
  /// with a surface of the same id reports its own errors, and a surface's
  /// state goes with it. The caller disposes the processor.
  ///
  /// ```dart
  /// MessageProcessor<ComponentApi> headlessRenderer(
  ///   A2uiCatalogSchema catalog,
  ///   void Function(Object? json) sendToAgent,
  /// ) => catalog.processorOf(
  ///   catalog.catalogs,
  ///   outbound: (message) => sendToAgent(message.toJson()),
  /// );
  /// ```
  MessageProcessor<C> processorOf<C extends ComponentApi>(
    List<Catalog<C, FunctionImplementation>> catalogs, {
    void Function(RendererToAgentMessage message)? outbound,
    void Function(A2uiRendererAction action)? unhandled,
    void Function(A2uiRendererAction action, Object error)? handlerFailed,
  }) {
    // A block the processor refuses goes to [outbound] and to its surface
    // both: what went to [outbound] is not sent again from the surface.
    final sent = Expando<bool>('A2UI error sent');
    // Not A2UI's unified outbound, which sends every action, the handled
    // ones too, with the dispatch's token: only the unhandled ones go.
    final processor = MessageProcessor<C>(
      catalogs: catalogs,
      defaultVersion: A2uiProtocolVersion.v1_0,
      outboundListener: outbound == null
          ? null
          : (message) {
              if (message is ErrorMessage) {
                sent[message.error] = true;
              }
              outbound(message);
            },
    );
    final surfaces = <String, SurfaceModel<C>>{};
    processor.model.onSurfaceCreated.subscribe((surface) {
      surfaces[surface.id] = surface;
      if (outbound != null) {
        surface.onError.subscribe((error) {
          if (!(sent[error] ?? false)) {
            outbound(ErrorMessage(version: _versionOf(surface), error: error));
          }
        });
      }
    });
    processor.model.onSurfaceDeleted.subscribe((surfaceId) {
      if (surfaces.remove(surfaceId) case final surface?) {
        _surfaces[surface] = null;
      }
    });
    processor.model.onAction.subscribe((action) {
      final surface = surfaces[action.surfaceId];
      if (surface != null && _handle(surface, action, handlerFailed)) {
        return;
      }
      final forwarded = _withoutDispatch(action);
      unhandled?.call(forwarded);
      outbound?.call(
        ActionMessage(version: _versionOf(surface), action: forwarded),
      );
    });
    return processor;
  }

  // The wire version of what goes to the agent about [surface]: its own,
  // or 1.0.
  static String _versionOf(SurfaceModel<ComponentApi>? surface) =>
      A2uiProtocolVersion.tryParseSemVer(
        surface?.protocolVersion ?? '',
      )?.jsonValue ??
      A2uiProtocolVersion.v1_0.jsonValue;

  /// Whether [error] is one this catalog sent to a surface for a
  /// component's data (a constraint it breaks, or data that cannot be read
  /// as its class): an error [validate] checks again. A conversation
  /// checks these again at the end of a reply instead of reporting them.
  bool isViolation(A2uiRendererError error) => _violations[error] ?? false;

  /// Whether [error] is one this catalog sent to a surface for what the
  /// user did: a value of an `@A2uiBinding` field refused as they changed
  /// it, an action refused as they ran it (its context, or
  /// `INVALID_ACTION`). Each change or tap is checked anew. A conversation
  /// reports these also on a surface a cut-off reply left unfinished.
  bool isUsersDoing(A2uiRendererError error) => _usersDoing[error] ?? false;

  _SurfaceState _stateOf(SurfaceModel<ComponentApi> surface) =>
      _surfaces[surface] ??= _SurfaceState();

  // Runs [action]'s handler: an action of an application component's
  // @A2uiAction field (dispatched by `ui.run`), of that field's context
  // class, which has a handler. False for any other.
  bool _handle(
    SurfaceModel<ComponentApi> surface,
    A2uiRendererAction action,
    void Function(A2uiRendererAction action, Object error)? failed,
  ) {
    final token = switch (action.metadata) {
      {'extensions': {_dispatchKey: final String token}} => token,
      _ => null,
    };
    final dispatched = token == null
        ? null
        : _stateOf(surface).dispatching.remove(token);
    if (dispatched == null ||
        dispatched.node.componentId != action.sourceComponentId ||
        dispatched.context.name != action.name) {
      return false;
    }
    final handler = _handlers[dispatched.context.type];
    if (handler == null) {
      return false;
    }
    final at =
        '/components/${action.sourceComponentId}/${dispatched.field}'
        '/event/context';
    final Object context;
    try {
      context = _read(
        action.context,
        dispatched.context.introspection.classType,
      );
    } on Object catch (error) {
      _refuse(
        surface,
        path: at,
        message: '${dispatched.field} context: ${_unreadable(error)}',
      );
      return true;
    }
    final violations = validator.validateObject(context);
    if (violations.isNotEmpty) {
      for (final violation in violations) {
        final property = _jsonPath(
          dispatched.context.introspection,
          violation.propertyPath,
        );
        _refuse(
          surface,
          path: '$at/${property.replaceAll('.', '/')}',
          message: '$property ${violation.message}',
        );
      }
      return true;
    }
    final event = A2uiActionEvent(
      action.name,
      action.surfaceId,
      action.sourceComponentId,
      source: dispatched.source,
      parent: _parents[dispatched.node],
    );
    void report(Object error, StackTrace stack) {
      _reportFailure(
        error,
        stack,
        'while handling the A2UI action ${action.name}',
      );
      failed?.call(_withoutDispatch(action), error);
    }

    unawaited(
      Future.sync(() => handler.handle(context, event)).then<void>(
        (_) {},
        onError: report,
      ),
    );
    return true;
  }

  // [action] without the dispatch's extension, as the model may see it.
  static A2uiRendererAction _withoutDispatch(A2uiRendererAction action) {
    final extensions = action.metadata?['extensions'];
    if (extensions is! Map || !extensions.containsKey(_dispatchKey)) {
      return action;
    }
    final rest = {
      for (final MapEntry(:key, :value) in extensions.entries)
        if (key != _dispatchKey) '$key': value,
    };
    return A2uiRendererAction(
      name: action.name,
      surfaceId: action.surfaceId,
      sourceComponentId: action.sourceComponentId,
      timestamp: action.timestamp,
      context: action.context,
      userMessage: action.userMessage,
      catalogId: action.catalogId,
      metadata: rest.isEmpty ? null : {'extensions': rest},
    );
  }

  // What runs the action of the context [context]: the action of the
  // component that built it, its dispatch named in the action's metadata.
  // An action A2UI refuses to send is INVALID_ACTION on its surface.
  void Function()? _runner(Object context) {
    final action = _actions[context];
    if (action == null) {
      return null;
    }
    return () {
      final surface = action.node.context?.surface;
      if (surface == null) {
        return;
      }
      final dispatching = _stateOf(surface).dispatching;
      final token = '${++_dispatches}';
      dispatching[token] = action;
      unawaited(
        Future.sync(
              () => action.run(
                ActionDispatchOptions(
                  metadata: {
                    'extensions': {_dispatchKey: token},
                  },
                ),
              ),
            )
            .then<void>(
              (_) {},
              onError: (Object error) => _refuseUsers(
                surface,
                A2uiRendererError(
                  code: _invalidActionCode,
                  surfaceId: surface.id,
                  message:
                      'The action ${action.context.name} of '
                      "'${action.node.componentId}' could not be sent: "
                      '${_unreadable(error)}',
                ),
              ),
            )
            .whenComplete(() => dispatching.remove(token)),
      );
    };
  }

  // Every @A2uiAction field's context is an introspected class with a
  // constructor; two context classes of one name are refused; an
  // @A2uiBinding field is writable.
  void _checkFields(_Component entry) {
    final introspection = entry.introspection;
    for (final parameter in introspection.constructor!.parameters) {
      if (_isBinding(introspection, parameter) &&
          !(introspection.getProperty(parameter.name)?.isWritable ?? false)) {
        throw StateError(
          '@A2uiBinding ${introspection.className}.${parameter.name}: the '
          'field is '
          'final, so the widget cannot change it',
        );
      }
      if (!_isAction(introspection, parameter)) {
        continue;
      }
      final type = parameter.type.type;
      final context = mapper.introspector.forType(type);
      if (context == null || context.constructor == null) {
        throw StateError(
          '@A2uiAction ${introspection.className}.${parameter.name}: its '
          'type $type is '
          'no @Introspected class with a constructor',
        );
      }
      final name = context.className;
      for (final other in _contexts.values) {
        if (other.name == name && other.type != type) {
          throw StateError('Two action context classes are named $name');
        }
      }
      _contexts[type] = _Context(type, name, context);
    }
  }

  static bool _isAction(
    Introspection<Object> introspection,
    IntrospectedParameter parameter,
  ) => [
    ...parameter.annotations,
    ...?introspection.getProperty(parameter.name)?.annotations,
  ].any((annotation) => annotation is A2uiAction);

  static bool _isBinding(
    Introspection<Object> introspection,
    IntrospectedParameter parameter,
  ) => [
    ...parameter.annotations,
    ...?introspection.getProperty(parameter.name)?.annotations,
  ].any((annotation) => annotation is A2uiBinding);

  // A function of the catalog: its name an A2UI identifier, its own and
  // none of the basic catalog's; its arguments an introspected class with
  // a constructor, their property names A2UI identifiers, in A2UI's types
  // as a component's properties are.
  void _checkFunction(A2uiFunction<Object, Object?> function) {
    final name = function.name;
    if (!isValidUax31Identifier(name)) {
      throw StateError(
        'The A2uiFunction name "$name" is no A2UI identifier (UAX #31: a '
        'letter or "_" first, then letters, digits or "_")',
      );
    }
    if (_functions.containsKey(name)) {
      throw StateError('Two A2uiFunction functions are named $name');
    }
    if (basic.functions.containsKey(name)) {
      throw StateError(
        "The A2uiFunction $name has the name of a function of A2UI's basic "
        'catalog: give it another name',
      );
    }
    final introspection = mapper.introspector.forType(function.argsType);
    if (introspection == null || introspection.constructor == null) {
      throw StateError(
        'The arguments of the A2uiFunction $name, ${function.argsType}, are '
        'no @Introspected class with a constructor',
      );
    }
    final schema = _objectAtRoot(_schemas.schemaOf(function.argsType));
    final properties = (schema['properties'] as Map<String, Object?>?) ?? {};
    for (final property in properties.keys) {
      if (!isValidUax31Identifier(property)) {
        throw StateError(
          'The argument "$property" of the A2uiFunction $name is no A2UI '
          'identifier (UAX #31: a letter or "_" first, then letters, digits '
          'or "_"): name it otherwise with @JsonProperty, or its class with '
          '@JsonNaming',
        );
      }
    }
    _functions[name] = _Function(
      function,
      introspection,
      schema: {
        'type': 'object',
        'properties': {
          for (final MapEntry(key: property, :value) in properties.entries)
            property: _property(value! as Map<String, Object?>, null),
        },
        'required': ?schema['required'],
        'unevaluatedProperties': false,
      },
      description: schema['description'] as String?,
      returnType: function.returnTypeOf(
        (type) => mapper.introspector.forType(type) != null,
      ),
    );
  }

  // Runs [entry]'s function with [args], the call's arguments as A2UI
  // resolved them: read as its class and checked first, its value as A2UI
  // takes it. Arguments refused are INVALID_FUNCTION_CALL; a failure of
  // the function is reported here, and its caller gets only a message.
  Object? _execute(_Function entry, Map<String, dynamic> args) {
    final name = entry.function.name;
    final Object input;
    try {
      input = _read(args, entry.introspection.classType);
    } on Object catch (error) {
      throw A2uiRpcError(
        'Invalid arguments of $name: ${_unreadable(error)}',
        RpcErrorCode.invalidFunctionCall,
      );
    }
    final violations = validator.validateObject(input);
    if (violations.isNotEmpty) {
      final details = violations.map(
        (violation) =>
            '${_jsonPath(entry.introspection, violation.propertyPath)} '
            '${violation.message}',
      );
      throw A2uiRpcError(
        'Invalid arguments of $name: ${details.join('; ')}',
        RpcErrorCode.invalidFunctionCall,
      );
    }
    final FutureOr<Object?> result;
    try {
      result = entry.function.call(input);
    } on Object catch (error, stack) {
      throw _failure(name, error, stack);
    }
    if (result is Future<Object?>) {
      return result.then(
        (value) => _valueOf(name, value),
        onError: (Object error, StackTrace stack) =>
            throw _failure(name, error, stack),
      );
    }
    return _valueOf(name, result);
  }

  // [value], a function's, as A2UI takes it: JSON, or a ValidationResult.
  Object? _valueOf(String name, Object? value) {
    switch (value) {
      case null || String() || num() || bool() || ValidationResult():
        return value;
    }
    try {
      return mapper.valueToTree(value);
    } on Object catch (error, stack) {
      throw _failure(name, error, stack);
    }
  }

  // The failure [error] of the function [name], reported with its [stack]
  // (see the constructor's reportFailure), as its caller gets it: a
  // message of its own (an A2uiError's, an Exception's without its type),
  // never a stack trace, and for anything else (an Error, a bug) none of
  // its text.
  A2uiRpcError _failure(String name, Object error, StackTrace stack) {
    _reportFailure(error, stack, 'while running the A2UI function $name');
    final message = switch (error) {
      A2uiError(:final message) => message,
      Exception() => DefaultToolExecutionExceptionProcessor.messageOf(error),
      _ => '',
    }.split('\n').first.trim();
    return A2uiRpcError(
      message.isEmpty ? 'The function $name failed.' : message,
      error is A2uiRpcError ? error.rpcCode : RpcErrorCode.executionError,
    );
  }

  /// The constraints the application's components on [surface] break as
  /// the surface is built now, and the media URLs of origins not allowed.
  /// Each component's data is made from the surface's components and data
  /// model, as the renderer makes it, and checked by the [validator]. The
  /// result has one `VALIDATION_FAILED` error per violation, at the
  /// component's property (the error the renderer sends to the surface);
  /// one per property whose data cannot be read as the component's class
  /// (a binding to "nineteen" for an `int`, a required value missing); one
  /// at the component when its class's constructor fails; and one at each
  /// URL of a basic media component whose origin is not one of
  /// [allowedMediaOrigins]. Only a
  /// surface of this catalog has its components checked against their
  /// classes (another catalog may name a component as this one does); a
  /// component whose children have not all arrived is not checked, nor is
  /// one the surface's root does not reach.
  ///
  /// A component checked while the model's reply streams may break a
  /// constraint only for a moment (a card before its editions, a text not
  /// yet written), so the conversation checks its surfaces again with
  /// this once the reply is complete. The errors returned are the
  /// caller's to report: a build of the component does not send them to
  /// the surface again.
  ///
  /// ```dart
  /// List<String> violations(
  ///   A2uiCatalogSchema catalog,
  ///   SurfaceModel<ComponentApi> surface,
  /// ) => [
  ///   for (final error in catalog.validate(surface))
  ///     '${error.path}: ${error.message}',
  /// ];
  /// ```
  List<A2uiRendererError> validate(
    SurfaceModel<ComponentApi> surface,
  ) {
    final errors = <A2uiRendererError>[];
    final reported = _stateOf(surface).reported;
    final seen = <String>{};
    void add(_Failure failure) {
      final key = failure.key;
      if (seen.add(key)) {
        reported.add(key);
        final error = failure.toError(surface.id);
        _violations[error] = true;
        errors.add(error);
      }
    }

    final catalogId = surface.defaultCatalog?.id;
    final media = catalogId == basic.id;
    // Another catalog's component of the same name is not this catalog's.
    final own = catalogId == null || catalogId == id;
    final resolver = NodeResolver<ComponentApi>(surface);
    try {
      void visit(Object? value) {
        switch (value) {
          case final ComponentNode<ComponentApi> node when !node.isPlaceholder:
            if (media) {
              _mediaFailures(node).forEach(add);
            }
            _markedUrlFailures(node).forEach(add);
            if (own &&
                _byName.containsKey(node.type) &&
                !_waitsForChildren(node)) {
              try {
                for (final violation in validator.validateObject(
                  _dataOf(node),
                )) {
                  add(_violationOf(node, violation));
                }
              } on _Unmapped catch (unmapped) {
                if (!unmapped.pending) {
                  unmapped.failures.forEach(add);
                }
              }
            }
            node.props.value.values.forEach(visit);
          case final List<Object?> values:
            values.forEach(visit);
        }
      }

      visit(resolver.rootNode.peek());
    } finally {
      resolver.dispose();
    }
    return errors;
  }

  /// The URLs on [surface] as it is built now that its renderer would
  /// load or open and the catalog does not allow: those of the basic
  /// catalog's media components whose origin is not one of
  /// [allowedMediaOrigins], and those of the properties a catalog document
  /// marks ([urlKeyword]) whose origin is not one of [allowedMediaOrigins]
  /// or [allowedLinkOrigins]. One `VALIDATION_FAILED` error per URL, at
  /// its property, as [validate] gives it; nothing else is checked, and
  /// nothing is recorded. A component the surface's root does not reach
  /// is not drawn, so not checked.
  ///
  /// An agent checks each message of a streamed reply with it as the
  /// message is applied, and holds back from its client a message after
  /// which a surface would draw such a URL (see `A2uiAgent`).
  ///
  /// ```dart
  /// bool drawable(
  ///   A2uiCatalogSchema catalog,
  ///   SurfaceModel<ComponentApi> surface,
  /// ) => catalog.disallowedUrls(surface).isEmpty;
  /// ```
  List<A2uiRendererError> disallowedUrls(SurfaceModel<ComponentApi> surface) {
    final media = surface.defaultCatalog?.id == basic.id;
    final errors = <A2uiRendererError>[];
    final seen = <String>{};
    final resolver = NodeResolver<ComponentApi>(surface);
    try {
      void visit(Object? value) {
        switch (value) {
          case final ComponentNode<ComponentApi> node when !node.isPlaceholder:
            for (final failure in [
              if (media) ..._mediaFailures(node),
              ..._markedUrlFailures(node),
            ]) {
              if (seen.add(failure.key)) {
                errors.add(failure.toError(surface.id));
              }
            }
            node.props.value.values.forEach(visit);
          case final List<Object?> values:
            values.forEach(visit);
        }
      }

      visit(resolver.rootNode.peek());
    } finally {
      resolver.dispose();
    }
    return errors;
  }

  /// The data of [node], a component of this catalog, for its renderer:
  /// made from the node's properties as the model wrote them (its
  /// children's data too) and checked against its class's constraints.
  /// `null` when it cannot be drawn now: a child it waits for is still on
  /// its way, its data cannot be made, or it breaks a constraint; each
  /// failure goes to the node's surface once, as `VALIDATION_FAILED` at
  /// the property, for the model to correct it. A component whose
  /// children are still on their way (a card streamed before its days) is
  /// given unchecked.
  ///
  /// A renderer of a UI toolkit makes the component's widget of it, as the
  /// Flutter AI starter's `A2uiCatalog` does; [nodeOf], [parentOf],
  /// [actionOf] and [write] serve it then.
  Object? dataOf(ComponentNode<ComponentApi> node) {
    final Object data;
    try {
      data = _dataOf(node);
    } on _Unmapped catch (unmapped) {
      if (!unmapped.pending) {
        for (final failure in unmapped.failures) {
          _report(node, failure);
        }
      }
      return null;
    }
    if (!_waitsForChildren(node) && !_valid(node, data)) {
      return null;
    }
    return data;
  }

  /// The node [data] was made of by [dataOf] (a component's data or a
  /// child's), or `null` for other data.
  ComponentNode<ComponentApi>? nodeOf(Object data) => _nodes[data];

  /// The data of [node]'s parent, when [dataOf] made [node]'s data as a
  /// child of it; `null` otherwise.
  Object? parentOf(ComponentNode<ComponentApi> node) => _parents[node];

  /// What runs the action of [context], the context [dataOf] made for an
  /// `@A2uiAction` field: the action of the component that built it, to
  /// its `A2uiActionHandler` or else to the agent. `null` for any other
  /// object. An action A2UI refuses to send is `INVALID_ACTION` on its
  /// surface.
  void Function()? actionOf(Object context) => _runner(context);

  /// Writes the changed `@A2uiBinding` fields of [data] (made by
  /// [dataOf]) to its surface's data model, each one checked first: a
  /// value refused goes to the surface as `VALIDATION_FAILED`, at every
  /// write (the user's doing), and is not written. `false` when one was
  /// refused, or [data] is no data of this catalog.
  bool write(Object data) => _write(data);

  // Whether one of [node]'s child components has not arrived yet: its
  // node is a placeholder.
  bool _waitsForChildren(ComponentNode<ComponentApi> node) {
    final entry = _byName[node.type];
    if (entry == null) {
      return false;
    }
    final props = _Props(node.props.value);
    final names = _jsonNamesOf(entry.introspection);
    for (final parameter in entry.introspection.constructor!.parameters) {
      final type = parameter.type;
      final name = names[parameter.name]!;
      final waiting = switch (type) {
        ListType(:final element) when _byType.containsKey(element.type) =>
          switch (props[name]) {
            final List<Object?> children => children.any(
              (child) =>
                  child is ComponentNode<ComponentApi> && child.isPlaceholder,
            ),
            _ => false,
          },
        _ when _byType.containsKey(type.type) =>
          props.child(name)?.isPlaceholder ?? false,
        _ => false,
      };
      if (waiting) {
        return true;
      }
    }
    return false;
  }

  // Whether [data] is valid; each violation goes to the surface once, as
  // VALIDATION_FAILED at the component's property, for the model to
  // correct it.
  bool _valid(ComponentNode<ComponentApi> node, Object data) {
    final violations = validator.validateObject(data);
    for (final violation in violations) {
      _report(node, _violationOf(node, violation));
    }
    return violations.isEmpty;
  }

  // Sends [failure] of [node]'s data as built to its surface, once: a
  // failure [validate] finds again.
  void _report(ComponentNode<ComponentApi> node, _Failure failure) {
    final surface = node.context?.surface;
    if (surface == null || !_stateOf(surface).reported.add(failure.key)) {
      return;
    }
    final error = failure.toError(surface.id);
    _violations[error] = true;
    unawaited(surface.dispatchError(error));
  }

  // Sends a refused action's VALIDATION_FAILED to [surface].
  void _refuse(
    SurfaceModel<ComponentApi> surface, {
    required String path,
    required String message,
  }) => _refuseUsers(
    surface,
    A2uiRendererError(
      code: A2uiRendererError.validationFailedCode,
      surfaceId: surface.id,
      message: message,
      path: path,
    ),
  );

  // Sends [error], met by what the user did, to [surface]: each change or
  // tap is checked anew.
  void _refuseUsers(
    SurfaceModel<ComponentApi> surface,
    A2uiRendererError error,
  ) {
    _usersDoing[error] = true;
    unawaited(surface.dispatchError(error));
  }

  // Writes [data]'s changed bound fields to the surface's data, each one
  // valid; false when one was not (each refusal sent to the surface, at
  // every write: the user's doing).
  bool _write(Object data) {
    final bindings = _bindings[data];
    final introspection = mapper.introspector.forType(data.runtimeType);
    if (bindings == null || introspection == null) {
      return false;
    }
    var written = true;
    for (final MapEntry(key: name, value: (binding, before))
        in bindings.entries) {
      final property = introspection.getProperty(name);
      final value = property?.getValue(data);
      if (value == before) {
        continue;
      }
      final violations = validator.validateProperty(data, name);
      if (violations.isNotEmpty) {
        written = false;
        if (_nodes[data] case final node?) {
          if (node.context?.surface case final surface?) {
            for (final violation in violations) {
              _refuseUsers(
                surface,
                _violationOf(node, violation).toError(surface.id),
              );
            }
          }
        }
        continue;
      }
      binding.set(mapper.valueToTree(value));
      bindings[name] = (binding, value);
    }
    return written;
  }

  /// The application's catalog as A2UI's catalog document (the catalog's
  /// id and each of its components' schema; the basic catalog is not in
  /// it), for an agent elsewhere (a server that prompts the model). Write
  /// it to `a2ui/catalog.json` in the resources from a test of the
  /// application, so it changes with the components, and give the file to
  /// the agent. Its names are A2UI identifiers (or the catalog would have
  /// failed at start), so it reads back with A2UI's `Catalog.fromJson`.
  /// Served at `spring.ai.a2ui.catalog-url` (its id then), it is the
  /// catalog other agents and renderers read.
  ///
  /// ```dart
  /// void writeCatalogDocument(A2uiCatalogSchema catalog) =>
  ///     File('lib/resources/a2ui/catalog.json')
  ///       ..createSync(recursive: true)
  ///       ..writeAsStringSync(
  ///         const JsonEncoder.withIndent('  ').convert(catalog.document()),
  ///       );
  /// ```
  ///
  Map<String, Object?> document() =>
      (implementation.toJson() as Map).cast<String, Object?>();

  /// The JSON schema of [component]'s properties, in A2UI's types: what
  /// the model is told of it. Throws an [ArgumentError] for a component
  /// that is not one of this catalog's.
  Map<String, Object?> schemaOf(A2uiComponentSchema<Object> component) =>
      _schemaOf(
        _entries[component] ??
            (throw ArgumentError.value(
              component,
              'component',
              'is not a component of this catalog',
            )),
      );

  /// The JSON schema of [function]'s arguments, in A2UI's types: what the
  /// model is told of them. Throws an [ArgumentError] for a function that
  /// is not one of this catalog's (the same object).
  Map<String, Object?> argumentsSchemaOf(
    A2uiFunction<Object, Object?> function,
  ) => switch (_functions[function.name]) {
    final entry? when identical(entry.function, function) => entry.schema,
    _ => throw ArgumentError.value(
      function,
      'function',
      'is not a function of this catalog',
    ),
  };

  // The schema of [entry]'s component, each of its property names an A2UI
  // identifier (UAX #31), or the catalog fails: A2UI's catalog document
  // takes no other.
  Map<String, Object?> _checkedSchema(_Component entry) {
    final schema = _schemaOf(entry);
    final fields = {
      for (final MapEntry(key: field, value: name) in _jsonNamesOf(
        entry.introspection,
      ).entries)
        name: field,
    };
    for (final name in (schema['properties']! as Map<String, Object?>).keys) {
      if (!isValidUax31Identifier(name)) {
        final field = fields[name];
        throw StateError(
          'The property "$name" of the A2uiComponent ${entry.name}'
          '${field == null || field == name ? '' : ' (its field $field)'} is '
          'no A2UI identifier (UAX #31: a letter or "_" first, then letters, '
          'digits or "_"): name it otherwise with @JsonProperty, or its '
          'class with @JsonNaming',
        );
      }
    }
    return schema;
  }

  // The schema of [entry]'s component, its properties by their JSON
  // names: what the model writes is what [_dataOf] reads.
  Map<String, Object?> _schemaOf(_Component entry) {
    final introspection = entry.introspection;
    final schema = _objectAtRoot(_schemas.schemaOf(entry.component.dataType));
    final properties = (schema['properties'] as Map<String, Object?>?) ?? {};
    final names = _jsonNamesOf(introspection);
    final parameters = {
      for (final parameter in introspection.constructor!.parameters)
        names[parameter.name]!: parameter,
    };
    return {
      'type': 'object',
      'description': ?(entry.component.description ?? schema['description']),
      'properties': {
        for (final MapEntry(key: name, value: property) in properties.entries)
          name: switch (parameters[name]) {
            final parameter? when _isAction(introspection, parameter) =>
              _actionProperty(property! as Map<String, Object?>, parameter),
            final parameter? when _isBinding(introspection, parameter) => {
              ...CommonSchemasV1.dataBinding.value,
              'description': [
                ?(property! as Map<String, Object?>)['description'],
                'A data binding: the user changes it.',
              ].join(' '),
            },
            final parameter => _property(
              property! as Map<String, Object?>,
              parameter?.type,
            ),
          },
      },
      'required': ?schema['required'],
    };
  }

  // An action: the event named after its context's class, the context of
  // that class's properties in A2UI's types, by the JSON names the mapper
  // reads it with.
  Map<String, Object?> _actionProperty(
    Map<String, Object?> property,
    IntrospectedParameter parameter,
  ) {
    final name = _contexts[parameter.type.type]!.name;
    final context = _objectAtRoot(_schemas.schemaOf(parameter.type.type));
    final contextProperties =
        (context['properties'] as Map<String, Object?>?) ?? const {};
    final description = property['description'] as String?;
    final event =
        'The action $name: an event of that name, with a context of these '
        'properties.';
    return {
      'type': 'object',
      'description': [?description, event].join(' '),
      'properties': {
        'event': {
          'type': 'object',
          'properties': {
            'name': {'const': name},
            'context': {
              'type': 'object',
              'properties': {
                for (final MapEntry(:key, :value) in contextProperties.entries)
                  key: _property(value! as Map<String, Object?>, null),
              },
              'required': ?context['required'],
              'additionalProperties': false,
            },
          },
          'required': ['name'],
          'additionalProperties': false,
        },
      },
      'required': ['event'],
      // No metadata of the model's: A2UI refuses most of it at the tap.
      'additionalProperties': false,
    };
  }

  // A shared type of A2UI as the basic catalog names it, by reference: the
  // prompt of the Express format tells a child list and a component id from
  // a static value by the name the reference carries.
  static Map<String, Object?> _commonType(String name) => {
    r'$ref': 'common_types.json#/\$defs/$name',
  };

  Map<String, Object?> _property(
    Map<String, Object?> property,
    TypeInfo<Object?>? type,
  ) {
    final description = property['description'] as String?;
    final Map<String, Object?> a2ui;
    if (type is ListType && _byType.containsKey(type.element.type)) {
      a2ui = _commonType('ChildList');
    } else if (type != null && _byType.containsKey(type.type)) {
      a2ui = _commonType('ComponentId');
    } else {
      // A nullable property's type is a list with `null`.
      final kind = switch (property['type']) {
        final List<Object?> kinds => [
          for (final kind in kinds)
            if (kind != 'null') kind,
        ].firstOrNull,
        final kind => kind,
      };
      a2ui = switch (kind) {
        'string' => CommonSchemasV1.dynamicString.value,
        'number' || 'integer' => CommonSchemasV1.dynamicNumber.value,
        'boolean' => CommonSchemasV1.dynamicBoolean.value,
        'array' when (property['items'] as Map?)?['type'] == 'string' =>
          CommonSchemasV1.dynamicStringList.value,
        _ => CommonSchemasV1.dynamicValue.value,
      };
    }
    final constraints = {
      for (final MapEntry(:key, :value) in property.entries)
        if (!const {
          'type',
          'description',
          'items',
          r'$ref',
          'title',
        }.contains(key))
          key: value,
    };
    final text = [
      if (description case final described?)
        if (RegExp(r'[.!?]$').hasMatch(described)) described else '$described.',
      if (constraints.isNotEmpty) 'It must satisfy ${jsonEncode(constraints)}.',
    ].join(' ');
    return {...a2ui, if (text.isNotEmpty) 'description': text};
  }

  // The typed data of [node]: its component's class made from its
  // properties, the children's data made the same way, each data object
  // remembered with its node and the children with their parent. Throws
  // [_Unmapped] with each property that cannot be read as the class (or
  // is missing), `pending` when a child it waits for is still on its way.
  Object _dataOf(ComponentNode<ComponentApi> node) {
    final entry =
        _byName[node.type] ??
        (throw StateError('No A2uiComponent named ${node.type}'));
    final introspection = entry.introspection;
    final props = _Props(node.props.value);
    final waiting = _waitsForChildren(node);
    var pending = waiting;
    var missing = false;
    final failures = <_Failure>[];
    final positional = <Object?>[];
    final named = <Symbol, Object?>{};
    final children = <ComponentNode<ComponentApi>>[];
    final bindings = <String, (WritableBinding<Object?>, Object?)>{};
    final actions = <_Action>[];
    final names = _jsonNamesOf(introspection);
    for (final parameter in introspection.constructor!.parameters) {
      final name = names[parameter.name]!;
      final Object? value;
      try {
        value = _isAction(introspection, parameter)
            ? _actionOf(node, parameter, name, props, actions)
            : _parameter(parameter, name, props, children);
      } on _Unmapped catch (unmapped) {
        failures.addAll(unmapped.failures);
        pending = pending || unmapped.pending;
        missing = true;
        continue;
      } on Object catch (error) {
        failures.add(
          _Failure(
            '/components/${node.componentId}/$name',
            '$name: ${_unreadable(error)}',
          ),
        );
        missing = true;
        continue;
      }
      if (value == null &&
          !parameter.type.nullable &&
          !parameter.hasDefaultValue) {
        // A child on its way may be the value: the component waits.
        if (!waiting) {
          failures.add(
            _Failure(
              '/components/${node.componentId}/$name',
              '$name must not be null',
            ),
          );
        }
        missing = true;
        continue;
      }
      if (_isBinding(introspection, parameter)) {
        if (props.writable(name) case final binding?) {
          bindings[parameter.name] = (binding, value);
        }
      }
      if (parameter.symbol case final symbol?) {
        if (value != null || !parameter.hasDefaultValue) {
          named[symbol] = value ?? parameter.defaultValue;
        }
      } else {
        positional.add(value ?? parameter.defaultValue);
      }
    }
    if (missing) {
      throw _Unmapped(failures, pending: pending);
    }
    final Object data;
    try {
      data = introspection.constructor!.newInstance(positional, named);
    } on Object catch (error) {
      throw _Unmapped([
        _Failure(
          '/components/${node.componentId}',
          '${entry.name}: ${_unreadable(error)}',
        ),
      ], pending: pending);
    }
    _nodes[data] = node;
    if (bindings.isNotEmpty) {
      _bindings[data] = bindings;
    }
    for (final action in actions) {
      action.source = data;
    }
    for (final child in children) {
      _parents[child] = data;
    }
    return data;
  }

  // The context of the action [name] (the JSON name of [parameter]), made
  // from the model's context with its bindings resolved now, remembered
  // with the action that runs it and the node that built it.
  Object? _actionOf(
    ComponentNode<ComponentApi> node,
    IntrospectedParameter parameter,
    String name,
    _Props props,
    List<_Action> actions,
  ) {
    final run = props.action(name);
    final context = _contexts[parameter.type.type];
    if (run == null || context == null) {
      return null;
    }
    final raw = node.context?.componentModel.properties[name];
    final tree = switch (raw) {
      {'event': {'context': final Map<String, Object?> context}} => {
        for (final MapEntry(:key, :value) in context.entries)
          key: node.context!.dataContext.resolveDynamicValue(value),
      },
      _ => const <String, Object?>{},
    };
    final value = _read(tree, context.introspection.classType);
    final action = _Action(run, node, name, context);
    _actions[value] = action;
    actions.add(action);
    return value;
  }

  // The value of [parameter], the property [name] of [props].
  Object? _parameter(
    IntrospectedParameter parameter,
    String name,
    _Props props,
    List<ComponentNode<ComponentApi>> children,
  ) {
    final type = parameter.type;
    if (type is ListType && _byType.containsKey(type.element.type)) {
      final nodes = props.children(name);
      children.addAll(nodes);
      return type.create([
        for (final child in nodes)
          if (!child.isPlaceholder) _dataOf(child),
      ]);
    }
    if (_byType.containsKey(type.type)) {
      final child = props.child(name);
      if (child == null || child.isPlaceholder) {
        return null;
      }
      children.add(child);
      return _dataOf(child);
    }
    final value = props.value(name);
    return value == null ? null : _read(value, type);
  }

  // [tree] read as [type]; throws when it cannot be.
  Object _read(Object tree, TypeInfo<Object?> type) {
    final value = mapper.treeToValue<Object?>(tree, type);
    if (value == null || !type.isInstance(value)) {
      throw JsonMappingException('cannot be read as its type');
    }
    return value;
  }

  // The JSON name of each property of [introspection]'s class, by its Dart
  // name, as the mapper reads and writes it and the schema names it: its
  // `@JsonProperty` name, or else its Dart name in the class's
  // `@JsonNaming`, or else in the mapper's naming strategy
  // (`spring.json.property-naming-strategy`).
  Map<String, String> _jsonNamesOf(Introspection<Object> introspection) =>
      _jsonNames[introspection] ??= () {
        final naming =
            introspection.annotations
                .whereType<JsonNaming>()
                .firstOrNull
                ?.value ??
            mapper.namingStrategy;
        final parameters = {
          for (final parameter
              in introspection.constructor?.parameters ??
                  const <IntrospectedParameter>[])
            parameter.name: parameter,
        };
        return {
          for (final name in {
            for (final property in introspection.properties) property.name,
            ...parameters.keys,
          })
            name: switch ([
              ...?parameters[name]?.annotations,
              ...?introspection.getProperty(name)?.annotations,
            ].whereType<JsonProperty>().firstOrNull) {
              JsonProperty(name: final json) when json.isNotEmpty => json,
              _ => naming.translate(name),
            },
        };
      }();

  // [path], a validator's property path in an object of [introspection]
  // (`address.city`, `items[0].sku`), in the JSON names the model writes.
  String _jsonPath(Introspection<Object>? introspection, String path) {
    final segments = <String>[];
    var current = introspection;
    for (final segment in path.split('.')) {
      final index = segment.indexOf('[');
      final name = index < 0 ? segment : segment.substring(0, index);
      final json = current == null ? null : _jsonNamesOf(current)[name];
      segments.add(
        json == null ? segment : '$json${segment.substring(name.length)}',
      );
      current = switch (current?.getProperty(name)?.typeInfo) {
        ListType(:final element) ||
        SetType(:final element) => mapper.introspector.forType(element.type),
        MapType(:final value) => mapper.introspector.forType(value.type),
        final type? => mapper.introspector.forType(type.type),
        null => null,
      };
    }
    return segments.join('.');
  }

  // The failure of [violation] of the data of the component [node], at its
  // property by the JSON names the model writes.
  _Failure _violationOf(
    ComponentNode<ComponentApi> node,
    ConstraintViolation violation,
  ) {
    final property = _jsonPath(
      _byName[node.type]?.introspection,
      violation.propertyPath,
    );
    return _Failure(
      '/components/${node.componentId}/${property.replaceAll('.', '/')}',
      '$property ${violation.message}',
    );
  }

  // What a failure to read a value, or to run an action, says to the
  // model.
  static String _unreadable(Object error) => switch (error) {
    JsonMappingException(:final path, :final message) when path.isEmpty =>
      message,
    JsonMappingException(:final path, :final message) => '$path: $message',
    A2uiError(:final message) => message,
    _ => '$error'.split('\n').first,
  };

  /// Whether a media component may load [url]: no URL, or one of an
  /// origin of [allowedMediaOrigins].
  bool mayLoad(String? url) {
    if (url == null || url.isEmpty) {
      return true;
    }
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        allowedMediaOrigins.contains(uri.origin);
  }

  /// Whether the basic component [component] may draw with [props], its
  /// properties as resolved: any but a media component, and a media
  /// component whose URLs ([mediaComponents]) [mayLoad].
  bool mayDraw(String component, Map<String, Object?> props) =>
      _mediaUrls[component]?.every(
        (key) => mayLoad(_Props(props).string(key)),
      ) ??
      true;

  // The failures of [node]'s media URLs: each URL of an origin not
  // allowed, at its property.
  Iterable<_Failure> _mediaFailures(ComponentNode<ComponentApi> node) sync* {
    final keys = _mediaUrls[node.type];
    if (keys == null) {
      return;
    }
    final props = _Props(node.props.value);
    final allowed = allowedMediaOrigins.isEmpty
        ? 'none'
        : allowedMediaOrigins.join(', ');
    for (final key in keys) {
      final url = props.string(key);
      if (!mayLoad(url)) {
        yield _Failure(
          '/components/${node.componentId}/$key',
          '$key: $url is of no origin spring.ai.a2ui.media.allowed-origins '
              'allows ($allowed): use a URL of one of them, or another '
              'component',
        );
      }
    }
  }

  // The failures of the URLs of [node]'s properties its catalog marks
  // ([urlKeyword]), as resolved: each URL of an origin not allowed, at its
  // property.
  Iterable<_Failure> _markedUrlFailures(
    ComponentNode<ComponentApi> node,
  ) sync* {
    final api = node.impl;
    if (api == null) {
      return;
    }
    final marked = _markedUrls[api] ??= _markedIn(api.schema.value, const []);
    if (marked.isEmpty) {
      return;
    }
    final props = node.props.value;
    for (final url in marked) {
      final origins = url.media ? allowedMediaOrigins : allowedLinkOrigins;
      final property = url.media
          ? 'spring.ai.a2ui.media.allowed-origins'
          : 'spring.ai.a2ui.links.allowed-origins';
      for (final (path, value) in _valuesAt(
        props[url.path.first],
        url.path,
        1,
        '/${url.path.first}',
      )) {
        if (!_allowedUrl(value, origins)) {
          final allowed = origins.isEmpty ? 'none' : origins.join(', ');
          yield _Failure(
            '/components/${node.componentId}$path',
            '${path.substring(1)}: $value is of no origin $property allows '
                '($allowed): use a URL of one of them, or none',
          );
        }
      }
    }
  }

  // The properties [schema] marks with [urlKeyword], below [path] ('*' for
  // the items of an array), at most eight levels down.
  static List<_MarkedUrl> _markedIn(
    Map<String, Object?> schema,
    List<String> path,
  ) {
    if (path.length > 8) {
      return const [];
    }
    return [
      if (schema['properties'] case final Map<String, Object?> properties)
        for (final MapEntry(key: name, :value) in properties.entries)
          if (value case final Map<String, Object?> property) ...[
            if (property[urlKeyword] case final Object kind)
              _MarkedUrl([...path, name], media: kind == 'media'),
            ..._markedIn(property, [...path, name]),
          ],
      if (schema['items'] case final Map<String, Object?> items)
        ..._markedIn(items, [...path, '*']),
    ];
  }

  // The strings at [path] (from its [index]th segment) in [value], each
  // with its JSON pointer below the component ([at]).
  static Iterable<(String, String)> _valuesAt(
    Object? value,
    List<String> path,
    int index,
    String at,
  ) sync* {
    final resolved = _Props._unwrap(value);
    if (index == path.length) {
      if (resolved is String && resolved.isNotEmpty) {
        yield (at, resolved);
      }
      return;
    }
    final segment = path[index];
    if (segment == '*') {
      if (resolved is List<Object?>) {
        for (final (i, item) in resolved.indexed) {
          yield* _valuesAt(item, path, index + 1, '$at/$i');
        }
      }
    } else if (resolved is Map<String, Object?>) {
      yield* _valuesAt(resolved[segment], path, index + 1, '$at/$segment');
    }
  }

  // Whether a marked property may hold [value]: no URL (no scheme and no
  // host: an id of the renderer's own), or an https URL of [origins].
  static bool _allowedUrl(String value, Set<String> origins) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null) {
      return false;
    }
    if (!uri.hasScheme && !uri.hasAuthority && !value.trim().startsWith('//')) {
      return true;
    }
    return uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        origins.contains(uri.origin);
  }

  static void _logFailure(Object error, StackTrace stack, String context) =>
      _log.error('A failure $context', error: error, stackTrace: stack);

  // [origin] as `https://host[:port]`; anything else is refused, naming
  // the parameter [name].
  static String _origin(String origin, String name) {
    final uri = Uri.tryParse(origin.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError.value(
        origin,
        name,
        'is not an https origin (https://host or https://host:port)',
      );
    }
    return uri.origin;
  }

  // The schema with its root `$ref` replaced by the definition it names.
  static Map<String, Object?> _objectAtRoot(Map<String, Object?> schema) {
    final ref = schema[r'$ref'];
    final definitions = schema[r'$defs'];
    if (ref is String &&
        ref.startsWith(r'#/$defs/') &&
        definitions is Map<String, Object?>) {
      if (definitions[ref.substring(r'#/$defs/'.length)]
          case final Map<String, Object?> root) {
        return root;
      }
    }
    return schema;
  }
}

/// A component of the catalog: its [name] for the model and its data's
/// [introspection].
final class _Component {
  _Component(this.component, this.name, this.introspection);

  final A2uiComponentSchema<Object> component;
  final String name;
  final Introspection<Object> introspection;
}

/// The context class of an @A2uiAction field: its [type], the event's
/// [name], its [introspection].
final class _Context {
  _Context(this.type, this.name, this.introspection);

  final Type type;
  final String name;
  final Introspection<Object> introspection;
}

/// A function of the catalog: the application's [function], its
/// arguments' [introspection], their [schema] and [description] for the
/// model, the [returnType] of its value.
final class _Function {
  _Function(
    this.function,
    this.introspection, {
    required this.schema,
    required this.description,
    required this.returnType,
  });

  final A2uiFunction<Object, Object?> function;
  final Introspection<Object> introspection;
  final Map<String, Object?> schema;
  final String? description;
  final A2uiReturnType returnType;
}

/// An application's function as A2UI's renderer runs it: [run] with the
/// call's arguments, resolved.
final class _CatalogFunction extends FunctionImplementation {
  _CatalogFunction({
    required super.name,
    required super.argumentSchema,
    required super.returnType,
    required this.run,
    super.description,
    super.allowedCallers,
  });

  final Object? Function(Map<String, dynamic> args) run;

  @override
  Object? execute(
    Map<String, dynamic> args,
    DataContext context, [
    CancellationSignal? cancellationSignal,
  ]) => run(args);
}

/// An action of a built component: A2UI's closure that [run]s it, the
/// [node] (one instance of a template's child too), the @A2uiAction
/// [field] (its JSON name) and its [context], and the [source] data built
/// with it.
final class _Action {
  _Action(this.run, this.node, this.field, this.context);

  final NodeAction run;
  final ComponentNode<ComponentApi> node;
  final String field;
  final _Context context;
  Object? source;
}

/// What the catalog keeps of one surface: the errors it [reported], and
/// the actions [dispatching] (in flight from a tap to their handler) by
/// their token.
final class _SurfaceState {
  final reported = <String>{};
  final dispatching = <String, _Action>{};
}

/// A property a catalog document marks as a URL (`x-a2ui-url`): its
/// [path] below the component ('*' for the items of an array), and
/// whether a renderer loads it ([media]) or opens it.
final class _MarkedUrl {
  const _MarkedUrl(this.path, {required this.media});

  final List<String> path;
  final bool media;
}

/// A failure of a component's data: its [path] in the surface and its
/// [message].
final class _Failure {
  _Failure(this.path, this.message);

  final String path;
  final String message;

  String get key => '$path $message';

  A2uiRendererError toError(String surfaceId) => A2uiRendererError(
    code: A2uiRendererError.validationFailedCode,
    surfaceId: surfaceId,
    message: message,
    path: path,
  );
}

/// Data that cannot be made into a component's class: its [failures], and
/// whether a child it waits for is still on its way ([pending]), when
/// nothing is reported.
final class _Unmapped implements Exception {
  _Unmapped(this.failures, {required this.pending});

  final List<_Failure> failures;
  final bool pending;
}

/// The properties of a node as A2UI resolved them: a value, a binding, an
/// action, a child, the children.
extension type const _Props(NodeProps _props) implements NodeProps {
  static Object? _unwrap(Object? value) =>
      value is ResolvedBinding<Object?> ? value.value : value;

  Object? value(String key) => _unwrap(this[key]);

  String? string(String key) => switch (value(key)) {
    final String text => text,
    _ => null,
  };

  WritableBinding<Object?>? writable(String key) => switch (this[key]) {
    final WritableBinding<Object?> binding => binding,
    _ => null,
  };

  NodeAction? action(String key) => switch (this[key]) {
    final NodeAction action => action,
    _ => null,
  };

  ComponentNode<ComponentApi>? child(String key) => switch (this[key]) {
    final ComponentNode<ComponentApi> node => node,
    _ => null,
  };

  List<ComponentNode<ComponentApi>> children(String key) => switch (this[key]) {
    final List<Object?> nodes =>
      nodes.whereType<ComponentNode<ComponentApi>>().toList(growable: false),
    _ => const [],
  };
}
