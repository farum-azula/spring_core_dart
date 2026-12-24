// spring_messaging_core's part of the module build: where the messaging
// annotations go, the checks of a plain @MessageMapping's destination
// pattern, and what the handlers do with their values. A protocol's part
// (the Telegram starter's) comes before it in the list of parts: its
// placements of the same annotations are asked first, with its own words,
// and it checks its own kinds of mapping.
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';

// The messaging annotations, matched by URL (the generator does not depend
// on the package).
const _messaging = 'package:spring_messaging_core/src/annotations.dart';
const _messageMapping = TypeChecker.fromUrl('$_messaging#MessageMapping');
const _exceptionHandler = TypeChecker.fromUrl(
  '$_messaging#MessageExceptionHandler',
);
const _payload = TypeChecker.fromUrl('$_messaging#Payload');
const _sendTo = TypeChecker.fromUrl('$_messaging#SendTo');
const _destinationVariable = TypeChecker.fromUrl(
  '$_messaging#DestinationVariable',
);
const _header = TypeChecker.fromUrl('$_messaging#Header');
const _headers = TypeChecker.fromUrl('$_messaging#Headers');
const _messageHeaders = TypeChecker.fromUrl(
  'package:spring_messaging_core/src/message/message_headers.dart'
  '#MessageHeaders',
);
const _genericMessage = TypeChecker.fromUrl(
  'package:spring_messaging_core/src/message/generic_message.dart'
  '#GenericMessage',
);

// What a `MessageHeaders` is: an unmodifiable view of a
// `Map<String, Object?>`.
const _headerMaps = [
  TypeChecker.fromUrl('dart:core#Map'),
  TypeChecker.fromUrl('dart:collection#MapView'),
  TypeChecker.fromUrl('dart:collection#UnmodifiableMapView'),
];
const _exception = TypeChecker.fromUrl('dart:core#Exception');
const _error = TypeChecker.fromUrl('dart:core#Error');
const _controller = TypeChecker.typeNamedLiterally(
  'Controller',
  inPackage: 'spring_core_dart',
);
const _beanMethodAnnotation = TypeChecker.typeNamedLiterally(
  'BeanMethodAnnotation',
  inPackage: 'spring_core_dart',
);
const _controllerAdvice = TypeChecker.fromUrl(
  'package:spring_web_dart/src/controller_annotations.dart#ControllerAdvice',
);
const _valid = TypeChecker.typeNamedLiterally(
  'Valid',
  inPackage: 'spring_core_dart',
);
const _validated = TypeChecker.typeNamedLiterally(
  'Validated',
  inPackage: 'spring_core_dart',
);

final RegExp _variableName = RegExp(r'^[A-Za-z_]\w*$');

final RegExp _sendToVariable = RegExp(r'\{([^{}]*)\}');

