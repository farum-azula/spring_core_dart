// A repository query that reads the current user, cached with a key that
// does not: every user would get the rows cached for the first one. The
// build refuses it, with the repository's other problems; what the query
// and the key read is told by cached_caller_reads.dart, which the language
// server shares.

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/data/cached_caller_reads.dart';
import 'package:spring_core_dart_generator/src/data/query_extensions.dart';

// The cache annotations, matched by URL (the generator does not depend on
// the cache starter).
const _annotations = 'package:spring_boot_starter_cache/src/annotations.dart';
const _cacheable = TypeChecker.fromUrl('$_annotations#Cacheable');
const _cachePut = TypeChecker.fromUrl('$_annotations#CachePut');
const _caching = TypeChecker.fromUrl('$_annotations#Caching');
const _cacheConfig = TypeChecker.fromUrl('$_annotations#CacheConfig');

/// The problems of the repository method [where] of [repository] whose
/// query expressions are [expressions], when a cache annotation among
/// [methodAnnotations] (the method's own) or on [repository] caches it: a
/// query that reads who calls (a name of an extension whose description
/// has `callerNames`, Spring Security's) needs a key that reads it too,
/// `authentication` or `principal` when the query reads one of them, any
/// name of the extension when it reads only others (`hasRole('ADMIN')`).
/// A cache annotation that names a `keyGenerator` or a `cacheResolver`, or
/// whose interface's `@CacheConfig` does, is left to them: they decide
/// what keeps the entries of the users apart.
///
/// [parameters] are the method's, for the key the problem suggests.
List<String> cachedCallerQueryProblems(
  String where, {
  required Iterable<String> expressions,
  required List<DartObject> methodAnnotations,
  required InterfaceElement repository,
  required List<String> parameters,
  required QueryExtensions extensions,
}) {
  final descriptions = [
    for (final extension in extensions.known) extension.description,
  ];
  final query = CallerReads.of(expressions, descriptions);
  if (query.isEmpty) {
    return const [];
  }
  final configured = _cacheConfig
      .annotationsOf(repository, throwOnUnresolved: false)
      .any(_decides);
  return [
    for (final annotation in [
      ...methodAnnotations,
      for (final checker in const [_cacheable, _cachePut, _caching])
        ...checker.annotationsOf(repository, throwOnUnresolved: false),
    ])
      for (final operation in _operationsOf(annotation))
        ?cachedCallerQueryProblem(
          where,
          query: query,
          operation: CachedQueryOperation(
            operation.type?.element?.name ?? 'Cacheable',
            cacheNames: _cacheNames(operation),
            key: _text(operation, 'key'),
            decided: configured || _decides(operation),
          ),
          parameters: parameters,
          extensions: descriptions,
        ),
  ];
}

// Whether [annotation] names a key generator or a cache resolver.
bool _decides(DartObject annotation) => [
  'keyGenerator',
  'cacheResolver',
].any((field) => _text(annotation, field).isNotEmpty);

// The `@Cacheable` and `@CachePut` of [annotation]: itself, or those it
// holds (`@Caching`).
List<DartObject> _operationsOf(DartObject annotation) {
  final type = annotation.type;
  if (type == null) {
    return const [];
  }
  if (_cacheable.isAssignableFromType(type) ||
      _cachePut.isAssignableFromType(type)) {
    return [annotation];
  }
  if (_caching.isAssignableFromType(type)) {
    return [
      for (final field in const ['cacheable', 'put'])
        ...?ConstantReader(annotation).peek(field)?.listValue,
    ];
  }
  return const [];
}

// The caches [operation] names: its `value`, then its `cacheNames`.
List<String> _cacheNames(DartObject operation) {
  final reader = ConstantReader(operation);
  return [
    if (_text(operation, 'value') case final value when value.isNotEmpty) value,
    for (final cache
        in reader.peek('cacheNames')?.listValue ?? const <DartObject>[])
      ?cache.toStringValue(),
  ];
}

// The text of the field [field] of [annotation]; empty when it has none.
String _text(DartObject annotation, String field) {
  final value = ConstantReader(annotation).peek(field);
  return value != null && value.isString ? value.stringValue.trim() : '';
}
