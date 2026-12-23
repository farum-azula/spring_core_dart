import 'package:build/build.dart' hide Resource;
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_properties.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_reading.dart';
import 'package:spring_core_dart_generator/src/core/builder/flutter_assets.dart';
import 'package:spring_core_dart_generator/src/core/builder/location_rules.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/parts_owner_library.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';

/// The build's check of the locations the themes of
/// `spring.flutter.theme.*` name, so that a wrong one fails the build
/// instead of the app showing no picture:
///
/// - every image: `background.image`, the screens' backgrounds
///   (`background.screens.<name>.image`), `splash.background.image`, the
///   splash's logo (`splash.logo.source`) and the image tokens (a token
///   that is a map with `location`). A path without a prefix, or with
///   `asset:`, is an asset ([FlutterAssets]); a `fallback` is always an
///   asset path;
/// - the file of a theme (`spring.flutter.theme.location`,
///   `spring.flutter.theme.themes.<name>.location`), read through the
///   `ResourceLocations` bean: a path without a prefix, as `resources:`, is
///   a file of `lib/resources/` of the app or of a package it reaches. The
///   images that file names are checked too.
///
/// For both, an `http://` address needs `spring.remote.allow-insecure` in a
/// file of the configuration, a `github:` location takes
/// `owner/repo/path@ref`, and a `sha256` is 64 hexadecimal digits.
///
/// ```yaml
/// spring.flutter.theme.background.image:
///   location: assets/image/bg.jpg   # error: there is no file assets/image/bg.jpg
/// ```
///
/// In an app the files its start reads are checked ([ConfigFiles]); another
/// YAML file of `lib/resources/` is the app's own business. A library's
/// themes are checked for what the library knows: its own files and those
/// of the packages it depends on. A path without `packages/`, the files of
/// other packages and whether `http://` is allowed are the app's.
///
/// A value with a placeholder (`${...}`) and the prefix of an application's
/// own `ProtocolResolver` bean are left to the start, as are the images of a
/// theme file read from an address.
final class ThemeLocationCheck {
  ThemeLocationCheck._(
    this._buildStep,
    this._directories,
    this._assets, {
    required this._application,
    required this._insecureAllowed,
  });

  /// The problems of the theme locations the configuration [files] name:
  /// the errors, one line each, naming the property and its file, and what
  /// the build cannot be sure of as warnings. [directories] finds the files
  /// of other packages.
  static Future<({List<String> errors, List<String> warnings})> problems(
    BuildStep buildStep,
    ConfigFiles files, {
    required PackageDirectories directories,
  }) async {
    final all = ConfigProperties.read(files.texts);
    if (_themeProperties(all).isEmpty) {
      return (errors: const <String>[], warnings: const <String>[]);
    }
    final application = await _isApplication(buildStep, files);
    final read = [
      for (final property in all)
        if (!application || files.isRead(property.file)) property,
    ];
    final check = ThemeLocationCheck._(
      buildStep,
      directories,
      FlutterAssets(
        buildStep,
        directories,
        application: application,
        root: 'lib',
      ),
      application: application,
      insecureAllowed: !application || files.allowsInsecure,
    );
    final replaced = application
        ? _replacedInEveryStart(files)
        : const <(String, String, String)>{};
    final properties = [
      for (final property in _themeProperties(read))
        if (!replaced.contains((
          property._written.file,
          property.name,
          property.value,
        )))
          property,
    ];
    await check._run([
      ...properties,
      if (application) ...await check._ofThemeFiles(properties, files),
    ]);
    return (errors: check._errors, warnings: check._warnings);
  }

  static const _themePrefix = 'spring.flutter.theme.';

  static const _imageKeys = {'location', 'sha256', 'refresh', 'fallback'};

