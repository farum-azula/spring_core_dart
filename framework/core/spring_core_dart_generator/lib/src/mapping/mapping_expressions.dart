// The SpEL of a `@PropertyMapping` (`expression`, `defaultExpression`,
// `conditionExpression`), compiled by the build's one SpEL compiler into
// the generated method: no interpreter runs while a mapper maps.
//
// An expression sees the method's parameters as `#name`, the mapper as
// `#root` (so a bare `name` or `method()` is the mapper's), the beans of
// the module, of the context (`environment`) and of the starters as
// `@name` (each injected into a field of the generated class; one a
// starter registers only under a condition as an `ObjectProvider`, asked
// at the call) and property placeholders `${key:default}`, resolved once
// when the mapper is made (each a field too):
//
// ```dart
// @PropertyMapping(target: 'placedAt', expression: '@clock.now()')
// @PropertyMapping(target: 'currency', expression: r"${app.currency:EUR}")
// ```
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_beans.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_declarations.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_scope.dart';

/// A compiled expression: its code and the static type of its value.
final class MappingExpression {
  /// [code] of [type].
  const MappingExpression(this.code, this.type);

  /// The code computing the value.
  final Expression code;

  /// Its static type.
  final DartType type;
}

final _placeholder = RegExp(r'\$\{[^}]*\}');

/// Compiles [text], the [attribute] of a mapping of a method, with
/// [parameters] as its variables (those in [nonNull] known non-null, as the
/// method has returned for `null` before). Throws a [MappingProblem] for an
/// expression with problems, or one only the interpreter could run.
MappingExpression compileMappingExpression(
  MapperScope scope,
  String text, {
  required String attribute,
  required List<FormalParameterElement> parameters,
  Set<String> nonNull = const {},
}) {
  final where = "$attribute '$text'";
  // `${...}` becomes a variable bound to a field set when the mapper is
  // made; inside a text literal the interpreter would not resolve it
  // either, so the build says so.
  final placeholders = <String, String>{};
  final source = text.replaceAllMapped(_placeholder, (match) {
    if (_inQuotes(text, match.start)) {
      throw MappingProblem(
        '$where: the placeholder ${match[0]} is inside a text literal, where '
        'it stays as written. Write it outside the quotes: '
        "${match[0]} + 'suffix'.",
      );
    }
    final variable = '__placeholder${placeholders.length}';
    placeholders[variable] = match[0]!;
    return '#$variable';
  });
  // The generated class is another library: it sees the public members of
  // the types, as `dart:core` does.
  final library = scope.typeProvider.objectType.element.library;
  final string = scope.typeProvider.stringType;
  final variables = <String, SpelBinding>{
    for (final parameter in parameters)
      ?parameter.name: SpelBinding(
        nonNull.contains(parameter.name)
            ? scope.nonNull(parameter.type)
            : parameter.type,
        refer(parameter.name!),
      ),
    for (final MapEntry(key: variable, value: placeholder)
        in placeholders.entries)
      variable: SpelBinding(
        string,
        refer(scope.placeholderField(placeholder)),
      ),
  };
  final beanNames = [
    for (final MapEntry(:key, :value) in scope.beans.entries)
      if (!value.type.element.isPrivate) key,
    ...scope.otherBeans.keys,
  ];
  final result = compileSpel(
    source,
    SpelScope(
      library: library,
      variables: variables,
      root: SpelBinding(scope.type, refer('this')),
      beans: (name) {
        if (scope.beans[name] case final bean?) {
          return bean.type.element.isPrivate
              ? null
              : SpelBinding(
                  bean.type,
                  refer(scope.beanField(name, bean.type)),
                );
        }
        return switch (scope.otherBeans[name]) {
          null => null,
          SpelBean(:final type, condition: null) => SpelBinding(
            type,
            refer(scope.beanField(name, type)),
          ),
          SpelBean(:final type, :final String condition) => SpelBinding(
            type,
            _provided(scope, name, type, condition),
          ),
        };
      },
      beanNames: beanNames,
      memberPolicy: spelMemberPolicies(library),
    ),
  );
  switch (result) {
    case SpelCompiled(:final code, :final type):
      return MappingExpression(code, type);
    case SpelUnsupported(:final construct):
      throw MappingProblem(
        "$where: the build compiles a mapper's expressions, and it cannot "
        'compile $construct. Call a method of the mapper instead '
        "(a bare name is the mapper's: `format(#order.total)`).",
      );
    case SpelInvalid(:final problems):
      final unknownBean = problems.any(
        (p) => p.message.toLowerCase().contains('bean'),
      );
      throw MappingProblem(
        '$where: ${problems.join('; ')}.'
        '${unknownBean ? ' An expression names the beans of this module, '
                  "the context's and those of the starters; inject another "
                  "into the mapper's constructor and call it by its field "
                  'name.' : ''}',
      );
  }
}

// The bean [name] of [type] through the provider field of the mapper, at
// the call: an auto-configuration registers it only under [condition], so
// when it is absent the call fails naming both.
// `(_x.getIfAvailable() ??
//     (throw NoSuchBeanDefinitionException.conditional(...)))`
Expression _provided(
  MapperScope scope,
  String name,
  InterfaceType type,
  String condition,
) {
  final absent =
      refer(
        'NoSuchBeanDefinitionException',
        'package:spring_core_dart/spring_core_dart.dart',
      ).newInstanceNamed('conditional', [
        literalString(name, raw: true),
        literalString(condition, raw: true),
      ]);
  return refer(scope.providerField(name, type))
      .property('getIfAvailable')
      .call([])
      .ifNullThen(absent.thrown.parenthesized)
      .parenthesized;
}

// Whether [offset] of [text] is inside a SpEL text literal ('...' or
// "...", a doubled quote standing for one).
bool _inQuotes(String text, int offset) {
  String? quote;
  for (var i = 0; i < offset; i++) {
    final char = text[i];
    if (quote == null) {
      if (char == "'" || char == '"') {
        quote = char;
      }
    } else if (char == quote) {
      if (i + 1 < offset && text[i + 1] == quote) {
        i++;
      } else {
        quote = null;
      }
    }
  }
  return quote != null;
}
