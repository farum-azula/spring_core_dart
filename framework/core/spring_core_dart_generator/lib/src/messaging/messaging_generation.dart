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
const _controller = TypeChecker.typeNamedLiterally(
  'Controller',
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

/// The part of `spring_messaging_core` in the module build.
///
/// - **Placements:** a `@MessageMapping` (or a protocol's kind of it) on a
///   public instance method of a `@Controller`; `@MessageExceptionHandler`
///   of a `@Controller` or a `@ControllerAdvice`; `@Payload`,
///   `@DestinationVariable`, `@Header` and `@Headers` on a handler's
///   parameters; `@SendTo` on a handler, or on a `@Controller` class.
/// - **Routes:** a plain `@MessageMapping` whose destination pattern is
///   malformed (an unclosed `{`, a `*` before the end, a variable twice, a
///   name that is no name), or a `@DestinationVariable` that is not a
///   variable of its pattern, fails the build, as it would fail the start.
///   A protocol's own kinds of mapping are its part's to check.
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
        TypeChecker.fromUrl('$_messaging#Header'),
        TypeChecker.fromUrl('$_messaging#Headers'),
      ],
      methodNoun:
          'a message handler (@MessageMapping, or @MessageExceptionHandler)',
      methodsWith: [_messageMapping, _exceptionHandler],
    ),
    _SendToPlacement(),
  ];

  @override
  void scanClass(ClassElement element, ModuleScan scan) {
    if (!_controller.hasAnnotationOf(element)) {
      return;
    }
    for (final method in element.methods) {
      final mapping = _messageMapping.firstAnnotationOf(method);
      if (mapping != null && _messageMapping.isExactlyType(mapping.type!)) {
        scan.collectErrors(() => _checkRoute(element, method, mapping));
      }
    }
  }

  // A handler's result and parameters are no JSON; a payload with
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
        for (final parameter in method.formalParameters) _need(parameter),
      ],
    );
  }

  static IntrospectionNeed _need(FormalParameterElement parameter) =>
      _payload.hasAnnotationOf(parameter) &&
          (_valid.hasAnnotationOf(parameter) ||
              _validated.hasAnnotationOf(parameter))
      ? IntrospectionNeed.validate
      : IntrospectionNeed.none;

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
    }
    if (problems.isNotEmpty) {
      throw InvalidGenerationSource(problems.join('\n'), element: method);
    }
  }

  /// The variables of [pattern] (`{name}`, `{name:regex}`, a `*` at the
  /// end), as `DestinationPattern` reads it; `null` with a problem in
  /// [problems] when it is malformed. [handler] names the method in the
  /// problem.
  static Set<String>? parseDestination(
    String pattern,
    String handler,
    List<String> problems,
  ) => parseDestinationPattern(pattern, handler, problems)?.variables;

  /// [parseDestination] with the length of the pattern's literal text,
  /// which a protocol may limit (a callback's data).
  static ({Set<String> variables, int literalLength})? parseDestinationPattern(
    String pattern,
    String handler,
    List<String> problems,
  ) {
    final variables = <String>{};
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
        i = end + 1;
      } else if (char == '*' && i != pattern.length - 1) {
        problems.add('$handler: * is only allowed at the end of "$pattern"');
        return null;
      } else {
        if (char != '*') literal++;
        i++;
      }
    }
    return (variables: variables, literalLength: literal);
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

// `@SendTo`: on a message handler (its result is sent on), or on a
// `@Controller` class (the results of its handlers are).
final class _SendToPlacement extends CheckedPlacement {
  const _SendToPlacement() : super(const [_sendTo]);

  @override
  String? problem(AnnotationSite site) => switch (site.kind) {
    PlaceKind.method
        when _messageMapping.hasAnnotationOf(site.element) ||
            _exceptionHandler.hasAnnotationOf(site.element) =>
      null,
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
