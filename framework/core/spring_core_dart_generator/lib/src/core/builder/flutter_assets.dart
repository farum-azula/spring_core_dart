import 'package:build/build.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/builder/parts_owner_library.dart';
import 'package:spring_core_dart_generator/src/core/builder/pubspec_assets.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:yaml/yaml.dart';

/// The Flutter assets a package names, as the build sees them: whether the
/// file is there and a `pubspec.yaml` declares it ([PubspecAssets]), so
/// that a missing or undeclared asset fails the build instead of the app
/// on a device.
///
/// In an application a key is a path of the application
/// (`assets/images/logo.png`) or, as Flutter writes another package's
/// asset, `packages/<package>/<path>`
/// (`packages/neon_ui/assets/images/bg.jpg`): a file that package declares,
/// or a file of its `lib/` that a `packages/...` entry of a `pubspec.yaml`
/// names. The package must be a dependency, directly or not, as Flutter
/// takes the assets of those only.
///
/// ```dart
/// final assets = FlutterAssets(
///   buildStep,
///   PackageDirectories.current,
///   application: true,
/// );
/// await assets.problem('packages/neon_ui/assets/image/bg.jpg');
/// // there is no file assets/image/bg.jpg in the package neon_ui
/// ```
///
/// A library knows neither the files nor the dependencies of the
/// applications that use it: a key without `packages/`, and one of a
/// package it does not depend on, are theirs and left alone.
final class FlutterAssets {
  /// The assets that the package of the build step names, an application's
  /// (`application`) or a library's. `root` is the source root whose
  /// dependencies count (`lib` leaves the dev dependencies out), the
  /// input's unless given.
  FlutterAssets(
    this._buildStep,
    this._directories, {
    required this._application,
    this._root,
  });

  /// The assets the code of the module of [build] names: an application's,
  /// or those of a package without one, a library that applications use.
  static Future<FlutterAssets> ofModule(ModuleBuild build) async =>
      FlutterAssets(
        build.buildStep,
        build.packageDirectories,
        application:
            build.application ||
            await PartsOwnerLibrary.hasApplication(build.buildStep),
      );

  /// The prefix of another package's asset.
  static const packagesPrefix = 'packages/';

  // The folders build_runner watches unless a build.yaml says otherwise: a
  // file added there runs the check again.
  static const _watched = {
    'assets',
    'benchmark',
    'bin',
    'example',
    'integration_test',
    'lib',
    'node',
    'test',
    'tool',
    'web',
  };

  final BuildStep _buildStep;

  final PackageDirectories _directories;

  final bool _application;

  final String? _root;

  late final _files = PackageFiles(_directories);

  final _pubspecs = <String, Future<PubspecAssets?>>{};

  // The packages whose pubspec.yaml came from disk, not through the build.
  final _unwatchedPubspecs = <String>{};

  final _problems = <(String, bool), Future<AssetProblem?>>{};

  // The packages whose assets Flutter puts into the app; `null` when a
  // pubspec cannot be read, so nothing can be said.
  late final Future<Set<String>?> _bundled = SpringBuilder.reachablePackages(
    _buildStep,
    root: _root,
    optional: true,
  );

  String get _own => _buildStep.inputId.package;

  /// The problem with the asset [key] (a leading `/` ignored): that its
  /// package is not one of the app's, that the file is not there, or that
  /// it is not declared, with the lines to add; `null` when it is fine, and
  /// when nothing can be said. A key that ends with `/` is a folder of
  /// assets.
  ///
  /// With [image] the key is an image's, which may have only variants for
  /// a pixel ratio (`2.0x/`, `3.0x/`).
  Future<AssetProblem?> problem(String key, {bool image = false}) {
    final trimmed = key.startsWith('/') ? key.substring(1) : key;
    return _problems[(trimmed, image)] ??= _problem(trimmed, image: image);
  }

