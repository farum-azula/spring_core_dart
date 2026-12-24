import 'dart:convert';

import 'package:build/build.dart' hide Resource;
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_reading.dart';
import 'package:spring_core_dart_generator/src/core/builder/flutter_assets.dart';
import 'package:spring_core_dart_generator/src/core/builder/location_rules.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';

/// The build's check of the locations an application's configuration
/// names: every value of a property of type `ResourceLocation` (the
/// `locations` of the `spring_metadata.json` of each package it reaches:
/// `spring.ffi.modules.*`, `spring.ai.a2ui.catalogs[*]`,
/// `spring.flutter.scene.models.*`, its own), as the application's files
/// give it by themselves and with each of their profiles ([ConfigReading]).
///
/// It fails the build, naming all of them at once, for what the start would
/// refuse or not find:
///
/// - a `resources:` file (or a path without a prefix) that neither the
///   application nor a package it reaches has;
/// - in a Flutter app, an `asset:` that is missing or not declared
///   ([FlutterAssets]);
/// - a `github:` location without an owner, a repository and a path;
/// - an `http://` address that no file of the configuration allows
///   (`spring.remote.allow-insecure`), or that a profile forbids itself;
/// - a `sha256` that is not 64 hexadecimal digits.
///
/// What only the start knows is left to it: a value with a placeholder the
/// files do not define, whatever its default, and the prefix of a
/// `ProtocolResolver` bean. The locations of a feature whose
/// auto-configuration the build leaves out are not read, so not checked.
///
/// A path without a prefix of the properties [besidePage]
/// ([PackageGeneration.pageLocations]) is a file beside the page of the
/// application, which the build does not look for.
Future<void> checkResourceLocations(
  ModuleBuild build, {
  Set<String> besidePage = const {},
}) async {
  if (!build.application || build.resources.isEmpty) {
    return;
  }
  final properties = await _LocationProperty.reachedBy(build.buildStep);
  if (properties.isEmpty) {
    return;
  }
  final problems = await _ResourceLocationCheck(
    build,
    besidePage,
  ).run(properties);
  if (problems.isEmpty) {
    return;
  }
  build.collectErrors(
    () => throw InvalidGenerationSource(
      [
        'The locations of the configuration cannot be read:',
        for (final problem in problems) '  - $problem',
      ].join('\n'),
    ),
  );
}

// A property that names a location (`spring.ffi.modules.*`), of the package
// [package]: [modules] are the auto-configuration modules with the bean of
// the `@ConfigurationProperties` class that reads it, none when it is not in
// one (an application's own).
final class _LocationProperty {
  const _LocationProperty(this.package, this.name, this.modules);

  final String package;

  final String name;

  final Set<String> modules;

  // Those of the packages [buildStep]'s input reaches, its own among them.
  static Future<List<_LocationProperty>> reachedBy(BuildStep buildStep) async {
    final reached = await SpringBuilder.reachablePackages(buildStep);
    return [
      for (final package in {...?reached, buildStep.inputId.package})
        ...await _of(buildStep, package),
    ];
  }

  static Future<List<_LocationProperty>> _of(
    BuildStep buildStep,
    String package,
  ) async {
    final id = AssetId(package, 'lib/spring_gen/spring_metadata.json');
    if (!await buildStep.canRead(id)) {
      return const [];
    }
    final Object? metadata;
    try {
      metadata = jsonDecode(await buildStep.readAsString(id));
    } on FormatException {
      return const [];
    }
    if (metadata is! Map || metadata['locations'] is! List) {
      return const [];
    }
    return [
      for (final location in metadata['locations'] as List)
        if (location case {'name': final String name, 'class': final String of})
          _LocationProperty(package, name, {
            if (metadata['beans'] case final List<Object?> beans)
              for (final bean in beans)
                if (bean
                    case {
                      'type': final String type,
                      'modules': final List<Object?> modules,
                    }
                    when type == of)
                  ...modules.whereType<String>(),
          }),
    ];
  }
}

final class _ResourceLocationCheck {
  _ResourceLocationCheck(this._build, this._besidePage);

  final ModuleBuild _build;

  final Set<String> _besidePage;

  ConfigFiles get _files => _build.configuration;

  BuildStep get _step => _build.buildStep;

  late final List<ConfigReading> _readings = ConfigReading.all(
    _files.documents,
  );

  late final Future<Set<String>?> _reached = SpringBuilder.reachablePackages(
    _step,
  );

  // `asset:` is a prefix of the Flutter starter; elsewhere it can only be
  // one of the application's own `ProtocolResolver`.
  late final Future<FlutterAssets?> _assets = () async {
    final reached = await _reached;
    return reached != null && reached.contains('spring_boot_starter_flutter')
        ? await FlutterAssets.ofModule(_build)
        : null;
  }();

  // The auto-configuration modules in the build.
  late final Future<List<AutoConfigurationModuleVariable>> _modules = () async {
    final modules = await SpringBuilder.autoConfigurationModules(
      _step,
      includeOwn: SpringBuilder.isExample(_step.inputId),
    );
    final keys = BuildKeys(_files.ofEveryProfile, warn: false);
    return [
      for (final module in modules)
        if (_isBuilt(module, keys)) module,
    ];
  }();

  static bool _isBuilt(
    AutoConfigurationModuleVariable module,
    BuildKeys keys,
  ) {
    try {
      return SpringBuilder.moduleInclusion(module, keys) !=
          BuildInclusion.never;
    } on InvalidGenerationSourceError {
      return true; // the build reports the key it cannot read
    }
  }

