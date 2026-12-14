import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';

/// What one `@ConditionalOnProperty` asks of one property: [key] set to
/// [havingValue] (any value but `false` without one), or missing when
/// [matchIfMissing].
final class PropertyCondition {
  /// The condition on [key].
  const PropertyCondition(
    this.key, {
    this.havingValue,
    this.matchIfMissing = false,
  });

  /// The property, in its canonical form: lower case, without dashes or
  /// underscores, as relaxed binding compares names.
  final String key;

  /// The value the property must have, in lower case; `null` for any
  /// value but `false`.
  final String? havingValue;

  /// Whether a missing property matches too.
  final bool matchIfMissing;

  /// Whether no value of the property satisfies both this condition and
  /// [other]: two different values asked, or a value of `false` against
  /// any value but `false`. Both matching a missing property share it.
  bool excludes(PropertyCondition other) {
    if (key != other.key || (matchIfMissing && other.matchIfMissing)) {
      return false;
    }
    final mine = havingValue;
    final theirs = other.havingValue;
    if (mine != null && theirs != null) {
      return mine != theirs;
    }
    return (mine ?? theirs) == 'false';
  }

  /// The conditions of the `@ConditionalOnProperty` annotations among
  /// [annotations], one for each property an annotation names.
  static List<PropertyCondition> of(List<Annotation> annotations) => [
    for (final annotation in annotations)
      if (annotationName(annotation) == 'ConditionalOnProperty')
        ..._conditions(
          _isNames(annotation)
              ? stringList(positionalArgument(annotation))
              : [?stringValue(positionalArgument(annotation))],
          prefix: stringValue(namedArgument(annotation, 'prefix')) ?? '',
          havingValue: stringValue(namedArgument(annotation, 'havingValue')),
          matchIfMissing: switch (namedArgument(annotation, 'matchIfMissing')) {
            BooleanLiteral(:final value) => value,
            _ => false,
          },
        ),
  ];

  /// The conditions of the metadata's condition texts [conditions]
  /// (`@ConditionalOnProperty('a.b', havingValue: 'x')`); other conditions
  /// are skipped.
  static List<PropertyCondition> ofTexts(List<String> conditions) => [
    for (final text in conditions)
      if (_annotation.firstMatch(text) case final match?)
        ..._conditions(
          [
            for (final name in _quoted.allMatches(match.group(2)!))
              name.group(1)!,
          ],
          prefix: _named(match.group(3)!, 'prefix') ?? '',
          havingValue: _named(match.group(3)!, 'havingValue'),
          matchIfMissing: RegExp(
            r'matchIfMissing:\s*true',
          ).hasMatch(match.group(3)!),
        ),
  ];

  // `@ConditionalOnProperty.names(...)`, parsed as a prefixed name
  // (`ConditionalOnProperty.names`) or, after a prefix, a constructor.
  static bool _isNames(Annotation annotation) =>
      annotation.constructorName?.name == 'names' ||
      switch (annotation.name) {
        PrefixedIdentifier(:final identifier) => identifier.name == 'names',
        _ => false,
      };

  // `@ConditionalOnProperty('name', ...)` or `.names(['a', 'b'], ...)`:
  // group 2 the names, group 3 the named arguments.
  static final _annotation = RegExp(
    r"^@ConditionalOnProperty(\.names)?\(\s*(\[[^\]]*\]|'[^']*')(.*)\)$",
  );

  static final _quoted = RegExp("'([^']*)'");

  static String? _named(String arguments, String name) =>
      RegExp("$name:\\s*'([^']*)'").firstMatch(arguments)?.group(1);

  static Iterable<PropertyCondition> _conditions(
    List<String> names, {
    required String prefix,
    required String? havingValue,
    required bool matchIfMissing,
  }) => [
    for (final name in names)
      PropertyCondition(
        _canonical(prefix.isEmpty ? name : '${_trimDot(prefix)}.$name'),
        havingValue: havingValue?.toLowerCase(),
        matchIfMissing: matchIfMissing,
      ),
  ];

  static String _trimDot(String prefix) =>
      prefix.endsWith('.') ? prefix.substring(0, prefix.length - 1) : prefix;

  static String _canonical(String key) =>
      key.toLowerCase().replaceAll(RegExp('[-_]'), '');
}

/// Whether the property conditions [first] and [second] can never hold
/// together: some property is asked for values no setting gives both.
bool propertiesExclude(
  List<PropertyCondition> first,
  List<PropertyCondition> second,
) => first.any((mine) => second.any(mine.excludes));