/// The part of `spring_messaging_core` in the module build.
///
/// - **Placements:** a `@MessageMapping` (or a protocol's kind of it) on a
///   public instance method of a `@Controller`; `@MessageExceptionHandler`
///   of a `@Controller` or a `@ControllerAdvice`; `@Payload`,
///   `@DestinationVariable`, `@Header` and `@Headers` on a handler's
///   parameters; `@SendTo` on a handler, or on a `@Controller` class.
/// - **Kinds of mapping:** a protocol's own mapping (a class that extends
///   `MessageMapping`) that is no `@BeanMethodAnnotation()` itself fails
///   the build: the methods it maps would never be found.
/// - **Routes:** a plain `@MessageMapping` whose destination pattern is
///   malformed (an unclosed `{`, a `*` before the end, a variable twice, a
///   name that is no name), or a `@DestinationVariable` that is not a
///   variable of its pattern, fails the build, as it would fail the start.
///   A protocol's own kinds of mapping are its part's to check.
/// - **Parameters and results:** a `{name}` of a `@SendTo` destination
///   that is no variable of the handler's route, a `@Headers()` parameter
///   that takes no `MessageHeaders`, a `@MessageExceptionHandler<T>()`
///   whose exception parameter takes no `T`, and one that names no type
///   and takes no exception fail the build too.
/// - **Values:** a handler's result and parameters are no JSON; a
///   `@Payload()` with `@Valid()` is validated, so its class is described
///   for that only.
///
/// It writes nothing: `MethodMessageHandler` reads the handlers from the
/// bean definitions at start.
final class MessagingGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const MessagingGeneration();

  @override
  String get package => 'spring_messaging_core';

  @override
  List<AnnotationPlacement> get placements => const [
    _HandlerPlacement(
      [_messageMapping],
      does: 'the messages of its destination reach it',
      methodOwner: AnnotatedOwner([_controller]),
      ownerNoun: '@Controller',
      ownerFix: '@Controller()',
    ),
    _HandlerPlacement(
      [_exceptionHandler],
      does: 'the exceptions of the message handlers are handled',
      methodOwner: AnnotatedOwner([_controller, _controllerAdvice]),
      ownerNoun: '@Controller or @ControllerAdvice',
      ownerFix: '@ControllerAdvice()',
    ),
    ParameterPlacement(
      [
        _payload,
        _destinationVariable,
        _header,
        _headers,
      ],
      methodNoun:
          'a message handler (@MessageMapping, or @MessageExceptionHandler)',
      methodsWith: [_messageMapping, _exceptionHandler],
    ),
    _SendToPlacement(),
  ];

  @override
  void scanClass(ClassElement element, ModuleScan scan) {
    final isController = _controller.hasAnnotationOf(element);
    if (!isController && !_controllerAdvice.hasAnnotationOf(element)) {
      return;
    }
    for (final method in element.methods) {
      scan.collectErrors(() => _checkMappingKinds(element, method));
      final mapping = _messageMapping.firstAnnotationOf(method);
      if (isController &&
          mapping != null &&
          _messageMapping.isExactlyType(mapping.type!)) {
        scan.collectErrors(() => _checkRoute(element, method, mapping));
      }
      final isExceptionHandler = _exceptionHandler.hasAnnotationOf(method);
      if (isExceptionHandler) {
        scan.collectErrors(() => _checkExceptionTypes(element, method));
      }
      if (isExceptionHandler || mapping != null) {
        scan.collectErrors(() => _checkHeaders(element, method));
      }
    }
    scan.collectErrors(() => _checkAmbiguousExceptionHandlers(element));
  }

  // A handler's result and parameters are no JSON; a parameter with
  // `@Valid()` is validated.
  @override
  AnnotatedMethodNeeds? methodNeeds(
    InterfaceType annotation,
    MethodElement method,
    ModuleScan scan,
  ) {
    if (!_messageMapping.isAssignableFromType(annotation) &&
        !_exceptionHandler.isExactlyType(annotation)) {
      return null;
    }
    return (
      result: IntrospectionNeed.none,
      parameters: [
        for (final parameter in method.formalParameters)
          validationNeed(parameter),
      ],
    );
  }

  /// What the build describes of the type of [parameter], a handler's: its
  /// constraints when it is checked (`@Valid()`, `@Validated()`), with
  /// `@Payload()` or without, since a parameter no resolver takes is the
  /// payload; else nothing.
  static IntrospectionNeed validationNeed(FormalParameterElement parameter) =>
      _valid.hasAnnotationOf(parameter) || _validated.hasAnnotationOf(parameter)
      ? IntrospectionNeed.validate
      : IntrospectionNeed.none;

  // A protocol's own kind of mapping extends `MessageMapping`, and has to
  // be a `@BeanMethodAnnotation()` itself: the mark is not inherited, and
  // without it the build writes nothing of the method, so no message
  // would ever reach it.
  static void _checkMappingKinds(ClassElement owner, MethodElement method) {
    final unmarked = {
      for (final annotation in _messageMapping.annotationsOf(method))
        if (annotation.type case InterfaceType(:final element)
            when !_beanMethodAnnotation.hasAnnotationOf(element))
          element.displayName,
    };
    if (unmarked.isNotEmpty) {
      throw InvalidGenerationSource(
        [
          for (final kind in unmarked)
            _unmarkedMappingKind(owner, method, kind),
        ].join('\n'),
        element: method,
      );
    }
  }

  static String _unmarkedMappingKind(
    ClassElement owner,
    MethodElement method,
    String kind,
  ) =>
      '${owner.displayName}.${method.displayName}: @$kind is a kind of '
      '@MessageMapping, but its class is no @BeanMethodAnnotation(), so no '
      'message would reach the method. Add @BeanMethodAnnotation() to the '
      'class $kind.';

  // A plain `@MessageMapping`: its pattern, and the variables its
  // parameters take from it.
  static void _checkRoute(
    ClassElement owner,
    MethodElement method,
    DartObject mapping,
  ) {
    final handler = '${owner.displayName}.${method.displayName}';
    final problems = <String>[];
    final destination = ConstantReader(mapping).peek('destination');
    final variables = destination == null
        ? const <String>{}
        : parseDestination(destination.stringValue, handler, problems);
    if (variables != null) {
      checkDestinationVariables(method, variables, handler, problems);
      checkSendToVariables(owner, method, variables, handler, problems);
    }
    if (problems.isNotEmpty) {
      throw InvalidGenerationSource(problems.join('\n'), element: method);
    }
  }

  /// A `{name}` in a `@SendTo` destination that is none of [variables]
  /// goes into [problems]: it is a destination variable of the message, so
  /// one of the route's. The `@SendTo` is [method]'s own, else the one of
  /// [owner], which says nothing of a method that returns nothing.
  static void checkSendToVariables(
    ClassElement owner,
    MethodElement method,
    Set<String> variables,
    String handler,
    List<String> problems,
  ) {
    final sendTo =
        _sendTo.firstAnnotationOf(method) ??
        (_returnsNothing(method) ? null : _sendTo.firstAnnotationOf(owner));
    final destinations =
        ConstantReader(sendTo).peek('destinations')?.listValue ?? const [];
    for (final destination in destinations) {
      final text = destination.toStringValue() ?? '';
      for (final match in _sendToVariable.allMatches(text)) {
        final variable = match[1]!;
        if (!variables.contains(variable)) {
          problems.add(
            "$handler: @SendTo('$text') takes the variable {$variable}, "
            'which is not a variable of its route '
            '(${variables.isEmpty ? 'it has none' : variables.join(', ')})',
          );
        }
      }
    }
  }

  static bool _returnsNothing(MethodElement method) =>
      switch (method.returnType) {
        VoidType() => true,
        InterfaceType(
          isDartAsyncFuture: true,
          typeArguments: [VoidType()],
        ) =>
          true,
        InterfaceType(
          isDartAsyncFutureOr: true,
          typeArguments: [VoidType()],
        ) =>
          true,
        _ => false,
      };

  // A `@Headers()` parameter takes the `MessageHeaders`, so its type has
  // to be one a `MessageHeaders` is.
  static void _checkHeaders(ClassElement owner, MethodElement method) {
    final handler = '${owner.displayName}.${method.displayName}';
    final library = method.library;
    final problems = [
      for (final parameter in method.formalParameters)
        if (_headers.hasAnnotationOf(parameter) &&
            !_takesHeaders(parameter.type, library))
          _headersMismatch(handler, parameter),
    ];
    if (problems.isNotEmpty) {
      throw InvalidGenerationSource(problems.join('\n'), element: method);
    }
  }

  static String _headersMismatch(
    String handler,
    FormalParameterElement parameter,
  ) =>
      '$handler: @Headers() ${parameter.type.getDisplayString()} '
      '${parameter.displayName} takes no MessageHeaders. Declare it as '
      'MessageHeaders or Map<String, Object?>.';

  static bool _takesHeaders(DartType type, LibraryElement library) {
    if (type is DynamicType ||
        type.isDartCoreObject ||
        _messageHeaders.isExactlyType(type)) {
      return true;
    }
    if (type is! InterfaceType ||
        !_headerMaps.any((map) => map.isExactlyType(type))) {
      return false;
    }
    final typeSystem = library.typeSystem;
    final typeProvider = library.typeProvider;
    return switch (type.typeArguments) {
      [final key, final value] =>
        typeSystem.isSubtypeOf(typeProvider.stringType, key) &&
            typeSystem.isSubtypeOf(typeProvider.objectQuestionType, value),
      _ => false,
    };
  }

  // `@MessageExceptionHandler<T>()` beside an exception parameter: the
  // parameter has to take a `T`. The exception parameter is the first that
  // is declared as an exception or an error and has no annotation of an
  // argument; any other parameter may be a protocol's, which the start
  // checks. Without a `T`, the exception parameter names the type, so a
  // method that can have none names no type at all.
  static void _checkExceptionTypes(ClassElement owner, MethodElement method) {
    final handler = '${owner.displayName}.${method.displayName}';
    final exceptionTypes = _namedExceptionTypes(method);
    if (exceptionTypes.isEmpty &&
        !method.formalParameters.any(_mayTakeAnException)) {
      throw InvalidGenerationSource(
        '$handler: @MessageExceptionHandler() names no type of exceptions. '
        'Name it (@MessageExceptionHandler<MyException>()), or take the '
        'exception as a parameter.',
        element: method,
      );
    }
    final exceptionParameter = method.formalParameters
        .where(_takesAnException)
        .firstOrNull;
    if (exceptionParameter == null) {
      return;
    }
    final typeSystem = method.library.typeSystem;
    final problems = [
      for (final exceptionType in exceptionTypes)
        if (!typeSystem.isSubtypeOf(exceptionType, exceptionParameter.type))
          _exceptionMismatch(handler, exceptionType, exceptionParameter),
    ];
    if (problems.isNotEmpty) {
      throw InvalidGenerationSource(problems.join('\n'), element: method);
    }
  }

  // The types the `@MessageExceptionHandler<T>()` annotations of [method]
  // name; one without a `T` names none.
  static List<DartType> _namedExceptionTypes(MethodElement method) => [
    for (final annotation in _exceptionHandler.annotationsOf(method))
      if (annotation.type
          case InterfaceType(
            typeArguments: [final exceptionType],
          )
          when !exceptionType.isDartCoreObject)
        exceptionType,
  ];

  // Two exception handlers of one class for the same type: the second
  // would never be called, so the start refuses them, and the build says
  // it first. A method handles the types it names, else the type of its
  // exception parameter.
  static void _checkAmbiguousExceptionHandlers(ClassElement owner) {
    final handlers = <DartType, MethodElement>{};
    final problems = <String>[];
    for (final method in owner.methods) {
      for (final exceptionType in _handledExceptionTypes(method)) {
        final other = handlers.putIfAbsent(exceptionType, () => method);
        if (other != method) {
          problems.add(
            'Ambiguous exception handlers: '
            '${owner.displayName}.${other.displayName} and '
            '${owner.displayName}.${method.displayName} both handle '
            '${exceptionType.getDisplayString()}. Keep one of them, or '
            'name another type for one.',
          );
        }
      }
    }
    if (problems.isNotEmpty) {
      throw InvalidGenerationSource(problems.join('\n'), element: owner);
    }
  }

  static Set<DartType> _handledExceptionTypes(MethodElement method) {
    if (!_exceptionHandler.hasAnnotationOf(method)) {
      return const {};
    }
    final named = _namedExceptionTypes(method);
    if (named.isNotEmpty) {
      return {...named};
    }
    return {
      ?method.formalParameters.where(_takesAnException).firstOrNull?.type,
    };
  }

  static String _exceptionMismatch(
    String handler,
    DartType exceptionType,
    FormalParameterElement exceptionParameter,
  ) {
    final type = exceptionType.getDisplayString();
    final parameter =
        '${exceptionParameter.type.getDisplayString()} '
        '${exceptionParameter.displayName}';
    return '$handler: @MessageExceptionHandler<$type>() handles what its '
        'parameter $parameter cannot take. Declare the parameter as a '
        'supertype of $type, or leave it out.';
  }

  static bool _takesAnException(FormalParameterElement parameter) =>
      (_exception.isAssignableFromType(parameter.type) ||
          _error.isAssignableFromType(parameter.type)) &&
      _mayTakeAnException(parameter);

  // A parameter the messaging resolvers leave: none of their annotations,
  // and no message or headers by its type.
  static bool _mayTakeAnException(FormalParameterElement parameter) =>
      !_payload.hasAnnotationOf(parameter) &&
      !_destinationVariable.hasAnnotationOf(parameter) &&
      !_header.hasAnnotationOf(parameter) &&
      !_headers.hasAnnotationOf(parameter) &&
      !_genericMessage.isAssignableFromType(parameter.type) &&
      !_messageHeaders.isExactlyType(parameter.type);

  /// The variables of [pattern] (`{name}`, `{name:regex}`, a `*` at the
  /// end), as `DestinationPattern` reads it; `null` with a problem in
  /// [problems] when it is malformed. [handler] names the method in the
  /// problem.
  static Set<String>? parseDestination(
    String pattern,
    String handler,
    List<String> problems,
  ) => parseDestinationPattern(pattern, handler, problems)?.variables;

  /// [pattern] without the names of its variables (`open:{}` of
  /// `open:{id}`), as `DestinationPattern.shape` gives it: two patterns of
  /// one shape take the same destinations. A malformed pattern is its own
  /// shape; [parseDestination] reports it.
  static String destinationShape(String pattern) =>
      parseDestinationPattern(pattern, '', [])?.shape ?? pattern;

  /// [parseDestination] with the length of the pattern's literal text,
  /// which a protocol may limit (a callback's data), and its shape (see
  /// [destinationShape]).
  static ({Set<String> variables, int literalLength, String shape})?
  parseDestinationPattern(
    String pattern,
    String handler,
    List<String> problems,
  ) {
    final variables = <String>{};
    final shape = StringBuffer();
    var literal = 0;
    var i = 0;
    while (i < pattern.length) {
      final char = pattern[i];
      if (char == '{') {
        final end = _closing(pattern, i);
        if (end == null) {
          problems.add('$handler: an unclosed { in "$pattern"');
          return null;
        }
        final body = pattern.substring(i + 1, end);
        final colon = body.indexOf(':');
        final name = colon < 0 ? body : body.substring(0, colon);
        if (!_variableName.hasMatch(name)) {
          problems.add('$handler: "$name" is no variable name in "$pattern"');
          return null;
        }
        if (!variables.add(name)) {
          problems.add('$handler: the variable {$name} twice in "$pattern"');
          return null;
        }
        shape.write(colon < 0 ? '{}' : '{${body.substring(colon)}}');
        i = end + 1;
      } else if (char == '*' && i != pattern.length - 1) {
        problems.add('$handler: * is only allowed at the end of "$pattern"');
        return null;
      } else {
        if (char != '*') literal++;
        shape.write(char);
        i++;
      }
    }
    return (variables: variables, literalLength: literal, shape: '$shape');
  }

  /// A `@DestinationVariable` parameter of [method] whose variable is
  /// none of [variables] goes into [problems].
  static void checkDestinationVariables(
    MethodElement method,
    Set<String> variables,
    String handler,
    List<String> problems,
  ) {
    for (final parameter in method.formalParameters) {
      if (_destinationVariable.firstAnnotationOf(parameter) case final found?) {
        final variable =
            ConstantReader(found).peek('name')?.stringValue ??
            parameter.displayName;
        if (!variables.contains(variable)) {
          problems.add(
            '$handler: @DestinationVariable $variable is not a variable of '
            'its route '
            '(${variables.isEmpty ? 'it has none' : variables.join(', ')})',
          );
        }
      }
    }
  }

  // The `}` closing the `{` at [start] (a regular expression's own braces
  // inside counted), or `null`.
  static int? _closing(String pattern, int start) {
    var depth = 0;
    for (var i = start; i < pattern.length; i++) {
      switch (pattern[i]) {
        case '{':
          depth++;
        case '}' when --depth == 0:
          return i;
      }
    }
    return null;
  }
}

