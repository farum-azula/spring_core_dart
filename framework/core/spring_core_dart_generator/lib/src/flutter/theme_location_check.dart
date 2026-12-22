import 'package:build/build.dart';
import 'package:path/path.dart' as p;
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_download.dart';
import 'package:spring_core_dart_generator/src/core/builder/flutter_assets.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/flutter/spring_key_files.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';

/// The build's check of the locations the themes of
/// `spring.flutter.theme.*` name, so that a wrong one fails the build
/// instead of the app showing no picture:
///
/// - every image: `background.image`, the screens' backgrounds
///   (`background.screens.<name>.image`), `splash.background.image`, the
///   splash's logo (`splash.logo.source`) and the image tokens (a token
///   that is a map with `location`). A path without a prefix, or with
///   `asset:`, is an asset ([FlutterAssets]): it must be there and be
///   declared under `flutter: assets:` of its package's `pubspec.yaml`,
///   `packages/<package>/<path>` in that package's. A `fallback` is always
///   an asset path;
/// - the file of a theme (`spring.flutter.theme.location`,
///   `spring.flutter.theme.themes.<name>.location`), read through the
///   `ResourceLocations` bean: a path without a prefix, as `resources:`, is
///   a file of `lib/resources/` of the app or of a package it depends on.
///
/// For both, an `http://` address needs `spring.remote.allow-insecure`
/// (in the same profile or without one), a `github:` location takes
/// `owner/repo/path@ref`, and a `sha256` is 64 hexadecimal digits. A value
/// with a placeholder (`${...}`) or a reference (`$tokens...`), and a
/// prefix of an application's own `ProtocolResolver` bean, are left to the
/// start, as are the images of a theme file read from an address.
///
/// ```yaml
/// spring.flutter.theme.background.image:
///   location: assets/image/bg.jpg   # error: there is no file assets/image/bg.jpg
/// ```
abstract final class ThemeLocationCheck {
  static const _themePrefix = 'spring.flutter.theme.';

  static const _imageKeys = {'location', 'sha256', 'refresh', 'fallback'};

