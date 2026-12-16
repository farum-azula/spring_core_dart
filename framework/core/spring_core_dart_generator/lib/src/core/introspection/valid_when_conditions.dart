// The conditions of `@ValidWhen`, compiled by the build's SpEL compiler:
// each one of a described class, once every bean is known, with the class
// as `#this` (and the root of bare names), the module's beans and those of
// the context and the starters as `@name`. What is wrong is a build error
// of the class; what compiled is written into the class's description, the
// annotation with the function of its condition:
//
// ```dart
// // @ValidWhen('#this.endsAt > #this.startsAt', field: 'endsAt')
// Object? _$validWhen0(SpelInput input) =>
//     SpelOperations.compare(
//       ValidWhen.operand((input.root as Meeting).endsAt),
//       ValidWhen.operand((input.root as Meeting).startsAt),
//     ) > 0;
// // annotations: [ValidWhen(r'#this.endsAt > #this.startsAt',
// //     field: r'endsAt', compiled: _$validWhen0)]
// ```

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart'
    show Expression, literalString, refer;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/core/builder/code_writer.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/introspection/introspection_model.dart';
import 'package:spring_core_dart_generator/src/core/spel/member_expressions.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_beans.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_declarations.dart';

const _springUrl = 'package:spring_core_dart/spring_core_dart.dart';

const TypeChecker _validWhen = TypeChecker.typeNamedLiterally(
  'ValidWhen',
  inPackage: 'spring_core_dart',
);

/// Compiles the `@ValidWhen` conditions of the classes [build]'s module
/// describes, every bean known: a condition that does not compile, that
/// gives no `bool`, or whose `field:` the class does not have is a build
/// error of its class; each one that compiles is written into the class's
/// description with its function (`IntrospectionModel.annotationWriters`).
Future<void> compileValidWhenConditions(ModuleBuild build) async {
  final models = [
    for (final model in build.module.introspections)
      if (model.annotations.any(_isValidWhen)) model,
  ];
  if (models.isEmpty) {
    return;
  }
  final beans = SpelExpressionCheck.of(build).beans;
  final others = (await SpelBeans.of(build)).forModule(build.module);
  for (final model in models) {
    for (final annotation in model.annotations.where(_isValidWhen)) {
      build.collectErrors(
        () => _compile(model, annotation, beans, others),
      );
    }
  }
}

bool _isValidWhen(DartObject annotation) => switch (annotation.type) {
  final InterfaceType type => _validWhen.isExactlyType(type),
  _ => false,
};

void _compile(
  IntrospectionModel model,
  DartObject annotation,
  Map<String, InterfaceType> beans,
  Map<String, SpelBean> others,
) {
  final reader = ConstantReader(annotation);
  final expression = reader.read('expression').stringValue;
  final field = reader.peek('field')?.stringValue;
  final type = model.type;
  final element = model.element;
  final owner = element.displayName;
  final properties = [for (final property in model.properties) property.name];
  if (field != null && !properties.contains(field)) {
    final best = closestName(field, properties);
    throw InvalidGenerationSource(
      "@ValidWhen(field: '$field') on $owner: $owner has no field $field"
      "${best == null ? '.' : "; did you mean '$best'?"}"
      '${properties.isEmpty ? '' : ' Its fields: ${properties.join(', ')}.'}',
      element: element,
    );
  }
  final where = "@ValidWhen on $owner: the expression '$expression'";
  switch (compileSpel(
    expression,
    _scope(type, beans, others, (value, type) => value),
  )) {
    case SpelInvalid(:final problems):
      throw InvalidGenerationSource(
        [for (final problem in problems) _invalid(where, problem)].join('\n'),
        element: element,
      );
    case SpelUnsupported(:final construct):
      throw InvalidGenerationSource(
        '$where uses $construct, which the build cannot compile, and the '
        'build compiles every @ValidWhen condition. Call a method of the '
        'class or of a bean instead.',
        element: element,
      );
    case SpelCompiled(type: final result) when !result.isDartCoreBool:
      throw InvalidGenerationSource(
        '$where gives a ${result.getDisplayString()}, and a condition gives '
        'a bool. Compare it (`#this.count > 0`, `#this.name != null`).',
        element: element,
      );
    case SpelCompiled():
      model.annotationWriters[annotation] = (writer) =>
          _written(writer, model, annotation, expression, beans, others);
  }
}

// The annotation as the description writes it: as it is written, with the
// function of its condition (`compiled: _$validWhen0`).
Expression _written(
  CodeWriter writer,
  IntrospectionModel model,
  DartObject annotation,
  String expression,
  Map<String, InterfaceType> beans,
  Map<String, SpelBean> others,
) {
  final element = model.element;
  final result = compileSpel(
    expression,
    _scope(
      model.type,
      beans,
      others,
      (value, type) => value.asA(writer.anyType(type, element)),
    ),
  );
  if (result is! SpelCompiled) {
    throw StateError(
      "@ValidWhen('$expression') on ${element.displayName} compiled when "
      'the module was scanned, not now.',
    );
  }
  final function = writer.topLevelFunction(
    'validWhen',
    CodeWriter.objectOrNull,
    [('input', refer('SpelInput', _springUrl))],
    result.code.code,
  );
  final revived = ConstantReader(annotation).revive();
  return refer('ValidWhen', _springUrl).constInstance(
    [
      for (final argument in revived.positionalArguments)
        writer.constant(argument, element),
    ],
    {
      for (final MapEntry(:key, :value) in revived.namedArguments.entries)
        if (key != 'compiled') key: writer.constant(value, element),
      'compiled': function,
    },
  );
}

// What a condition of [type] sees: the object as `#this`, `#root` and the
// root of bare names; the module's [beans] and the [others] as `@name`,
// each read through `SpelInput.bean` (with its condition, for a bean of a
// starter registered under one); a nullable operand of a comparison
// through `ValidWhen.operand`, so the rule passes when it is null.
SpelScope _scope(
  InterfaceType type,
  Map<String, InterfaceType> beans,
  Map<String, SpelBean> others,
  Expression Function(Expression value, DartType type) cast,
) {
  final core = type.element.library.typeProvider.objectType.element.library;
  final input = refer('input');
  return SpelScope(
    library: core,
    root: SpelBinding(type, cast(input.property('root'), type)),
    beans: (name) {
      final other = others[name];
      final known = beans[name] ?? other?.type;
      if (known == null) {
        return null;
      }
      final condition = beans.containsKey(name) ? null : other?.condition;
      final read = input
          .property('bean')
          .call(
            [literalString(name, raw: true)],
            {
              if (condition != null)
                'condition': literalString(condition, raw: true),
            },
          );
      return SpelBinding(known, cast(read, known));
    },
    beanNames: [...beans.keys, ...others.keys],
    memberPolicy: spelMemberPolicies(core),
    comparedOperand: (operand) =>
        refer('ValidWhen', _springUrl).property('operand').call([operand]),
  );
}

// [problem] of the expression [where] names, as a sentence.
String _invalid(String where, SpelProblem problem) {
  final at = problem.position < 0 ? '' : ' at position ${problem.position}';
  final message = problem.message;
  return '$where is invalid$at: '
      '${message.endsWith('.') ? message : '$message.'}';
}
