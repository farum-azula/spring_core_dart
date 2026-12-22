import 'package:build/build.dart';
import 'package:path/path.dart' as p;
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:yaml/yaml.dart';

/// The Flutter assets an app names, as the build sees them: whether the
/// file is there and declared under `flutter: assets:` of its package's
/// `pubspec.yaml`, so that a missing or undeclared asset fails the build
/// instead of the app on a device.
///
/// A key is a path of the package being built (`assets/images/logo.png`)
/// or, as Flutter writes another package's asset,
/// `packages/<package>/<path>` (`packages/neon_ui/assets/images/bg.jpg`):
/// that package's directory, found through [PackageDirectories], holds the
/// file and its `pubspec.yaml` declares it.
///
/// ```dart
/// final assets = FlutterAssets(buildStep, PackageDirectories.current);
/// await assets.problem('packages/neon_ui/assets/image/bg.jpg');
/// // there is no file assets/image/bg.jpg in the package neon_ui
/// ```
///
/// A directory entry (`- assets/images/`) declares the files directly in
/// it, not those of its subdirectories, as in Flutter.
final class FlutterAssets {
  /// The assets of the build step's package and of the packages the
  /// package directories find.
  FlutterAssets(this._buildStep, this._directories);

  /// The prefix of another package's asset.
  static const packagesPrefix = 'packages/';

  final BuildStep _buildStep;

  final PackageDirectories _directories;

  final _declared = <String, Future<List<String>?>>{};

  final _problems = <String, Future<String?>>{};

  /// The problem with the asset [key] (a leading `/` ignored): that its
  /// package is not one of the app's, that the file is not there, or that
  /// it is not declared, with the lines to add; `null` when it is fine, and
  /// when the package of a `packages/` key is not on this file system, so
  /// nothing can be said.
  Future<String?> problem(String key) {
    final trimmed = key.startsWith('/') ? key.substring(1) : key;
    return _problems[trimmed] ??= _problem(trimmed);
  }

  Future<String?> _problem(String key) async {
    final own = _buildStep.inputId.package;
    var package = own;
    var path = key;
    if (key.startsWith(packagesPrefix)) {
      final rest = key.substring(packagesPrefix.length);
      final slash = rest.indexOf('/');
      if (slash <= 0 || slash == rest.length - 1) {
        return '$key names no file of a package: '
            'packages/<package>/<path>';
      }
      package = rest.substring(0, slash);
      path = rest.substring(slash + 1);
    }
    if (package != own) {
      switch (_directories.lists(package)) {
        case false:
          return 'there is no package $package among the packages of the '
              'app: add it to the dependencies of pubspec.yaml, or correct '
              'the name';
        case null:
          return null;
        case true:
          if (_directories.directoryOf(package) == null) {
            return null;
          }
      }
    }
    if (!await _exists(package, path)) {
      return 'there is no file $path in the package $package';
    }
    final declared = await _declaredOf(package);
    if (declared == null || _isDeclared(path, declared)) {
      return null;
    }
    final directory = p.url.dirname(path);
    final entry = directory == '.' ? path : '$directory/';
    final pubspec = package == own
        ? 'pubspec.yaml'
        : 'the pubspec.yaml of $package';
    return '$path is not declared in $pubspec, so the app would not '
        'contain it. Add it under `flutter: assets:`:\n'
        '\n'
        'flutter:\n'
        '  assets:\n'
        '    - $entry';
  }

  // The entries of `flutter: assets:` in [package]'s pubspec.yaml: plain
  // strings and the `path:` of map entries (`- path: assets/x/`, with
  // `flavors:`). Empty when the pubspec has none or does not parse; `null`
  // when another package's pubspec cannot be read.
  Future<List<String>?> _declaredOf(String package) =>
      _declared[package] ??= () async {
        final String? text;
        if (package == _buildStep.inputId.package) {
          final pubspec = AssetId(package, 'pubspec.yaml');
          text = await _buildStep.canRead(pubspec)
              ? await _buildStep.readAsString(pubspec)
              : null;
          if (text == null) {
            return const <String>[];
          }
        } else {
          text = await _directories.read(AssetId(package, 'pubspec.yaml'));
          if (text == null) {
            return null;
          }
        }
        final Object? yaml;
        try {
          yaml = loadYaml(text);
        } on YamlException {
          return const <String>[];
        }
        final assets = yaml is Map && yaml['flutter'] is Map
            ? (yaml['flutter'] as Map)['assets']
            : null;
        if (assets is! List) {
          return const <String>[];
        }
        return [
          for (final entry in assets)
            if (entry is String)
              entry
            else if (entry is Map && entry['path'] is String)
              entry['path'] as String,
        ];
      }();

  // Whether [declared] declares [path]: the file itself, or a directory
  // entry (`assets/images/`) holding it directly. A leading `./` in an
  // entry is ignored.
  static bool _isDeclared(String path, List<String> declared) {
    for (var entry in declared) {
      if (entry.startsWith('./')) {
        entry = entry.substring(2);
      }
      if (entry == path ||
          entry.endsWith('/') &&
              p.url.dirname(path) == entry.substring(0, entry.length - 1)) {
        return true;
      }
    }
    return false;
  }

  // Whether the file [path] exists in [package]. It asks the build first:
  // files under `assets/`, `lib/` and the other input directories of the
  // package being built are build inputs, so adding one reruns the check.
  // Otherwise it looks on disk in the package's directory (also in a
  // workspace build): a directory the build does not see, such as
  // `images/`, or another package's files.
  Future<bool> _exists(String package, String path) async {
    final AssetId id;
    try {
      id = AssetId(package, path);
    } on Object {
      return false;
    }
    try {
      if (await _buildStep.canRead(id)) {
        return true;
      }
    } on Object {
      // Not readable through the build.
    }
    return _directories.file(id)?.existsSync() ?? false;
  }
}
