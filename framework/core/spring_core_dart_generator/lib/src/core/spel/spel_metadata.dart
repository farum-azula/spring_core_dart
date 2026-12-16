// What the packages an application reaches register, as their
// `spring_metadata.json` says: the beans of a type that adds names to
// expressions at run time (an `EvaluationContextExtension`), with the class
// of each, whose root object's type and `@SpelContributes` say which names
// it adds.

import 'dart:convert';

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';

/// spring_core_dart's `EvaluationContextExtension`, or `null` when the
/// build cannot read its library.
Future<InterfaceType?> evaluationContextExtensionType(
  BuildStep buildStep,
) async {
  final id = AssetId(
    'spring_core_dart',
    'lib/src/expression/evaluation_context_extension.dart',
  );
  if (!await buildStep.canRead(id) || !await buildStep.resolver.isLibrary(id)) {
    return null;
  }
  final library = await buildStep.resolver.libraryFor(id);
  return switch (library.exportNamespace.get2('EvaluationContextExtension')) {
    final InterfaceElement element => element.thisType,
    _ => null,
  };
}

/// The classes of the beans of the type named [type] that one of
/// [packages] registers, as its `lib/spring_gen/spring_metadata.json` lists
/// them: `null` for a bean whose class the build cannot find. Empty when
/// [packages] is unknown.
///
/// ```dart
/// await packageBeanClasses(buildStep, reached, 'PermissionEvaluator');
/// ```
Future<List<InterfaceElement?>> packageBeanClasses(
  BuildStep buildStep,
  Set<String>? packages,
  String type,
) async {
  final found = <InterfaceElement?>[];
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
        if (bean case {'types': final List<Object?> types}
            when types.contains(type)) {
          found.add(await metadataBeanClass(buildStep, package, bean));
        }
      }
    }
  }
  return found;
}

/// The class of a bean of the metadata of [package]: the one its `type`
/// names, declared in or imported by its `source` library (a `package:`
/// URI, or a path below [package] for a library outside `lib/`, as
/// `bin/main.dart` of an application); `null` when the build cannot find
/// it.
Future<InterfaceElement?> metadataBeanClass(
  BuildStep buildStep,
  String package,
  Map<Object?, Object?> bean,
) async {
  if (bean case {'type': final String name, 'source': final String source}) {
    final AssetId asset;
    try {
      asset = AssetId.resolve(
        Uri.parse(source),
        from: AssetId(package, 'pubspec.yaml'),
      );
    } on Object {
      return null;
    }
    final resolver = buildStep.resolver;
    if (!await buildStep.canRead(asset) || !await resolver.isLibrary(asset)) {
      return null;
    }
    final library = await resolver.libraryFor(asset);
    final own = library.classes.where((element) => element.name == name);
    if (own.isNotEmpty) {
      return own.first;
    }
    for (final fragment in library.fragments) {
      for (final imported in fragment.importedLibraries) {
        if (imported.exportNamespace.get2(name)
            case final InterfaceElement element) {
          return element;
        }
      }
    }
  }
  return null;
}
