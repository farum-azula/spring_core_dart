import 'package:dart_spring_language_server/src/metadata.dart';
import 'package:dart_spring_language_server/src/schema.dart';

/// A value of the app's own for a theme key: a loader kind it declares, a
/// content change kind it registers; where its code is, when known.
typedef OwnThemeValue = ({String name, String? source, int? line});

/// A theme key whose values the app adds to: the values its metadata
/// lists, and how the app adds one, told with the error of an unknown
/// value.
///
/// The keys are listed once, in [OwnThemeValues.byKey]: a new key of this
/// kind is one entry there.
final class OwnThemeValues {
  const OwnThemeValues._(this.valuesOf, {this.addedBy});

  /// The values the metadata of the app and its dependencies lists.
  final List<OwnThemeValue> Function(MetadataView view) valuesOf;

  /// How the app adds the value given; `null` when the key's own error
  /// tells it.
  final String Function(String value)? addedBy;

  static final _contentTransitions = OwnThemeValues._(
    (view) => [
      for (final kind in view.contentTransitions)
        (name: kind.name, source: kind.source, line: kind.line),
    ],
    addedBy: (value) =>
        "A kind of the app's own is registered with "
        "ContentTransitions.register('$value', ...); run build_runner "
        'after adding one',
  );

  /// The keys, relative to a theme (`*`: a name of the app's own).
  static final Map<String, OwnThemeValues> byKey = {
    'loaders.*.kind': OwnThemeValues._(
      (view) => [
        for (final kind in view.loaderKinds)
          (name: kind.name, source: kind.source, line: kind.line),
      ],
    ),
    'motion.content-change': _contentTransitions,
    'motion.content-change.type': _contentTransitions,
  };

  /// The entry of the theme key [path] (relative to a theme); `null` when
  /// the app adds nothing to its values.
  static OwnThemeValues? of(List<String> path) {
    for (final MapEntry(:key, :value) in byKey.entries) {
      final pattern = key.split('.');
      if (pattern.length == path.length &&
          [
            for (var i = 0; i < path.length; i++)
              pattern[i] == '*' ||
                  canonicalName(pattern[i]) == canonicalName(path[i]),
          ].every((matches) => matches)) {
        return value;
      }
    }
    return null;
  }
}
