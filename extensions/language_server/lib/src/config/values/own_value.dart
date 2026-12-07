import 'package:dart_spring_language_server/src/config/config_document.dart';
import 'package:dart_spring_language_server/src/config/config_key.dart';
import 'package:dart_spring_language_server/src/config/config_value_role.dart';
import 'package:dart_spring_language_server/src/config/theme_keys.dart';
import 'package:dart_spring_language_server/src/handled.dart';
import 'package:dart_spring_language_server/src/own_theme_values.dart';
import 'package:dart_spring_language_server/src/project_model.dart';
import 'package:dart_spring_language_server/src/schema.dart';
import 'package:dart_spring_language_server/src/symbols/source_range.dart';

/// A value of the app's own for a theme key of [OwnThemeValues] (a loader
/// kind of its own, a content change kind it registers): it goes to the
/// code that declares it.
final class OwnValue extends ConfigValueRole {
  /// The role over [model].
  const OwnValue(this.model);

  /// What the workspace knows.
  final ProjectModel model;

  @override
  Handled<List<SourceRange>>? definition(
    ConfigDocument document,
    ConfigKey key,
    int column,
  ) {
    final relative = themeRelative(key.segments);
    final own = relative == null ? null : OwnThemeValues.of(relative.rest);
    final value = key.value?.trim();
    if (own == null || value == null || value.isEmpty) {
      return null;
    }
    final view = model.metadataFor(document.path);
    final wanted = canonicalName(value);
    final found = [
      for (final declared in own.valuesOf(view))
        if (canonicalName(declared.name) == wanted)
          if (view.resolve(declared.source) case final path?)
            SourceRange(
              path,
              (declared.line ?? 1) - 1,
              0,
              (declared.line ?? 1) - 1,
              0,
            ),
    ];
    return found.isEmpty ? null : Handled(found);
  }
}
