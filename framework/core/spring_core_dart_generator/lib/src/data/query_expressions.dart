// The `:#{...}` expressions of a `@Query` method, compiled to Dart.
//
// The starter evaluates the SpEL of a `:#{...}` marker at each call, from the
// method's arguments (its variables `#name`, `#p0`, `#a0`, `#root` the list of
// the arguments, `#entityName`, `#methodName`, `@bean` the beans, and the bare
// names of the `EvaluationContextExtension`s: Spring Security's `principal`);
// the build knows the method's types, so `compileSpel` writes what the
// interpreter would do as a function of the `SpelInput` the starter's
// `QueryExpressionContext.input` gives:
//
// ```dart
// // @Query('select * from books where title = :#{#book.title}')
// // Future<List<Book>> sameTitle(Book book);
// expressions: [_$spelBookTitle],
// ...
// // <library>.spring.spel.dart:
// Object? _$spelBookTitle(SpelInput input) =>
//     (input.arguments[0] as Book).title;
// ```
//
// Identical expressions of one generated library share that top-level
// function, in the part `<library>.spring.spel.dart`.
//
// The scanner compiles each expression to learn whether it compiles (and to
// report its problems), with plain reads of the arguments; the emitter
// compiles it again with casts that name the types, which only it can write.

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart'
    show Expression, literalNum, literalString, literalTrue, refer;
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_declarations.dart';
import 'package:spring_core_dart_generator/src/data/query_extensions.dart';

/// Compiles [text], an expression of the `@Query` method [member] of a
/// repository in [repository].
///
/// [beans] are the application's beans by name (the others are known to
/// the run time only, so a member of one is left to the interpreter).
/// [extensions] give bare names (`principal`): those of the extensions the
/// build compiles through compile, those the others add are interpreted,
/// and a name of one the application lacks is a problem naming the package
/// that gives it. [cast] gives the code that reads an argument, a bean or
/// an extension's root as its type: the scanner passes the value itself,
/// the emitter a cast to the type.
///
/// ```dart
/// compileQueryExpression(
///   '#book.title',
///   repository: library,
///   member: member,
///   beans: const {},
///   cast: (value, type) => value,
/// ); // SpelCompiled: input.arguments[0].title
/// ```
SpelCompilation compileQueryExpression(
  String text, {
  required LibraryElement repository,
  required ProxyMember member,
  required Map<String, InterfaceType> beans,
  required Expression Function(Expression value, DartType type) cast,
  QueryExtensions? extensions,
}) {
  final known = extensions ?? QueryExtensions.none;
  // The generated code is not a part of the repository's library: it sees
  // the public members of its classes, as `dart:core` does.
  final library = repository.typeProvider.objectType.element.library;
  final provider = library.typeProvider;
  final unknown = library.typeSystem.leastUpperBound(
    provider.objectType,
    provider.nullType,
  );
  final input = refer('input');
  final arguments = input.property('arguments');
  final added = known.added;

  // An argument as its type, when the type can be written in a field.
  SpelBinding argument(int index, DartType type) {
    final value = arguments.index(literalNum(index));
    return type is InterfaceType &&
            !type.isDartCoreObject &&
            !_hasTypeParameter(type)
        ? SpelBinding(type, cast(value, type))
        : SpelBinding(unknown, value);
  }

  // The interpreter sets `#p0`, `#a0` and `#name` for each argument, then
  // `#entityName` and `#methodName`: a later name replaces an earlier one.
  final variables = <String, SpelBinding>{};
  for (final (index, parameter) in member.parameters.indexed) {
    final binding = argument(index, parameter.type);
    variables['p$index'] = binding;
    variables['a$index'] = binding;
    variables[parameter.name] = binding;
  }
  for (final name in ['entityName', 'methodName']) {
    variables[name] = SpelBinding(
      provider.stringType,
      cast(
        input.property('variables').index(literalString(name, raw: true)),
        provider.stringType,
      ),
    );
  }

  return compileSpel(
    text,
    SpelScope(
      library: library,
      variables: variables,
      root: SpelBinding(provider.listType(unknown), arguments),
      beans: (name) {
        // `@environment` is the context's, unless the application has a
        // bean of that name.
        if (name == 'environment' && !beans.containsKey(name)) {
          return null;
        }
        final read = input
            .property('beans')
            .nullChecked
            .property('getBeanByName')
            .call([literalString(name, raw: true)]);
        final type = beans[name];
        return type == null
            ? SpelBinding(provider.objectType, read)
            : SpelBinding(type, cast(read, type));
      },
      environment: input.property('environment').nullChecked,
      extensions: known.spel(input, cast),
      missingName: known.missing,
      memberPolicy: spelMemberPolicies(library),
      open: added.undeclared,
      otherExtensions: added.undeclaredNames,
      addedVariables: added.variables,
      addedNames: added.names,
      addedMember: added.members.isEmpty ? null : added.addsMember,
      untypedProperty: (target, name, nullSafe) => input
          .property('property')
          .call(
            [target, literalString(name, raw: true)],
            {
              if (nullSafe) 'nullSafe': literalTrue,
            },
          ),
    ),
  );
}

// Whether [type] is, or has among its type arguments, a type parameter (of
// a generic method): it cannot be written in the field of the class.
bool _hasTypeParameter(DartType type) =>
    type is TypeParameterType ||
    (type is InterfaceType && type.typeArguments.any(_hasTypeParameter));