  // The problems of the values of [properties], each once, with the
  // readings it is in.
  Future<List<String>> run(List<_LocationProperty> properties) async {
    final found = <(String, String), List<ConfigReading>>{};
    for (final property in properties) {
      final nodes = [
        for (final reading in _readings)
          for (final node in reading.find(property.name)) (reading, node),
      ];
      if (nodes.isEmpty || !await _isRead(property)) {
        continue;
      }
      for (final (reading, node) in nodes) {
        for (final (name, problem) in await _problems(
          node,
          reading,
          besidePage: _besidePage.contains(property.name),
        )) {
          found.putIfAbsent((name, problem), () => []).add(reading);
        }
      }
    }
    return [
      for (final MapEntry(key: (name, problem), value: readings)
          in found.entries)
        '$name (${_shown(readings)}): $problem',
    ];
  }

  static String _shown(List<ConfigReading> readings) {
    final profiles = [for (final reading in readings) reading.profile];
    return profiles.contains(null)
        ? 'the configuration'
        : '${profiles.length == 1 ? 'the profile' : 'the profiles'} '
              '${profiles.join(', ')}';
  }

  // Whether the application has the bean that reads [property]: it leaves
  // the build with its auto-configuration.
  Future<bool> _isRead(_LocationProperty property) async {
    if (property.modules.isEmpty ||
        property.package == _step.inputId.package &&
            !SpringBuilder.isExample(_step.inputId)) {
      return true;
    }
    final modules = await _modules;
    return modules.any(
      (module) =>
          module.package == property.package &&
          property.modules.contains(module.variable.name),
    );
  }

  // The problems of the location [node] in [reading], by the name of the
  // property. As the binder reads it, a plain text is the location, and
  // what stands below the property is then not read.
  Future<List<(String, String)>> _problems(
    ConfigNode node,
    ConfigReading reading, {
    required bool besidePage,
  }) async {
    final plain = node.text ?? '';
    final isPlain = plain.trim().isNotEmpty;
    String? valueOf(String? text) {
      final value = text == null ? null : reading.known(text);
      return value == null || value.isEmpty ? null : value;
    }

    final location = valueOf(isPlain ? plain : node['location']);
    final sha256 = valueOf(isPlain ? null : node['sha256']);
    return [
      if (location != null && !(besidePage && !location.contains(':')))
        if (await _locationProblem('$node', location, reading)
            case final problem?)
          ('$node', problem),
      if (sha256 != null)
        if (LocationRules.sha256(sha256) case final problem?)
          ('$node.sha256', problem),
    ];
  }

  Future<String?> _locationProblem(
    String property,
    String location,
    ConfigReading reading,
  ) async {
    const asset = 'asset:';
    if (location.startsWith(asset)) {
      final assets = await _assets;
      final problem = await assets?.problem(location.substring(asset.length));
      if (problem != null && !problem.certain) {
        log.warning('$property: ${problem.message}.');
        return null;
      }
      return problem?.message;
    }
    if (location.startsWith(Resources.prefix)) {
      return await _resourceProblem(
        location.substring(Resources.prefix.length),
      );
    }
    if (!location.contains(':')) {
      return await _resourceProblem(location);
    }
    return LocationRules.address(
      location,
      property: property,
      insecureAllowed: _allowsInsecure(reading),
    );
  }

  // Whether an address without TLS may be read with [reading]: when some
  // start allows it ([ConfigFiles.allowsInsecure]), unless the profile of
  // the reading is the one that turns it off.
  bool _allowsInsecure(ConfigReading reading) {
    final base = _readings.where((reading) => reading.profile == null);
    final turnedOff =
        _saysInsecure(reading) == false &&
        base.every((reading) => _saysInsecure(reading) ?? true);
    return !turnedOff && _files.allowsInsecure;
  }

  static bool? _saysInsecure(ConfigReading reading) {
    final text = reading.property(RemoteAddressPolicy.property);
    return text == null || text.trim().isEmpty
        ? null
        : LocationRules.allowsInsecure(reading.known(text) ?? text);
  }

  Future<String?> _resourceProblem(String path) async {
    final file = Resources.normalize(path);
    if (path.endsWith('/') || file != null && await _hasResource(file)) {
      return null;
    }
    final directories = SpringBuilder.resourceDirectories(_entryDirectory);
    return 'there is no file $path in ${directories.reversed.join(', ')} or '
        'in lib/resources/ of a package the application depends on';
  }

  String get _entryDirectory => p.url.dirname(_step.inputId.path);

  // Whether `resources:[path]` is found at run time: a file of the
  // application or of a package it reaches, embedded or on disk, or one
  // that the code of an auto-configuration module embeds.
  Future<bool> _hasResource(String path) async {
    if (_files.texts.containsKey(path)) {
      return true;
    }
    final own = _step.inputId.package;
    final reached = await _reached;
    final places = [
      for (final directory in SpringBuilder.resourceDirectories(
        _entryDirectory,
      ))
        AssetId(own, '$directory$path'),
      // The tests' own files, which `springBootTest` puts first.
      if (_step.inputId.pathSegments.first == 'test')
        AssetId(own, 'test/resources/$path'),
      for (final package in {...?reached}..remove(own))
        AssetId(package, 'lib/resources/$path'),
    ];
    for (final place in places) {
      if (await _step.canRead(place) || _build.packageDirectories.has(place)) {
        return true;
      }
    }
    if (reached == null) {
      return true; // a package the build does not know may have it
    }
    final reach = ModuleReach(_step.resolver);
    for (final module in await _modules) {
      final contents = await reach.of(module.variable);
      if (contents.resources.contains(path)) {
        return true;
      }
    }
    return false;
  }
}
