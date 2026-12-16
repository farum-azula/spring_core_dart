// spring_boot_starter_ai's part of the module build (its A2UI functions): where
// `@A2uiFunctionMapping` goes, what its method takes and returns, and the
// names of the module's A2UI functions.
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';

// Matched by URL (the generator does not depend on the starter).
const _functionMapping = TypeChecker.fromUrl(
  'package:spring_boot_starter_ai/src/a2ui/a2ui_function.dart'
  '#A2uiFunctionMapping',
);
const _introspected = TypeChecker.typeNamedLiterally(
  'Introspected',
  inPackage: 'spring_core_dart',
);

/// The functions of A2UI's basic catalog (protocol 1.0), which the
/// starter's catalog holds beside the application's: an application's
/// function of one of these names is refused.
const List<String> a2uiBasicFunctions = [
  'required',
  'regex',
  'length',
  'numeric',
  'email',
  'formatString',
  'formatNumber',
  'formatCurrency',
  'formatDate',
  'pluralize',
  'openUrl',
  'and',
  'or',
  'not',
];

// An A2UI identifier (UAX #31 with XID_Start and XID_Continue, as A2UI
// checks names): a letter, a letter number or `_` first, then those,
// digits, combining marks and connector punctuation.
final RegExp _identifier = RegExp(
  r'^[\p{L}\p{Nl}_][\p{L}\p{Nl}\p{Mn}\p{Mc}\p{Nd}\p{Pc}]*$',
  unicode: true,
);

/// What the build of a module knows of its A2UI functions: the method of
/// each name, to find two of one name.
final class A2uiModuleModel {
  /// The method (`Class.method`) of each function's name.
  final functions = <String, String>{};
}

/// The part of `spring_boot_starter_ai` in the module build: its A2UI
/// functions (the Flutter AI starter's apps reach it through the AI
/// starter).
///
/// `@A2uiFunctionMapping` is a `@BeanMethodAnnotation()`: the core writes
/// each such method into its bean's `annotatedMethods` (its parameter, its
/// result's type, a closure that calls it), from which the starter makes
/// the method's `A2uiFunction` at start. This part says where the
/// annotation goes (a public instance method of a bean), what the method
/// must be (one required positional parameter of an `@Introspected` class
/// with a constructor, the function's arguments; no `Stream` for a
/// result), which names are refused (no A2UI identifier, a function of
/// A2UI's basic catalog, two functions of one name in the module), and
/// that the arguments are read from JSON and validated, the result
/// written to JSON. A module without such a method gets nothing of it.
final class A2uiGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const A2uiGeneration();

  @override
  String get package => 'spring_boot_starter_ai';

  @override
  List<String> get markers => const ['@A2uiFunctionMapping'];

  @override
  List<AnnotationPlacement> get placements => const [
    MethodPlacement(
      [_functionMapping],
      does: "the A2UI surfaces call it as a function of the app's catalog",
    ),
  ];

  @override
  void scanClass(ClassElement element, ModuleScan scan) {
    final model = scan.module.packageModel(A2uiModuleModel.new);
    for (final method in element.methods) {
      final mapping = _functionMapping.firstAnnotationOf(method);
      if (mapping == null) {
        continue;
      }
      final subject = '${element.displayName}.${method.displayName}';
      scan
        ..collectErrors(() => _checkParameters(subject, method))
        ..collectErrors(() => _checkResult(subject, method))
        ..collectErrors(() => _checkName(subject, method, mapping, model));
    }
  }

  @override
  AnnotatedMethodNeeds? methodNeeds(
    InterfaceType annotation,
    MethodElement method,
    ModuleScan scan,
  ) => _functionMapping.isExactlyType(annotation)
      ? (
          result: IntrospectionNeed.write,
          parameters: [
            for (final _ in method.formalParameters)
              IntrospectionNeed.read | IntrospectionNeed.validate,
          ],
        )
      : null;

  // One required positional parameter, of an @Introspected class with a
  // generative constructor: the function's arguments.
  static void _checkParameters(String subject, MethodElement method) {
    final parameters = method.formalParameters;
    const arguments =
        'the arguments of an A2UI function are one required positional '
        'parameter of an @Introspected class with a constructor (its fields '
        'are the arguments)';
    if (parameters.length != 1 || !parameters.single.isRequiredPositional) {
      throw InvalidGenerationSource(
        '@A2uiFunctionMapping on $subject: the method has '
        '${_describe(parameters)}, and $arguments. Put the arguments into '
        'one such class.',
        element: method,
      );
    }
    final parameter = parameters.single;
    final type = parameter.type;
    final element = type is InterfaceType ? type.element : null;
    final problem = switch (element) {
      ClassElement() when !_introspected.hasAnnotationOf(element) =>
        'a class without @Introspected',
      ClassElement(isAbstract: true) => 'an abstract class',
      ClassElement()
          when !element.constructors.any(
            (constructor) => !constructor.isFactory && !constructor.isPrivate,
          ) =>
        'a class without a public generative constructor',
      ClassElement()
          when type.nullabilitySuffix == NullabilitySuffix.question =>
        'nullable',
      ClassElement() => null,
      _ => 'no class',
    };
    if (problem != null) {
      throw InvalidGenerationSource(
        '@A2uiFunctionMapping on $subject: its parameter '
        '${parameter.displayName} is ${type.getDisplayString()}, $problem, '
        'and $arguments.',
        element: method,
      );
    }
  }

  static String _describe(List<FormalParameterElement> parameters) =>
      switch (parameters) {
        [] => 'no parameter',
        [final parameter] when parameter.isNamed =>
          'the named parameter ${parameter.displayName}',
        [final parameter] => 'the optional parameter ${parameter.displayName}',
        _ => '${parameters.length} parameters',
      };

  // A value or a Future of one: A2UI waits for a Future, and has nothing
  // that takes a Stream's values.
  static void _checkResult(String subject, MethodElement method) {
    final result = method.returnType;
    if (result.isDartAsyncStream) {
      throw InvalidGenerationSource(
        '@A2uiFunctionMapping on $subject: it returns a Stream, and an A2UI '
        'function gives one value (or a Future of one). Return the value.',
        element: method,
      );
    }
  }

  // An A2UI identifier, none of the basic catalog's names, one function
  // of each name in the module.
  static void _checkName(
    String subject,
    MethodElement method,
    DartObject mapping,
    A2uiModuleModel model,
  ) {
    final name =
        ConstantReader(mapping).peek('name')?.stringValue ?? method.displayName;
    if (!_identifier.hasMatch(name)) {
      throw InvalidGenerationSource(
        '@A2uiFunctionMapping on $subject: its name "$name" is no A2UI '
        'identifier (UAX #31: a letter or "_" first, then letters, digits '
        'or "_"). Give it another with name:.',
        element: method,
      );
    }
    if (a2uiBasicFunctions.contains(name)) {
      throw InvalidGenerationSource(
        '@A2uiFunctionMapping on $subject: its name "$name" is the name of '
        "a function of A2UI's basic catalog, which the app's catalog holds "
        'too. Give it another with name:.',
        element: method,
      );
    }
    if (model.functions[name] case final other? when other != subject) {
      throw InvalidGenerationSource(
        '@A2uiFunctionMapping on $subject: $other is a function named '
        '"$name" too, and a catalog has one function of each name. Give '
        'one of them another with name:.',
        element: method,
      );
    }
    model.functions[name] = subject;
  }
}
