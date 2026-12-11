import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Evaluates an expression of one of the application's annotations on a
/// call: by the function the build compiled when there is one, and by the
/// interpreter when there is none or when the function throws.
@Component()
class MethodExpressions {
  MethodExpressions(this.introspector);

  /// What lets the interpreter read the properties of `@Introspected`
  /// classes.
  final Introspector introspector;

  final _parser = SpelExpressionParser();
  final _parsed = <String, Expression>{};

  /// Which evaluated each expression, in order: `compiled` or
  /// `interpreted`.
  final List<String> answers = [];

  /// The value of the expression [text], whose compiled form is
  /// [compiled], on a call with [arguments] (`#name`, `#p0`, `#a0`) and
  /// the [root] object. The compiled function reads a [result] or an
  /// [element] from its `SpelInput`; the interpreter reads them where the
  /// annotation declares them: as [variables] (`#result`) or as names of
  /// the [root] (`filterObject`).
  Object? evaluate(
    String text,
    CompiledExpression? compiled, {
    required List<Object?> arguments,
    required List<String> parameterNames,
    Object? root,
    Object? result,
    Object? element,
    Map<String, Object?> variables = const {},
  }) {
    if (compiled != null) {
      try {
        final value = compiled.evaluate(
          SpelInput(arguments, root: root, result: result, element: element),
        );
        answers.add('compiled');
        return value;
      } on Object {
        // The interpreter answers below: its value or its error.
      }
    }
    final context = StandardEvaluationContext(root)
      ..addPropertyAccessor(IntrospectionPropertyAccessor(introspector))
      ..addMethodResolver(IntrospectionMethodResolver(introspector));
    for (final (index, argument) in arguments.indexed) {
      context
        ..setVariable('p$index', argument)
        ..setVariable('a$index', argument);
      if (index < parameterNames.length) {
        context.setVariable(parameterNames[index], argument);
      }
    }
    variables.forEach(context.setVariable);
    answers.add('interpreted');
    return (_parsed[text] ??= _parser.parseExpression(text)).getValue(context);
  }
}