  // A prefix of at least two letters, so a Windows drive (`C:\`) is a
  // path, as the starter reads it.
  static final _prefixed = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]+:');

  static final _sha256 = RegExp(r'^[0-9a-fA-F]{64}$');

  /// The problems of the theme locations among [properties] (the
  /// configuration files of `lib/resources/` and the theme files the
  /// configuration imports), one line each, naming the property and its
  /// file; empty when there are none. [directories] finds the files of
  /// other packages.
  static Future<List<String>> problems(
    BuildStep buildStep,
    Iterable<ConfigProperty> properties, {
    required PackageDirectories directories,
  }) async {
    final all = properties.toList();
    final themed = [
      for (final property in all)
        if (_themeKey(property.name) case final key?) (property, key),
    ];
    if (themed.isEmpty) {
      return const [];
    }
    final tokenBlocks = _tokenImageBlocks([for (final (_, key) in themed) key]);
    final insecure = _insecureAllowed(all);
    final assets = FlutterAssets(buildStep, directories);
    late final packages = SpringKeyFiles.dependencyPackages(buildStep);
    final problems = <String>[];
    for (final (property, key) in themed) {
      final role = _role(key, tokenBlocks);
      if (role == null) {
        continue;
      }
      final value = property.value.trim();
      if (value.isEmpty || value.contains(r'${') || value.startsWith(r'$')) {
        continue;
      }
      final where = '${property.name} (lib/resources/${property.file})';
      switch (role) {
        case _Role.sha256:
          if (!_sha256.hasMatch(value)) {
            problems.add(
              '$where is not a SHA-256 in hexadecimal (64 digits 0-9 and '
              'a-f)',
            );
          }
        case _Role.fallback:
          if (_prefixed.hasMatch(value)) {
            problems.add(
              '$where: a fallback is the path of an asset, without a prefix '
              '($value)',
            );
          } else if (await assets.problem(value) case final problem?) {
            problems.add('$where: $problem');
          }
        case _Role.image || _Role.themeFile:
          final problem = await _locationProblem(
            buildStep,
            value,
            name: property.name,
            image: role == _Role.image,
            assets: assets,
            packages: () => packages,
            allowInsecure: insecure(property.file),
          );
          if (problem != null) {
            problems.add('$where: $problem');
          }
      }
    }
    return problems;
  }

  // The problem of [location], the value of [name]: an image's or a theme
  // file's, whose path without a prefix is an asset when [image].
  static Future<String?> _locationProblem(
    BuildStep buildStep,
    String location, {
    required String name,
    required bool image,
    required FlutterAssets assets,
    required Future<List<String>> Function() packages,
    required bool allowInsecure,
  }) async {
    const assetPrefix = 'asset:';
    const resourcesPrefix = 'resources:';
    if (location.startsWith(assetPrefix)) {
      final problem = await assets.problem(
        location.substring(assetPrefix.length),
      );
      return problem;
    }
    final prefixed = _prefixed.hasMatch(location);
    if (!prefixed && image) {
      final problem = await assets.problem(location);
      return problem;
    }
    if (!prefixed || location.startsWith(resourcesPrefix)) {
      final path =
          (prefixed ? location.substring(resourcesPrefix.length) : location)
              .replaceFirst(RegExp('^/+'), '');
      for (final package in [
        buildStep.inputId.package,
        ...await packages(),
      ]) {
        try {
          if (await buildStep.canRead(
            AssetId(package, 'lib/resources/$path'),
          )) {
            return null;
          }
        } on Object {
          // Not a package the build can read.
        }
      }
      return 'there is no file $path in lib/resources/ of the app or of a '
          'package it depends on';
    }
    if (!BuildDownload.isAddress(location)) {
      return null;
    }
    final Uri address;
    try {
      address = BuildDownload.address(location, property: name);
    } on ArgumentError catch (error) {
      return '${error.message} ($location)';
    }
    if (RemoteAddressPolicy.insecure(address) && !allowInsecure) {
      return 'the connection to $address is not secure: use https, or set '
          '${RemoteAddressPolicy.property}=true';
    }
    return null;
  }

  // The canonical segments of [name] below its theme (`background.image.
  // location`), with the theme first: '' for `spring.flutter.theme.*`
  // itself, else the canonical name of `themes.<name>`; `null` for another
  // property.
  static ({String theme, List<String> path})? _themeKey(String name) {
    final dotted = name.replaceAllMapped(
      RegExp(r'\[(\d+)\]'),
      (match) => '.${match[1]}',
    );
    if (!dotted.startsWith(_themePrefix)) {
      return null;
    }
    var segments = [
      for (final segment in dotted.substring(_themePrefix.length).split('.'))
        canonicalName(segment),
    ];
    var theme = '';
    if (segments.first == 'themes') {
      if (segments.length < 3) {
        return null;
      }
      theme = segments[1];
      segments = segments.sublist(2);
    }
    return (theme: theme, path: segments);
  }

  // The blocks below `tokens` that are images: a map with `location` and
  // no other keys than an image's, at least `tokens.<group>.<key>` deep, as
  // the starter reads them; by theme and dotted path.
  static Set<String> _tokenImageBlocks(
    List<({String theme, List<String> path})> keys,
  ) {
    final children = <String, Set<String>>{};
    for (final (:theme, :path) in keys) {
      if (path.length < 4 || path.first != 'tokens') {
        continue;
      }
      final block = '$theme|${path.sublist(0, path.length - 1).join('.')}';
      children.putIfAbsent(block, () => {}).add(path.last);
    }
    return {
      for (final MapEntry(key: block, value: keys) in children.entries)
        if (keys.contains('location') && _imageKeys.containsAll(keys)) block,
    };
  }

  // What the property [key] is to this check; `null` when it names no
  // location.
  static _Role? _role(
    ({String theme, List<String> path}) key,
    Set<String> tokenBlocks,
  ) {
    final path = key.path;
    if (path.length == 1) {
      return switch (path.single) {
        'location' => _Role.themeFile,
        'sha256' => _Role.sha256,
        _ => null,
      };
    }
    final block = path.sublist(0, path.length - 1);
    final last = path.last;
    final String locationKey;
    if (_isImageBlock(block)) {
      locationKey = 'location';
    } else if (block.join('.') == 'splash.logo') {
      locationKey = 'source';
    } else if (tokenBlocks.contains('${key.theme}|${block.join('.')}')) {
      locationKey = 'location';
    } else {
      return null;
    }
    if (last == locationKey) {
      return _Role.image;
    }
    return switch (last) {
      'fallback' => _Role.fallback,
      'sha256' => _Role.sha256,
      _ => null,
    };
  }

  // `background.image`, `background.screens.<name>.image` and
  // `splash.background.image`.
  static bool _isImageBlock(List<String> block) => switch (block) {
    ['background', 'image'] => true,
    ['background', 'screens', _, 'image'] => true,
    ['splash', 'background', 'image'] => true,
    _ => false,
  };

  // Whether `spring.remote.allow-insecure` is true for a property of
  // [file]: set in a file without a profile, or in a file of the same
  // profile (`application-<profile>.yml`).
  static bool Function(String file) _insecureAllowed(
    List<ConfigProperty> properties,
  ) {
    final allowed = <String?>{};
    for (final property in properties) {
      if (canonicalName(property.name) ==
              canonicalName(RemoteAddressPolicy.property) &&
          property.value.trim().toLowerCase() == 'true') {
        allowed.add(_profileOf(property.file));
      }
    }
    return (file) =>
        allowed.contains(null) || allowed.contains(_profileOf(file));
  }

  // The profile of [file] (`application-web.yml` is `web`); `null` for a
  // file without one.
  static String? _profileOf(String file) {
    final match = RegExp(
      r'^application-([^.]+)\.[^.]+$',
    ).firstMatch(p.url.basename(file));
    return match?[1];
  }
}

// What a theme property is to [ThemeLocationCheck].
enum _Role { image, themeFile, fallback, sha256 }
