// What a cached repository query reads of the user who calls, and whether
// the key of its cache annotation reads enough of it to keep the entries of
// the users apart, without the analyzer: the build checks the repositories
// with it, the language server the editor's text (query_syntax.dart
// exports it), in the same words.
//
// ```dart
// // A build error: one entry for every user.
// @Cacheable('notes')
// @Query('select * from notes where owner = :#{authentication?.name}')
// Future<List<Note>> findMine();
//
// // One entry for each user.
// @Cacheable('notes', key: 'authentication?.name')
// @Query('select * from notes where owner = :#{authentication?.name}')
// Future<List<Note>> findMine();
// ```

import 'package:spring_core_dart/expression.dart' as spel;
// The names an expression reads of its root are the runtime's to tell.
// ignore: implementation_imports
import 'package:spring_core_dart/src/expression/root_names.dart';
import 'package:spring_core_dart_generator/src/data/query_extension_descriptions.dart';

/// A `@Cacheable` or a `@CachePut` of a repository method, as written.
final class CachedQueryOperation {
  /// The [annotation] (`Cacheable`) of [cacheNames], whose key is [key]
  /// (empty for none); [decided] when a `keyGenerator` or a
  /// `cacheResolver` decides its keys (named on it, or on its interface's
  /// `@CacheConfig`).
  const CachedQueryOperation(
    this.annotation, {
    this.cacheNames = const [],
    this.key = '',
    this.decided = false,
  });

  /// The name of the annotation: `Cacheable`, `CachePut`.
  final String annotation;

  /// The caches it names.
  final List<String> cacheNames;

  /// The SpEL of its key; empty when it has none.
  final String key;

  /// Whether a key generator or a cache resolver decides its keys.
  final bool decided;

  /// The annotation as a message shows it: `@Cacheable('notes')`.
  String get shown =>
      "@$annotation(${cacheNames.map((cache) => "'$cache'").join(', ')})";
}

/// What expressions read of the user who calls, through the extensions
/// whose names depend on the caller (a description with `callerNames`,
/// Spring Security's).
final class CallerReads {
  const CallerReads._(this.identity, this.names);

  /// What [expressions] read through [extensions]. A text with a
  /// `${...}` placeholder, or that does not parse, reads nothing the build
  /// can tell.
  factory CallerReads.of(
    Iterable<String> expressions,
    Iterable<QueryExtensionDescription> extensions,
  ) {
    final callers = [
      for (final extension in extensions)
        if (extension.callerNames.isNotEmpty) extension,
    ];
    var identity = false;
    final names = <String>{};
    if (callers.isEmpty) {
      return const CallerReads._(false, []);
    }
    for (final text in expressions) {
      // The run time resolves `${property}` placeholders first.
      if (text.contains(r'${')) {
        continue;
      }
      final spel.SpelExpression parsed;
      try {
        parsed = spel.SpelExpressionParser().parseRaw(text);
      } on spel.ParseException {
        continue;
      }
      for (final root in spelRootNames(parsed.ast)) {
        for (final extension in callers) {
          // `security.principal` reads the extension's `principal`.
          final name = root.name == extension.id
              ? root.member ?? root.name
              : root.name;
          final who =
              extension.callerNames.contains(name) || name == extension.id;
          if (who) {
            identity = true;
          }
          if (who || extension.names.contains(name)) {
            names.add(name);
          }
        }
      }
    }
    return CallerReads._(identity, [...names]);
  }

  /// Whether the expressions read who calls (`authentication`,
  /// `principal`), not only what depends on the caller (`hasRole(...)`).
  final bool identity;

  /// The names of the user they read, in the order they come.
  final List<String> names;

  /// Whether they read nothing of the user.
  bool get isEmpty => names.isEmpty;

  /// Whether a key that reads [key] keeps apart the entries of the users
  /// these reads tell apart: one that reads who calls when these do, any
  /// name of the user otherwise.
  bool keptApartBy(CallerReads key) => identity ? key.identity : !key.isEmpty;
}

/// The problem of [operation], a cache annotation of the repository method
/// [where] whose query reads [query] of the user who calls; null when it
/// reads nothing of the user, its key reads enough of it, or a key
/// generator or a cache resolver decides its keys. [parameters] are the
/// method's, for the key the problem suggests.
///
/// ```dart
/// cachedCallerQueryProblem(
///   'NoteRepository.findMine',
///   query: CallerReads.of(['authentication?.name'], [securityQueryExtension]),
///   operation: const CachedQueryOperation('Cacheable', cacheNames: ['notes']),
///   parameters: const [],
///   extensions: const [securityQueryExtension],
/// ); // NoteRepository.findMine: its query reads the current user ...
/// ```
String? cachedCallerQueryProblem(
  String where, {
  required CallerReads query,
  required CachedQueryOperation operation,
  required List<String> parameters,
  required Iterable<QueryExtensionDescription> extensions,
}) {
  if (query.isEmpty || operation.decided) {
    return null;
  }
  final key = operation.key.trim();
  if (key.isNotEmpty && query.keptApartBy(CallerReads.of([key], extensions))) {
    return null;
  }
  final suggestion = [
    'authentication?.name',
    for (final parameter in parameters) '#$parameter',
  ].join(" + ':' + ");
  final keyed = key.isEmpty
      ? 'keys its entries by the arguments alone'
      : "keys its entries by '$key'";
  return '$where: its query reads the current user '
      '(${query.names.join(', ')}), and ${operation.shown} $keyed: every '
      'user would get the rows cached for another one. Read the user in the '
      'key too (key: "$suggestion"), or name a keyGenerator or a '
      'cacheResolver that keeps the entries of the users apart';
}