  Future<AssetProblem?> _problem(String key, {required bool image}) async {
    if (key.isEmpty) {
      return const AssetProblem('the key of an asset is empty');
    }
    if (PubspecAssets.isAddedByFlutter(key)) {
      return null;
    }
    if (!key.startsWith(packagesPrefix)) {
      if (!_application) {
        return await _problemOfLibrary(key);
      }
      final message = await _problemIn(_own, key, image: image);
      return await _reported(message, _own);
    }
    final rest = key.substring(packagesPrefix.length);
    final slash = rest.indexOf('/');
    if (slash <= 0) {
      return AssetProblem(
        '$key names no file of a package: packages/<package>/<path>',
      );
    }
    final package = rest.substring(0, slash);
    final path = rest.substring(slash + 1);
    final absence = await _absence(package, path);
    if (absence != null && !_application) {
      return null;
    }
    final message = absence ?? await _problemIn(package, path, image: image);
    if (message == null) {
      return null;
    }
    // An entry `packages/<package>/<path>` of a pubspec.yaml is the file of
    // that name beside it, else the file <path> of the package's lib/.
    final inLib = await _exists(package, 'lib/$path');
    if (path.endsWith('/') || inLib || await _exists(_own, key)) {
      if (await _isEntry(key, package)) {
        return null;
      }
    }
    if (image &&
        _directories.directoryOf(package) != null &&
        await _isFileEntry(key, package) &&
        await _hasVariants(package, 'lib/$path')) {
      return null;
    }
    return inLib && absence == null
        ? AssetProblem(
            '$message; its lib/$path is an asset with the entry `- $key` '
            'under `flutter: assets:`',
            certain: _application,
          )
        : await _reported(message, package);
  }

  // [message] about an asset of [package]: an error, unless a build hook of
  // the package may make the asset (a file of a declared folder, or a data
  // asset, which no pubspec.yaml declares).
  Future<AssetProblem?> _reported(String? message, String package) async {
    if (message == null) {
      return null;
    }
    final hook = await _exists(package, 'hook/build.dart');
    return AssetProblem(message, certain: !hook);
  }

  // A library's key without `packages/` is an asset of the application,
  // but for the one mistake to tell: the library has and declares that
  // file itself, which an application finds under another name.
  Future<AssetProblem?> _problemOfLibrary(String key) async {
    final assets = await _assetsOf(_own);
    if (assets == null || !assets.declares(key) || !await _exists(_own, key)) {
      return null;
    }
    return AssetProblem(
      'an application finds $key of $_own as $packagesPrefix$_own/$key; '
      'without the prefix it is an asset of the application',
      certain: false,
    );
  }

  // Why the app has no asset [path] of [package] under `packages/`,
  // whatever the package declares: `null` when it may have it.
  Future<String?> _absence(String package, String path) async {
    if (package == _own) {
      // `flutter test` finds the package's own assets by both names.
      final inTest = _buildStep.inputId.pathSegments.first == 'test';
      return _application && !inTest
          ? "an application's own asset has no prefix: $path"
          : null;
    }
    if (_directories.lists(package) == false) {
      return 'there is no package $package among the packages of the '
          'app: add it to the dependencies of pubspec.yaml, or correct '
          'the name';
    }
    final bundled = await _bundled;
    return bundled == null || bundled.contains(package)
        ? null
        : 'the app does not depend on the package $package, so it would not '
              'contain its assets: add it to the dependencies of pubspec.yaml';
  }

  // The problem with the file [path] as an asset that the pubspec.yaml of
  // [package] declares.
  Future<String?> _problemIn(
    String package,
    String path, {
    required bool image,
  }) async {
    if (package != _own && _directories.directoryOf(package) == null) {
      return null;
    }
    if (package == _own && _isOutside(path)) {
      return null; // whether the app finds it depends on the platform
    }
    final assets = await _assetsOf(package);
    final folder = path.endsWith('/') && !image;
    if (!folder && !await _exists(package, path)) {
      return image &&
              assets != null &&
              assets.declaresFile(path) &&
              await _hasVariants(package, path)
          ? null
          : 'there is no file $path in the package $package'
                '${_isWatched(package, path) ? '' : _notWatched}';
    }
    if (assets == null) {
      return null;
    }
    if (_declares(assets, path)) {
      final image = assets.imageOfVariant(path);
      return image == null || await _exists(package, image)
          ? null
          : '$path is a variant of $image, which is not there, so the app '
                'would not contain it';
    }
    final pubspec = package == _own
        ? 'pubspec.yaml'
        : 'the pubspec.yaml of $package';
    final notWatched = _unwatchedPubspecs.contains(package)
        ? ' (the build does not watch that file: after the change, run '
              '`dart run build_runner clean`)'
        : '';
    return '$path is not declared in $pubspec, so the app would not '
        'contain it. Add it under `flutter: assets:`$notWatched:\n'
        '\n'
        'flutter:\n'
        '  assets:\n'
        '    - ${PubspecAssets.entryFor(path)}';
  }

