// The beans the compiled SpEL of a module knows by name besides the
// module's own: the context's own beans (`environment`, and
// `conversionService` when the module makes `ValueConverter` beans), and
// those the auto-configurations of the packages the module reaches
// register, as their `spring_metadata.json` lists them (name, class,
// conditions). An expression names them as Spring's `@name` does, by name
// only:
//
// ```dart
// @PropertyMapping(
//   target: 'json',
//   expression: '@jacksonJsonMapper.writeValueAsString(#post)',
// )
// // A bean registered under a condition is looked up at the call: absent,
// // it fails naming the bean and its condition.
// ```

import 'dart:convert';

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_metadata.dart';

/// A bean a compiled expression names by `@name` that is not the module's
/// own: its [name], its class's [type], and the [condition] it is
/// registered under (as written: `@ConditionalOnMissingBean(ObjectMapper)`),
/// `null` for one that is always there.
final class SpelBean {
  /// The bean [name] of [type], under [condition] when it has one.
  const SpelBean(this.name, this.type, {this.condition});

  /// The bean's name.
  final String name;

  /// Its class.
  final InterfaceType type;

  /// The conditions of its registration, as written; `null` without.
  final String? condition;
}

/// The beans the compiled SpEL of a module build knows by name besides the
/// module's own ([forModule]): read once per build step, for all the
/// modules it builds.
final class SpelBeans {
  SpelBeans._(this._packageBeans, this._environment, this._conversionService);

  /// The beans of [build], read at the first call of its build step.
  static Future<SpelBeans> of(ModuleBuild build) =>
      _builds[build.buildStep] ??= _read(build);

  static final _builds = Expando<Future<SpelBeans>>('SpEL beans');

  final Map<String, SpelBean> _packageBeans;
  final InterfaceType? _environment;
  final InterfaceType? _conversionService;

  /// The beans the expressions of [module] may name beyond its own beans,
  /// by name: those of the packages it reaches, the context's
  /// `environment` (`Environment`) and its `conversionService`
  /// (`ConversionService`) when the module makes `ValueConverter` beans,
  /// which win over a package's bean of the same name. A name of the
  /// module's own beans is left out: the module's bean wins.
  Map<String, SpelBean> forModule(ModuleModel module) {
    final own = {
      for (final bean in module.beans) ...[bean.name, ...bean.aliases],
    };
    final converters =
        module.valueConverters ||
        module.beans.any(
          (bean) => _valueConverter.isAssignableFromType(bean.type),
        );
    return {
      ..._packageBeans,
      if (_environment case final type?)
        'environment': SpelBean('environment', type),
      if (_conversionService case final type? when converters)
        'conversionService': SpelBean('conversionService', type),
    }..removeWhere((name, _) => own.contains(name));
  }

  static const TypeChecker _valueConverter = TypeChecker.typeNamedLiterally(
    'ValueConverter',
    inPackage: 'spring_core_dart',
  );

  static Future<SpelBeans> _read(ModuleBuild build) async {
    final buildStep = build.buildStep;
    final core = await _coreLibrary(buildStep);
    InterfaceType? coreType(String name) => switch (core?.exportNamespace.get2(
      name,
    )) {
      final InterfaceElement element => element.thisType,
      _ => null,
    };
    final beans = <String, SpelBean>{};
    for (final bean in await packageBeans(
      buildStep,
      build.importablePackages ?? build.dependencies,
    )) {
      final element = bean.element;
      if (element == null ||
          !element.isPublic ||
          element.typeParameters.isNotEmpty ||
          beans.containsKey(bean.name)) {
        continue;
      }
      beans[bean.name] = SpelBean(
        bean.name,
        element.thisType,
        condition: bean.conditions.isEmpty ? null : bean.conditions.join(' '),
      );
    }
    return SpelBeans._(
      beans,
      coreType('Environment'),
      coreType('ConversionService'),
    );
  }

  // spring_core_dart's main library, or `null` when the build cannot read
  // it.
  static Future<LibraryElement?> _coreLibrary(BuildStep buildStep) async {
    final id = AssetId('spring_core_dart', 'lib/spring_core_dart.dart');
    if (!await buildStep.canRead(id) ||
        !await buildStep.resolver.isLibrary(id)) {
      return null;
    }
    return await buildStep.resolver.libraryFor(id);
  }
}

/// A bean of a package's metadata: its name, its class (`null` when the
/// build cannot find it) and its conditions as written.
typedef PackageBean = ({
  String name,
  InterfaceElement? element,
  List<String> conditions,
});

/// The beans one of [packages] registers, as its
/// `lib/spring_gen/spring_metadata.json` lists them: each one's name, its
/// class (`null` when the build cannot find it) and its conditions as
/// written, its profiles as `@Profile(...)`. Empty when [packages] is
/// unknown.
Future<List<PackageBean>> packageBeans(
  BuildStep buildStep,
  Set<String>? packages,
) async {
  final found = <PackageBean>[];
  for (final package in packages ?? const <String>{}) {
    final id = AssetId(package, 'lib/spring_gen/spring_metadata.json');
    if (!await buildStep.canRead(id)) {
      continue;
    }
    final Object? json;
    try {
      json = jsonDecode(await buildStep.readAsString(id));
    } on FormatException {
      continue;
    }
    if (json case {'beans': final List<Object?> beans}) {
      for (final bean in beans) {
        if (bean case {'name': final String name}) {
          found.add((
            name: name,
            element: await metadataBeanClass(buildStep, package, bean),
            conditions: [
              if (bean case {'conditions': final List<Object?> conditions})
                for (final condition in conditions)
                  if (condition is String) condition,
              if (bean case {'profiles': final List<Object?> profiles})
                for (final profile in profiles)
                  if (profile is String) "@Profile('$profile')",
            ],
          ));
        }
      }
    }
  }
  return found;
}