// A message handler: a method of a controller; on an interface whose
// implementation the build writes (an HTTP client, a repository), no
// message would reach it.
final class _HandlerPlacement extends MethodPlacement {
  const _HandlerPlacement(
    super.checkers, {
    required super.does,
    required super.methodOwner,
    required super.ownerNoun,
    required super.ownerFix,
  });

  @override
  String? generatedBeanProblem(AnnotationSite site) =>
      '${site.name} on ${site.subject}: the build writes this interface '
      '(a client, a repository), and no message reaches it, so it would do '
      'nothing. Put it on a method of a @Controller.';
}

// `@SendTo`: on a message handler that returns something (its result is
// sent on), or on a `@Controller` class (the results of its handlers are).
final class _SendToPlacement extends CheckedPlacement {
  const _SendToPlacement() : super(const [_sendTo]);

  @override
  String? problem(AnnotationSite site) => switch (site.kind) {
    PlaceKind.method
        when _messageMapping.hasAnnotationOf(site.element) ||
            _exceptionHandler.hasAnnotationOf(site.element) =>
      switch (site.element) {
        final MethodElement method
            when MessagingGeneration._returnsNothing(method) =>
          '@SendTo on ${site.subject}: it returns nothing, so nothing would '
              'be sent on. Return what is to be sent, or remove @SendTo.',
        _ => null,
      },
    PlaceKind.classDeclaration when _controller.hasAnnotationOf(site.element) =>
      null,
    PlaceKind.classDeclaration =>
      '@SendTo on ${site.element.displayName}: it is no @Controller, so no '
          'message handler of it would send its result on. Add '
          '@Controller() to it, or move @SendTo to a message handler.',
    _ =>
      '@SendTo on ${site.subject}: it goes on a message handler '
          '(@MessageMapping, or @MessageExceptionHandler) or on a '
          '@Controller class, whose results it sends on; elsewhere nothing '
          'would be sent.',
  };
}