  static bool _isOutside(String path) =>
      p.url.split(p.url.normalize(path)).firstOrNull == '..';

  // Whether [key], with its `packages/<package>/`, is an entry of the
  // pubspec.yaml of this package, of [package] or of another one whose
  // assets the app has.
  Future<bool> _isEntry(String key, String package) async {
    for (final declaring in {_own, package, ...?await _bundled}) {
      final assets = await _assetsOf(declaring);
      if (assets != null && _declares(assets, key)) {
        return true;
      }
    }
    return false;
  }

  Future<bool> _isFileEntry(String key, String package) async {
    for (final declaring in {_own, package, ...?await _bundled}) {
      final assets = await _assetsOf(declaring);
      if (assets != null && assets.declaresFile(key)) {
        return true;
      }
    }
    return false;
  }

  static bool _declares(PubspecAssets assets, String key) =>
      key.endsWith('/') ? assets.declaresBelow(key) : assets.declares(key);

  bool _isWatched(String package, String path) =>
      package == _own && _watched.contains(p.url.split(path).firstOrNull);

  static const _notWatched =
      ' (the build does not watch that folder: after adding the file, run '
      '`dart run build_runner clean`)';

  // The assets the pubspec.yaml of [package] declares, read through the
  // build, so that a change of it runs the check again, else from disk;
  // `null` when it cannot be read.
  Future<PubspecAssets?> _assetsOf(String package) =>
      _pubspecs[package] ??= () async {
        final AssetId id;
        try {
          id = AssetId(package, 'pubspec.yaml');
        } on ArgumentError {
          return null; // no package has such a name
        }
        final watched = await _canRead(id);
        if (!watched) {
          _unwatchedPubspecs.add(package);
        }
        final text = watched
            ? await _buildStep.readAsString(id)
            : await _directories.read(id);
        if (text == null) {
          return null;
        }
        try {
          return PubspecAssets.of(loadYaml(text));
        } on YamlException {
          return null;
        }
      }();

  // Whether the file [path] is in [package]. It asks the build first: files
  // under `assets/`, `lib/` and the other input directories of the package
  // being built are build inputs, so adding one runs the check again.
  // Otherwise it looks on disk in the package's directory (also in a
  // workspace build): a directory the build does not see, such as
  // `images/`, or another package's files.
  Future<bool> _exists(String package, String path) async {
    final AssetId id;
    try {
      id = AssetId(package, path);
    } on ArgumentError {
      return false; // outside the package
    }
    return await _canRead(id) || _files.has(id);
  }

  Future<bool> _canRead(AssetId id) async {
    try {
      return await _buildStep.canRead(id);
    } on Object {
      return false; // not readable through the build
    }
  }

  // Whether the image [path] has a variant for a pixel ratio: a file of its
  // name in a folder beside it named `<ratio>x`.
  Future<bool> _hasVariants(String package, String path) async {
    if (_isOutside(path)) {
      return false;
    }
    final folder = p.url.dirname(path);
    final name = p.url.basename(path);
    if (package == _own) {
      final beside = Glob(
        p.url.normalize(
          p.url.join(Glob.quote(folder), '*', Glob.quote(name)),
        ),
      );
      await for (final id in _buildStep.findAssets(beside)) {
        if (PubspecAssets.isVariantFolder(
          p.url.basename(p.url.dirname(id.path)),
        )) {
          return true;
        }
      }
    }
    return _files
        .names(AssetId(package, folder))
        .where(PubspecAssets.isVariantFolder)
        .any(
          (variant) => _files.has(
            AssetId(package, p.url.join(folder, variant, name)),
          ),
        );
  }
}

/// What is wrong with an asset, by [FlutterAssets.problem].
final class AssetProblem {
  /// The problem [message]; one that may be none unless [certain].
  const AssetProblem(this.message, {this.certain = true});

  /// What is wrong, and what to do about it.
  final String message;

  /// Whether the app is sure not to find the asset, which fails the build.
  /// Otherwise something the build cannot see may bring it (the package's
  /// build hook, the application of a library), and the build only warns.
  final bool certain;
}
