// Build-time check of `@Value('asset:...')` (spring_boot_starter_flutter):
// the asset must exist and be declared under `flutter: assets:` in the
// pubspec.yaml of its package, otherwise the app would only fail when it
// reads it.
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/flutter_assets.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';

/// Checks that every Flutter asset injected with a literal
/// `@Value('asset:<key>')` exists and is declared in the `pubspec.yaml` of
/// its package ([FlutterAssets]): the package being built, or another one
/// for `asset:packages/<package>/<path>`.
///
/// Without this check a missing or undeclared asset is only noticed when
/// the app reads it on a device. The values are those of the beans and
/// `@Configurable` classes of [build]'s module. Each problem is reported
/// through its `collectErrors`, so the build lists them all together; one
/// the build cannot be sure of ([AssetProblem.certain]) is a warning.
///
/// ```dart
/// AppAssets(@Value('asset:assets/sounds/tap.mp3') this.tap);
/// // error: assets/sounds/tap.mp3 is not declared in pubspec.yaml, so the
/// // app would not contain it. Add it under `flutter: assets:`:
/// //     - assets/sounds/
/// ```
///
/// Not checked: keys with placeholders or SpEL (`asset:${sound.file}`),
/// which are known only at run time.
Future<void> checkAssetValues(ModuleBuild build) async {
  final module = build.module;
  final values = [
    for (final bean in module.beans)
      for (final point in bean.dependencies)
        if (_assetKey(point) case final key?) (bean.element, bean.source, key),
    for (final configurable in module.configurables)
      for (final point in [
        for (final property in configurable.properties) property.point,
        for (final method in configurable.methods)
          for (final argument in method.arguments) argument.point,
      ])
        if (_assetKey(point) case final key?)
          (configurable.element, configurable.element.displayName, key),
  ];
  if (values.isEmpty) {
    return;
  }
  final assets = await FlutterAssets.ofModule(build);
  for (final (element, source, key) in values) {
    final problem = await assets.problem(key);
    if (problem == null) {
      continue;
    }
    final message = "@Value('asset:$key') in $source: ${problem.message}.";
    if (!problem.certain) {
      log.warning(message);
      continue;
    }
    build.collectErrors(
      () => throw InvalidGenerationSource(message, element: element),
    );
  }
}

/// The asset key of a literal `@Value('asset:<key>')` point, without a
/// leading `/`; `null` for any other point and for a key with a
/// placeholder or SpEL.
String? _assetKey(InjectionPoint point) {
  if (point.kind != PointKind.value) {
    return null;
  }
  final expression = point.expression?.trim();
  if (expression == null ||
      !expression.startsWith('asset:') ||
      expression.contains(r'${') ||
      expression.contains('#{')) {
    return null;
  }
  var key = expression.substring('asset:'.length);
  if (key.startsWith('/')) {
    key = key.substring(1);
  }
  return key.isEmpty ? null : key;
}
