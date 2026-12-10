import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';
import 'package:spring_core_dart_generator/query_syntax.dart';

/// The `@Cacheable` and `@CachePut` that cache the repository method
/// [method], as its text writes them: on the method, in a `@Caching`, or on
/// its interface; each with the annotation the editor marks. A key
/// generator or a cache resolver the operation or the interface's
/// `@CacheConfig` names decides its keys.
List<(Annotation, CachedQueryOperation)> cachedQueryOperations(
  MethodDeclaration method,
) {
  final type = method.thisOrAncestorOfType<ClassDeclaration>();
  final onType = type?.metadata ?? const <Annotation>[];
  final configured = onType.any(
    (annotation) =>
        annotationName(annotation) == 'CacheConfig' &&
        _decides(annotation.arguments),
  );
  return [
    for (final annotation in [...method.metadata, ...onType])
      for (final (name, arguments) in _operationsOf(annotation))
        (
          annotation,
          CachedQueryOperation(
            name,
            cacheNames: [
              ?stringValue(_positional(arguments)),
              ...stringList(_named(arguments, 'cacheNames')),
            ],
            key: stringValue(_named(arguments, 'key')) ?? '',
            decided: configured || _decides(arguments),
          ),
        ),
  ];
}

// The `@Cacheable` and `@CachePut` of [annotation], with their arguments:
// itself, or those it holds (`@Caching(cacheable: [...], put: [...])`).
List<(String, ArgumentList?)> _operationsOf(Annotation annotation) {
  final name = annotationName(annotation);
  if (name case 'Cacheable' || 'CachePut') {
    return [(name, annotation.arguments)];
  }
  if (name != 'Caching') {
    return const [];
  }
  return [
    for (final field in const ['cacheable', 'put'])
      if (_named(annotation.arguments, field) case final ListLiteral list)
        for (final element in list.elements) ?_operation(element),
  ];
}

// `Cacheable('notes')`, `const CachePut('notes')` or `Cacheable.of(...)`
// in a `@Caching`: its type and arguments.
(String, ArgumentList)? _operation(CollectionElement element) {
  final (name, arguments) = switch (element) {
    InstanceCreationExpression(:final constructorName, :final argumentList) => (
      constructorName.type.name.lexeme,
      argumentList,
    ),
    MethodInvocation(:final target, :final methodName, :final argumentList) => (
      target is SimpleIdentifier ? target.name : methodName.name,
      argumentList,
    ),
    _ => (null, null),
  };
  if (arguments == null || (name != 'Cacheable' && name != 'CachePut')) {
    return null;
  }
  return (name!, arguments);
}

// Whether [arguments] name a key generator or a cache resolver.
bool _decides(ArgumentList? arguments) => [
  'keyGenerator',
  'cacheResolver',
].any((field) => (stringValue(_named(arguments, field)) ?? '').isNotEmpty);

// The first positional argument of [arguments]; `null` when there is none.
Expression? _positional(ArgumentList? arguments) {
  for (final argument in arguments?.arguments ?? <Argument>[]) {
    if (argument is! NamedArgument) {
      return argument.argumentExpression;
    }
  }
  return null;
}

// The named argument [name] of [arguments]; `null` when it is absent.
Expression? _named(ArgumentList? arguments, String name) {
  for (final argument in arguments?.arguments ?? <Argument>[]) {
    if (argument is NamedArgument && argument.name.lexeme == name) {
      return argument.argumentExpression;
    }
  }
  return null;
}
