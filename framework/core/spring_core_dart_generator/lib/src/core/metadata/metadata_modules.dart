import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/core/metadata/metadata_locations.dart';

/// The auto-configuration modules of `spring_metadata.json`, so an editor
/// knows which beans of the dependencies an application's build has: a
/// starter names the modules each of its beans is in (`modules`, by
/// [addModules]), an application the modules of its dependencies its build
/// keeps (`autoConfigurations`, by [inBuild]).
///
/// Both come from what the application's build reads: the modules a
/// module's code reaches ([ModuleReach]) and its decision by the build
/// switches ([SpringBuilder.autoConfigurationModules],
/// [SpringBuilder.moduleInclusion]).
abstract final class MetadataModules {
  /// Adds `modules` to each of [beans] (the entries of the package's
  /// metadata) that a module of the package's
  /// [autoConfigurationLibrary] holds: the names of those modules, sorted.
  /// A bean no module holds gets none. Nothing changes for a package
  /// without that library.
  static Future<void> addModules(
    BuildStep buildStep,
    List<Map<String, Object?>> beans,
  ) async {
    final id = AssetId(buildStep.inputId.package, autoConfigurationLibrary);
    if (!await buildStep.canRead(id) ||
        !await buildStep.resolver.isLibrary(id)) {
      return;
    }
    final library = await buildStep.resolver.libraryFor(id);
    final reach = ModuleReach(buildStep.resolver);
    final modules = <String, ModuleContents>{
      for (final variable in library.topLevelVariables)
        if (autoConfigurationModuleChecker.hasAnnotationOf(variable))
          variable.name!: await reach.of(variable),
    };
    for (final bean in beans) {
      final name = bean['name'];
      final source = bean['source'];
      if (name is! String || source is! String) {
        continue;
      }
      final holding = [
        for (final MapEntry(key: module, value: contents) in modules.entries)
          if (_holds(contents, name, source)) module,
      ]..sort();
      if (holding.isNotEmpty) {
        bean['modules'] = holding;
      }
    }
  }

  /// The names of the auto-configuration modules of the dependencies that
  /// the build of the application whose `@SpringBootApplication` functions
  /// are [mains] keeps, sorted: those it does not leave out by their build
  /// switch, decided against the configuration each `main` reads, as the
  /// application's build decides them. `null` without a `main`, or when a
  /// switch cannot be decided (the application's build reports why).
  static Future<List<String>?> inBuild(
    BuildStep buildStep,
    List<TopLevelFunctionElement> mains,
  ) async {
    if (mains.isEmpty) {
      return null;
    }
    final modules = await SpringBuilder.autoConfigurationModules(buildStep);
    final kept = <String>{};
    for (final main in mains) {
      final resources = await SpringBuilder.resources(
        buildStep,
        entryDirectory: p.url.dirname(AssetId.resolve(main.library.uri).path),
        warn: false,
      );
      final configuration = await ConfigFiles.of(
        buildStep,
        SpringBuilder.textsOf(resources),
      );
      final keys = BuildKeys(configuration.ofEveryProfile, warn: false);
      try {
        kept.addAll([
          for (final module in modules)
            if (SpringBuilder.moduleInclusion(module, keys) !=
                BuildInclusion.never)
              module.variable.name!,
        ]);
      } on InvalidGenerationSourceError catch (error) {
        log.fine('Metadata: autoConfigurations left out: ${error.message}');
        return null;
      }
    }
    return kept.toList()..sort();
  }

  // Whether [contents] hold the bean [name] declared in [source] (a
  // `package:` URI): one of its definitions, or a bean of a file below the
  // directory of one of its scans.
  static bool _holds(ModuleContents contents, String name, String source) =>
      contents.definitions.any(
        (definition) =>
            definition.name == name &&
            sourceOfUri(Uri.parse(definition.file)) == source,
      ) ||
      contents.scans.any(
        (scan) => p.url.isWithin(
          p.url.dirname(sourceOfUri(scan.library.uri)),
          source,
        ),
      );
}