  // A prefix of at least two letters, so a Windows drive (`C:\`) is a
  // path, as the starter reads it.
  static final _prefixed = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]+:');

  final BuildStep _buildStep;

  final PackageDirectories _directories;

  final FlutterAssets _assets;

  final bool _application;

  final bool _insecureAllowed;

  final _errors = <String>[];

  final _warnings = <String>[];

  late final Future<Set<String>?> _packages = SpringBuilder.reachablePackages(
    _buildStep,
    root: 'lib',
  );

  // Whether the package is an app, whose assets have no prefix: it has a
  // `@SpringBootApplication` in `lib/`, or it is no starter and has an
  // `application*` file. The themes of any other package are read by the
  // apps that use it.
  static Future<bool> _isApplication(
    BuildStep buildStep,
    ConfigFiles files,
  ) async {
    if (await PartsOwnerLibrary.hasApplication(buildStep)) {
      return true;
    }
    final starter = await buildStep.canRead(
      AssetId(buildStep.inputId.package, autoConfigurationLibrary),
    );
    return !starter && files.hasOwnConfiguration;
  }

  static List<_ThemeProperty> _themeProperties(
    Iterable<ConfigProperty> properties,
  ) => [
    for (final property in properties)
      if (_keyOf(property.name) case final key?) _ThemeProperty(property, key),
  ];

  // The properties of the theme files of `lib/resources/` (the app's or a
  // package's) that [properties] name by `location`, but those the start
  // reads as configuration too.
  Future<List<_ThemeProperty>> _ofThemeFiles(
    List<_ThemeProperty> properties,
    ConfigFiles files,
  ) async {
    final named = {
      for (final property in properties)
        if (property.key.path case ['location'])
          if (_resourceOf(property.value) case final path?
              when !files.isRead(path))
            (path, property.key.theme),
    };
    final own = _givenByEveryStart(files);
    return [
      for (final (path, theme) in named)
        if (files.texts[path] ?? await _textOf(path) case final text?)
          for (final property in _ofThemeFile(
            ConfigProperties.of(path, text),
            theme,
          ))
            if (theme.isNotEmpty || !own.contains(property.key.path.join('.')))
              property,
    ];
  }

  // The values, by file and name, of documents every start reads that another
  // document replaces in each of them: no start uses them.
  static Set<(String, String, String)> _replacedInEveryStart(
    ConfigFiles files,
  ) {
    final readings = ConfigReading.all(files.documents);
    return {
      if (readings.isNotEmpty)
        for (final document in files.documents.read)
          if (!files.documents.ofSomeStarts.contains(document))
            for (final source in document.sources)
              for (final name in source.propertyNames)
                if (_keyOf(name) != null)
                  if ('${source.getProperty(name)}' case final value
                      when readings.every(
                        (reading) => reading.property(name) != value,
                      ))
                    (document.file, name, value),
    };
  }

  // The keys the application gives every theme itself, whatever the profile:
  // they lie over the file of `spring.flutter.theme.location`.
  static Set<String> _givenByEveryStart(ConfigFiles files) => {
    for (final document in files.documents.read)
      if (!files.documents.ofSomeStarts.contains(document))
        for (final source in document.sources)
          for (final name in source.propertyNames)
            if (_keyOf(name) case final key? when key.theme.isEmpty)
              key.path.join('.'),
  };

  // The properties of a theme file as the starter reads it for [theme]:
  // written under `spring.flutter.theme`, or with the keys of the theme at
  // the top; of several named themes the one of that name, else the first.
  // A theme file names no other one, so its own `location` is none.
  static List<_ThemeProperty> _ofThemeFile(
    List<ConfigProperty> properties,
    String theme,
  ) {
    final withRoot = properties.any(
      (property) =>
          property.name == 'spring' || property.name.startsWith('spring.'),
    );
    final found = [
      for (final property in properties)
        if (_keyOf(withRoot ? property.name : '$_themePrefix${property.name}')
            case final key? when key.path.length > 1)
          _ThemeProperty(property, key),
    ];
    // By the name as written: the starter takes the first of these.
    final names = {
      for (final property in found)
        if (property.key.theme.isNotEmpty)
          property.key.writtenTheme: property.key.theme,
    };
    final first = (names.keys.toList()..sort()).firstOrNull;
    final chosen = names.containsValue(theme) ? theme : names[first];
    return [
      for (final property in found)
        if (property.key.theme.isEmpty || property.key.theme == chosen)
          property,
    ];
  }

  // The path below `lib/resources/` the location [value] names; `null` for
  // another place.
  static String? _resourceOf(String value) {
    final location = value.trim();
    if (location.startsWith(Resources.prefix)) {
      return Resources.normalize(location.substring(Resources.prefix.length));
    }
    return location.isEmpty || _prefixed.hasMatch(location)
        ? null
        : Resources.normalize(location);
  }

  Future<void> _run(List<_ThemeProperty> properties) async {
    final tokens = _imageTokens([
      for (final property in properties) property.key,
    ]);
    for (final property in properties) {
      final value = property.value.trim();
      final role = _roleOf(property.key.path, tokens);
      if (role == null || value.isEmpty || value.contains(r'${')) {
        continue;
      }
      switch (role) {
        case _Role.sha256:
          _fail(property, LocationRules.sha256(value));
        case _Role.fallback:
          if (_prefixed.hasMatch(value)) {
            _fail(
              property,
              'a fallback is the path of an asset, without a prefix '
              '(${SecretNames.maskedUrl(value)})',
            );
          } else {
            await _checkAsset(property, value, image: true);
          }
        case _Role.image:
          if (_prefixed.hasMatch(value)) {
            await _checkLocation(property, value, image: true);
          } else {
            await _checkAsset(property, value, image: true);
          }
        case _Role.themeFile:
          await _checkLocation(property, value, image: false);
      }
    }
  }

  void _fail(_ThemeProperty property, String? problem) {
    if (problem != null) {
      _errors.add('$property: $problem');
    }
  }

  Future<void> _checkAsset(
    _ThemeProperty property,
    String key, {
    required bool image,
  }) async {
    final problem = await _assets.problem(key, image: image);
    if (problem != null) {
      (problem.certain ? _errors : _warnings).add(
        '$property: ${problem.message}',
      );
    }
  }

  // The [location] of a theme's file, or of an [image] with a prefix.
  Future<void> _checkLocation(
    _ThemeProperty property,
    String location, {
    required bool image,
  }) async {
    const asset = 'asset:';
    if (location.startsWith(asset)) {
      await _checkAsset(
        property,
        location.substring(asset.length),
        image: image,
      );
      return;
    }
    if (!_prefixed.hasMatch(location) ||
        location.startsWith(Resources.prefix)) {
      final path = _resourceOf(location);
      if (_application && (path == null || !await _isResource(path))) {
        _fail(
          property,
          'there is no file ${path ?? location} in lib/resources/ of the app '
          'or of a package it depends on',
        );
      }
      return;
    }
    _fail(
      property,
      LocationRules.address(
        location,
        property: property.name,
        insecureAllowed: _insecureAllowed,
      ),
    );
  }

  // Whether the start finds the file: also one the build does not see, as a
  // build.yaml leaves it out of the sources.
  Future<bool> _isResource(String path) async {
    if (await _packages == null) {
      return true;
    }
    for (final id in await _resourceIds(path)) {
      if (await _buildStep.canRead(id) || _directories.has(id)) {
        return true;
      }
    }
    final reach = ModuleReach(_buildStep.resolver);
    for (final module in await SpringBuilder.autoConfigurationModules(
      _buildStep,
    )) {
      final contents = await reach.of(module.variable);
      if (contents.resources.contains(path)) {
        return true;
      }
    }
    return false;
  }

  Future<String?> _textOf(String path) async {
    for (final id in await _resourceIds(path)) {
      if (await _buildStep.canRead(id)) {
        return await _buildStep.readAsString(id);
      }
    }
    return null;
  }

  // The file `lib/resources/[path]` of the app and of the packages it
  // reaches.
  Future<List<AssetId>> _resourceIds(String path) async => [
    for (final package in {_buildStep.inputId.package, ...?await _packages})
      AssetId(package, 'lib/resources/$path'),
  ];

  // Where the property [name] is in the themes; `null` for another
  // property.
  static _ThemeKey? _keyOf(String name) {
    final dotted = name.replaceAllMapped(
      RegExp(r'\[(\d+)\]'),
      (match) => '.${match[1]}',
    );
    if (!dotted.startsWith(_themePrefix)) {
      return null;
    }
    final written = dotted.substring(_themePrefix.length).split('.');
    final segments = [for (final segment in written) canonicalName(segment)];
    if (segments.first != 'themes') {
      return (theme: '', writtenTheme: '', path: segments);
    }
    return segments.length < 3
        ? null
        : (
            theme: segments[1],
            writtenTheme: written[1],
            path: segments.sublist(2),
          );
  }

  // The blocks below `tokens` that are images: a map with `location` and no
  // other keys than an image's (a map or a list below one is another key),
  // at least `tokens.<group>.<key>` deep. The starter decides on a theme
  // with all it takes from the others, so a key that any of them gives the
  // block counts.
  static Set<String> _imageTokens(List<_ThemeKey> keys) {
    final children = <String, Set<String>>{};
    for (final _ThemeKey(:path) in keys) {
      if (path.first == 'tokens') {
        for (var depth = 3; depth < path.length; depth++) {
          final block = path.sublist(0, depth).join('.');
          children.putIfAbsent(block, () => {}).add(path[depth]);
        }
      }
    }
    return {
      for (final MapEntry(key: block, value: keys) in children.entries)
        if (keys.contains('location') && _imageKeys.containsAll(keys)) block,
    };
  }

  static String _blockOf(List<String> path) =>
      path.sublist(0, path.length - 1).join('.');

  // What the property at [path] is to this check; `null` when it names no
  // location. [imageTokens] are the token blocks that are images.
  static _Role? _roleOf(List<String> path, Set<String> imageTokens) {
    if (path.length == 1) {
      return switch (path.single) {
        'location' => _Role.themeFile,
        'sha256' => _Role.sha256,
        _ => null,
      };
    }
    final block = path.sublist(0, path.length - 1);
    final String locationKey;
    if (_isImageBlock(block) || imageTokens.contains(_blockOf(path))) {
      locationKey = 'location';
    } else if (block case ['splash', 'logo']) {
      locationKey = 'source';
    } else {
      return null;
    }
    if (path.last == locationKey) {
      return _Role.image;
    }
    return switch (path.last) {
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
}

// Where a theme property is: the canonical name of its theme ('' for
// `spring.flutter.theme.*`, which every theme shares), that name as written,
// and the canonical segments below it (`background`, `image`, `location`).
typedef _ThemeKey = ({String theme, String writtenTheme, List<String> path});

// A property of a theme, as written in its file.
final class _ThemeProperty {
  _ThemeProperty(this._written, this.key);

  final ConfigProperty _written;

  final _ThemeKey key;

  String get name => _written.name;

  String get value => _written.value;

  @override
  String toString() => '$name (lib/resources/${_written.file})';
}

// What a theme property is to [ThemeLocationCheck].
enum _Role { image, themeFile, fallback, sha256 }
