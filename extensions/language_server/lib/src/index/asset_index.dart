import 'dart:io';

import 'package:dart_spring_language_server/src/config/yaml_entries.dart';
import 'package:spring_core_dart_generator/pubspec_assets.dart';

/// The assets the packages' `pubspec.yaml` declare, read again when a
/// pubspec changes.
final class AssetIndex {
  final _pubspecs = <String, (DateTime, PubspecAssets?)>{};

  /// What the `pubspec.yaml` of the package at [package] declares; `null`
  /// when it has none, or one that cannot be read (being typed), so nothing
  /// can be said.
  PubspecAssets? of(String package) {
    final file = File('$package/pubspec.yaml');
    if (!file.existsSync()) {
      return null;
    }
    final modified = file.lastModifiedSync();
    final cached = _pubspecs[package];
    if (cached != null && cached.$1 == modified) {
      return cached.$2;
    }
    final assets = parse(file.readAsStringSync());
    _pubspecs[package] = (modified, assets);
    return assets;
  }

  /// What the text of a `pubspec.yaml` ([pubspec]) declares; `null` when it
  /// is no valid YAML map, or nested deeper than the parser's stack.
  static PubspecAssets? parse(String pubspec) {
    final Object? yaml;
    try {
      yaml = loadYamlBounded(pubspec);
    } on Object {
      return null;
    }
    return yaml is Map ? PubspecAssets.of(yaml) : null;
  }
}
