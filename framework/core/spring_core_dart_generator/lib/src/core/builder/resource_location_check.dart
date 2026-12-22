import 'dart:convert';

import 'package:build/build.dart' hide Resource;
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_download.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/flutter_assets.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';

/// The build's check of the locations an application's configuration
/// names: every value of a property of type `ResourceLocation` (the
/// `locations` of the `spring_metadata.json` of each package it reaches:
/// `spring.ffi.modules.*`, `spring.ai.a2ui.catalogs[*]`,
/// `spring.flutter.scene.models.*`, its own), in the configuration without
/// a profile and with each of its profiles. A `resources:` file (or a path
/// without a prefix) that is not in `lib/resources/`, an `asset:` that is
/// missing or not declared in its package's `pubspec.yaml`
/// (`asset:packages/<package>/<path>` in that package's), a `github:` location
/// without an owner, a repository and a path, an `http://` address while
/// `spring.remote.allow-insecure` is off, a `sha256` that is not 64
/// hexadecimal digits: the build fails, naming all of them at once. A
/// prefix of an application's own `ProtocolResolver` is left to the
/// start, which knows its beans.
Future<void> checkResourceLocations(ModuleBuild build) async {
  if (!build.application || build.resources.isEmpty) {
    return;
  }
  final patterns = await _locationPatterns(build.buildStep);
  if (patterns.isEmpty) {
    return;
  }
  final files = build.resources;
  final problems = <String>{};
  final readings = <String, StandardEnvironment>{};
  try {
    readings['the configuration'] = readPlatformEnvironment(
      BuildKeys.baseConfiguration(files).files,
      profiles: const [],
    );
    for (final profile in BuildKeys.profileNames(files)) {
      readings['the profile $profile'] = readPlatformEnvironment(
        files,
        profiles: [profile],
      );
    }
  } on Exception {
    return;
  }
  for (final MapEntry(key: where, value: environment) in readings.entries) {
    final blocks = <String, ({String? location, String? sha256})>{};
    for (final source in environment.propertySources) {
      if (source is! EnumerablePropertySource) {
        continue;
      }
      for (final name in source.propertyNames) {
        for (final pattern in patterns) {
          final match = pattern.firstMatch(name);
          if (match == null) {
            continue;
          }
          final block = match[1]!;
          final value = environment.getProperty(name)?.trim();
          final found = blocks[block] ?? (location: null, sha256: null);
          blocks[block] = switch (match[2]) {
            '.sha256' => (location: found.location, sha256: value),
            _ => (location: value, sha256: found.sha256),
          };
        }
      }
    }
    final allowInsecure =
        environment
            .getProperty(RemoteAddressPolicy.property)
            ?.trim()
            .toLowerCase() ==
        'true';
    for (final MapEntry(key: property, value: (:location, :sha256))
        in blocks.entries) {
      for (final problem in await _problems(
        build,
        property,
        location,
        sha256,
        allowInsecure: allowInsecure,
      )) {
        problems.add('$problem ($where)');
      }
    }
  }
  if (problems.isEmpty) {
    return;
  }
  build.collectErrors(
    () => throw InvalidGenerationSource(
      'The locations of the configuration cannot be read:\n'
      '${[for (final problem in problems) '  - $problem'].join('\n')}',
    ),
  );
}

Future<List<String>> _problems(
  ModuleBuild build,
  String property,
  String? location,
  String? sha256, {
  required bool allowInsecure,
}) async {
  final problems = <String>[];
  if (sha256 != null &&
      sha256.isNotEmpty &&
      !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(sha256)) {
    problems.add(
      '$property.sha256 is not a SHA-256 in hexadecimal (64 digits 0-9 and '
      'a-f)',
    );
  }
  if (location == null || location.isEmpty) {
    return problems;
  }
  const asset = 'asset:';
  if (location.startsWith(asset)) {
    final problem = await FlutterAssets(
      build.buildStep,
      build.packageDirectories,
    ).problem(location.substring(asset.length));
    if (problem != null) {
      problems.add('$property: $problem');
    }
    return problems;
  }
  const resources = 'resources:';
  if (location.startsWith(resources) || !location.contains(':')) {
    final path = location.startsWith(resources)
        ? location.substring(resources.length)
        : location;
    final relative = path.replaceFirst(RegExp('^/+'), '');
    final step = build.buildStep;
    final directories = SpringBuilder.resourceDirectories(
      p.url.dirname(step.inputId.path),
    );
    for (final directory in directories) {
      if (await step.canRead(
        AssetId(step.inputId.package, '$directory$relative'),
      )) {
        return problems;
      }
    }
    problems.add(
      '$property names $location, which is not in '
      '${directories.reversed.join(', ')}',
    );
    return problems;
  }
  if (BuildDownload.isAddress(location)) {
    final Uri address;
    try {
      address = BuildDownload.address(location, property: property);
    } on ArgumentError catch (error) {
      problems.add('${error.message} ($location)');
      return problems;
    }
    if (RemoteAddressPolicy.insecure(address) && !allowInsecure) {
      problems.add(
        'the connection to $property ($address) is not secure: use https, '
        'or set ${RemoteAddressPolicy.property}=true',
      );
    }
  }
  return problems;
}

Future<List<RegExp>> _locationPatterns(BuildStep buildStep) async {
  final packages = await SpringBuilder.reachablePackages(buildStep);
  final names = <String>{};
  for (final package in {...?packages, buildStep.inputId.package}) {
    final id = AssetId(package, 'lib/spring_gen/spring_metadata.json');
    if (!await buildStep.canRead(id)) {
      continue;
    }
    try {
      final json = jsonDecode(await buildStep.readAsString(id));
      if (json case {'locations': final List<Object?> locations}) {
        names.addAll(locations.whereType<String>());
      }
    } on FormatException {
      continue;
    }
  }
  return [for (final name in names) _pattern(name)];
}

RegExp _pattern(String name) {
  const any = r'[^.\[\]]+';
  final block = [
    for (final part in name.split('*')) RegExp.escape(part),
  ].join(any).replaceAll('\\[$any\\]', r'\[\d+\]');
  return RegExp('^($block)(\\.location|\\.sha256)?\$');
}
