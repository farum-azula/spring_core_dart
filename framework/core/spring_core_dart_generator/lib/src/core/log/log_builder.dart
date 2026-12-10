import 'dart:convert';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:glob/glob.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/dart_format.dart';
import 'package:spring_core_dart_generator/src/core/builder/generated_path.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/core/log/log_emitter.dart';
import 'package:spring_core_dart_generator/src/core/log/log_scanning.dart';

/// Writes the loggers of the `@Log` classes, one file per source root:
/// `lib/spring_gen/log.spring.dart` holds those of the classes declared in
/// `lib/`, and `bin/`, `test/` and `example/` get theirs likewise;
/// `build.yaml` registers it as `spring_log`.
///
/// For each class the file declares a class `<Class>Log` with the logger as
/// a constant, for static code, and an extension on the class with a getter
/// of the same name that returns it, for the class's instances:
///
/// ```dart
/// // lib/checkout.dart
/// import 'package:my_app/spring_gen/log.spring.dart';
///
/// @Log()
/// class Checkout {
///   void pay() => log.info('paid');
///   static void audit() => CheckoutLog.log.info('audited');
/// }
///
/// // lib/spring_gen/log.spring.dart
/// abstract final class CheckoutLog {
///   static const log = SpringLog('my_app.Checkout');
/// }
///
/// extension $CheckoutLog on Checkout {
///   SpringLog get log => CheckoutLog.log;
/// }
/// ```
///
/// The file that declares a class decides where its logger goes, whatever
/// scans the class: `lib/` code imports
/// `package:my_app/spring_gen/log.spring.dart` in an application whose
/// `@SpringBootApplication` is in `bin/`, and in a package with no
/// `@ComponentScan` or `@SpringBootApplication` at all; `bin/` code imports
/// `spring_gen/log.spring.dart`. A root without `@Log` classes gets no
/// file, so build_runner deletes the one of a former build. Only the files
/// whose text has `Log(` outside comments are resolved (a part through
/// its library).
///
/// The build fails, with every problem in one report, for a private class,
/// a class whose `<Class>Log` would be a type spring_core_dart exports (a
/// class `Spring` and `SpringLog`), a `fieldName` that is no public
/// identifier or is a reserved word, a member of the class or its
/// supertypes with that name (it would win over the getter), two `@Log`
/// classes of one name in one root, a `<Class>Log` that the application
/// declares itself in any of its roots, and `@Log` on a mixin, an enum, an
/// extension or an extension type, wherever it is: `@Log` takes a class.
///
/// An error in the sources never removes or changes a file that exists
/// already, as for the main builder ([SpringBuilder]): while a library has
/// syntax errors its root's file is written again as it is, with one
/// warning until it parses; a validation error keeps the file too and is
/// reported as the build error. Without a file to keep, both fail the
/// build. The other roots' files are written as usual.
///
/// A library `log.dart` right in one of these roots would have its module
/// in this file, so `build.yaml` leaves it out of the main builder: a plain
/// library of that name builds as usual, and one with a `@ComponentScan` or
/// a `@SpringBootApplication` fails the build here.
///
/// Spring (Java), with Lombok, writes the field into the class itself:
///
/// ```java
/// @Slf4j
/// class Checkout { void pay() { log.info("paid"); } }
/// ```
final class LogBuilder implements Builder {
  /// Creates the builder. [readExistingOutput] returns the current content
  /// of a generated file, or `null` when there is none; by default the
  /// file is read from disk in its package's directory, found through
  /// [packageDirectories]. Tests pass their own.
  LogBuilder({
    Future<String?> Function(AssetId output)? readExistingOutput,
    PackageDirectories? packageDirectories,
  }) : _packageDirectories = packageDirectories ?? PackageDirectories.current,
       _readExistingOutput =
           readExistingOutput ??
           (packageDirectories ?? PackageDirectories.current).read;

  /// The file of the loggers of the source root [root] (`lib`), below the
  /// package: `lib/spring_gen/log.spring.dart`.
  static String outputPath(String root) =>
      '$root/$generatedFolder/log.spring.dart';

  /// Whether [text] may declare a `@Log` class: a line outside a `//`
  /// comment has `Log(` after something that is no part of a name
  /// (`@Log(`, `@spring.Log(`, but not `SpringLog(`). Only such files are
  /// resolved.
  static bool mentionsLog(String text) =>
      text.contains('Log') &&
      LineSplitter.split(text).any(
        (line) => !line.trimLeft().startsWith('//') && _logCall.hasMatch(line),
      );

  static final _logCall = RegExp(r'(?<![\w$])Log\s*\(');

  final Future<String?> Function(AssetId output) _readExistingOutput;

  final PackageDirectories _packageDirectories;

  // The last content written per output in this process (`watch` keeps
  // one builder); the file on disk is the source after a fresh start.
  final Map<AssetId, String> _lastGood = {};

  // Outputs whose syntax-error warning was logged and not yet followed by
  // a successful generation.
  final Set<AssetId> _warned = {};

  @override
  Map<String, List<String>> get buildExtensions => {
    r'$package$': [for (final root in generatedRoots) outputPath(root)],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    final sources = await _sources(buildStep);
    final declarations = ApplicationDeclarations(sources);
    final problems = <InvalidGenerationSource>[];
    final kept = <String>[];
    var lost = false;
    for (final root in generatedRoots) {
      // No file of this builder to keep: it fails the build.
      if (await _moduleNamedLog(buildStep, root, sources) case final error?) {
        problems.add(error);
        lost = true;
      }
    }
    Set<String>? runtimeTypes;
    for (final root in generatedRoots) {
      final output = AssetId(package, outputPath(root));
      final candidates = [
        for (final MapEntry(key: id, value: text) in sources.entries)
          if (id.pathSegments.first == root && mentionsLog(text)) id,
      ];
      if (candidates.isEmpty) {
        _forget(output);
        continue;
      }
      final _RootFile file;
      try {
        runtimeTypes ??= await _runtimeLogTypes(buildStep);
        file = await _generate(
          buildStep,
          output,
          root,
          candidates,
          sources,
          declarations,
          runtimeTypes,
        );
      } on SyntaxErrorInAssetException catch (error) {
        // build_runner deletes an output its step does not write, so the
        // existing content is written again: the build stays green and the
        // file does not flicker while the code is being typed.
        final existing = await _existing(output);
        if (existing == null) {
          problems.add(
            InvalidGenerationSource(
              '${error.assetId.path} has syntax errors, so the @Log classes '
              'of $root/ cannot be read:\n$error',
            ),
          );
          lost = true;
          continue;
        }
        if (_warned.add(output)) {
          log.warning(
            '${output.path} is kept unchanged until the sources parse '
            'again; ${error.assetId.path} has syntax errors:\n$error',
          );
        }
        await buildStep.writeAsString(output, existing);
        continue;
      } catch (error, stackTrace) {
        // A crash on the element model of a library with errors: the
        // existing file stays too, the error is reported.
        final existing = await _existing(output);
        if (existing == null) {
          rethrow;
        }
        log.severe(
          '${output.path} is kept unchanged until this error is fixed:',
          error,
          stackTrace,
        );
        await buildStep.writeAsString(output, existing);
        continue;
      }
      if (file.problems.isNotEmpty) {
        problems.addAll(file.problems);
        final existing = await _existing(output);
        if (existing == null) {
          lost = true;
        } else {
          kept.add(output.path);
          await buildStep.writeAsString(output, existing);
        }
        continue;
      }
      final source = file.source;
      if (source == null) {
        _forget(output);
        continue;
      }
      _warned.remove(output);
      _lastGood[output] = source;
      await buildStep.writeAsString(output, source);
    }
    if (problems.isEmpty) {
      return;
    }
    final report = problems.length == 1
        ? problems.single
        : BuildErrors(problems);
    if (lost) {
      throw report;
    }
    log.severe(
      '${kept.join(' and ')} ${kept.length == 1 ? 'is' : 'are'} kept '
      'unchanged until '
      '${problems.length == 1 ? 'this error is' : 'these errors are'} fixed:',
      report,
    );
  }

  // The file [output] of [root], whose files [candidates] may declare
  // `@Log` classes: its formatted source (`null` without any logger), or
  // the problems of its classes. No `<Class>Log` may take a name of
  // [runtimeTypes].
  Future<_RootFile> _generate(
    BuildStep buildStep,
    AssetId output,
    String root,
    List<AssetId> candidates,
    Map<AssetId, String> sources,
    ApplicationDeclarations declarations,
    Set<String> runtimeTypes,
  ) async {
    try {
      final classes = await _read(
        buildStep,
        root,
        candidates,
        sources,
        runtimeTypes,
      );
      classes.checkNames(declarations);
      if (classes.problems.isNotEmpty) {
        return (source: null, problems: classes.problems);
      }
      if (classes.loggers.isEmpty) {
        return (source: null, problems: const <InvalidGenerationSource>[]);
      }
      return (
        source: await _source(buildStep, output, root, classes.loggers),
        problems: const <InvalidGenerationSource>[],
      );
    } on InvalidGenerationSource catch (error) {
      return (source: null, problems: [error]);
    }
  }

  // Not written: build_runner deletes the file of a former build.
  void _forget(AssetId output) {
    _lastGood.remove(output);
    _warned.remove(output);
  }

  // The content of [output] to keep when generation fails: the last one
  // this process wrote, else the file on disk; `null` without one.
  Future<String?> _existing(AssetId output) async =>
      _lastGood[output] ?? await _readExistingOutput(output);

  // The Dart files of the package's source roots with their text, by path;
  // the generated files are left out.
  static Future<Map<AssetId, String>> _sources(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    final assets = <AssetId>[
      for (final root in generatedRoots)
        ...await buildStep
            .findAssets(Glob('$root/**.dart'))
            .where(
              (asset) =>
                  asset.package == package &&
                  !isGeneratedSource(asset.path) &&
                  !asset.pathSegments.contains(generatedFolder),
            )
            .toList(),
    ]..sort((a, b) => a.path.compareTo(b.path));
    return {
      for (final asset in assets) asset: await buildStep.readAsString(asset),
    };
  }

  // The error for a library `<root>/log.dart` that is a module, a
  // `@ComponentScan` or a `@SpringBootApplication`: its module would be the
  // file of the loggers, so `build.yaml` leaves it out of the main builder.
  static Future<InvalidGenerationSource?> _moduleNamedLog(
    BuildStep buildStep,
    String root,
    Map<AssetId, String> sources,
  ) async {
    final id = AssetId(buildStep.inputId.package, '$root/log.dart');
    final text = sources[id];
    final mayBeModule =
        text != null &&
        (text.contains('ComponentScan') ||
            text.contains('SpringBootApplication'));
    if (!mayBeModule || !await buildStep.resolver.isLibrary(id)) {
      return null;
    }
    final LibraryElement library;
    try {
      library = await buildStep.resolver.libraryFor(id);
    } on SyntaxErrorInAssetException {
      return null;
    }
    final annotation =
        library.topLevelFunctions.any(
          springBootApplicationChecker.hasAnnotationOf,
        )
        ? '@SpringBootApplication'
        : library.topLevelVariables.any(componentScanChecker.hasAnnotationOf)
        ? '@ComponentScan'
        : null;
    if (annotation == null) {
      return null;
    }
    return InvalidGenerationSource(
      '${id.path} has a $annotation, whose module would be '
      '${outputPath(root)}, the file that holds the loggers of the @Log '
      'classes of $root/, so it gets none; rename ${id.path}.',
    );
  }

  // The `@Log` classes declared in the files of [root] among the libraries
  // of the files [candidates] (a part's own library), and the mixins,
  // enums, extensions and extension types there that carry `@Log` by
  // mistake, whether a scan reaches them or not.
  static Future<LogClasses> _read(
    BuildStep buildStep,
    String root,
    List<AssetId> candidates,
    Map<AssetId, String> sources,
    Set<String> runtimeTypes,
  ) async {
    final resolver = buildStep.resolver;
    final libraries = <AssetId>{
      for (final id in candidates) ?await _libraryOf(resolver, id, sources),
    }.toList()..sort((a, b) => a.path.compareTo(b.path));
    final classes = LogClasses(
      package: buildStep.inputId.package,
      root: root,
      runtimeTypes: runtimeTypes,
    );
    for (final id in libraries) {
      final library = await resolver.libraryFor(id);
      for (final element in <Element>[
        ...library.classes,
        ...library.mixins,
        ...library.enums,
        ...library.extensions,
        ...library.extensionTypes,
      ]) {
        final annotation = logChecker.firstAnnotationOfExact(element);
        if (annotation == null) {
          continue;
        }
        final declaredIn = await resolver.assetIdForElement(element);
        if (declaredIn.pathSegments.first != root) {
          continue;
        }
        if (element is ClassElement) {
          classes.read(element, annotation, declaredIn.path);
        } else {
          classes.misplaced(element, annotation);
        }
      }
    }
    return classes;
  }

  // The names of the types spring_core_dart exports that end with `Log`,
  // which no `<Class>Log` may take (`SpringLog`, for a class `Spring`):
  // the libraries that import both could not tell them apart. None when
  // the package cannot read spring_core_dart.
  static Future<Set<String>> _runtimeLogTypes(BuildStep buildStep) async {
    final runtime = AssetId('spring_core_dart', 'lib/spring_core_dart.dart');
    if (!await buildStep.canRead(runtime)) {
      return const {};
    }
    final library = await buildStep.resolver.libraryFor(runtime);
    return {
      for (final MapEntry(key: name, value: element)
          in library.exportNamespace.definedNames2.entries)
        if (name.endsWith('Log') &&
            (element is InterfaceElement || element is TypeAliasElement))
          name,
    };
  }

  // The library of the file [id]: itself, or for a part the library its
  // `part of` names (through the parts of parts); `null` when that is no
  // file of [sources].
  static Future<AssetId?> _libraryOf(
    Resolver resolver,
    AssetId id,
    Map<AssetId, String> sources,
  ) async {
    final seen = <AssetId>{};
    for (AssetId? file = id; file != null && seen.add(file);) {
      final text = sources[file];
      if (text == null) {
        return null;
      }
      if (await resolver.isLibrary(file)) {
        return file;
      }
      final directive = parseString(
        content: text,
        throwIfDiagnostics: false,
      ).unit.directives.whereType<PartOfDirective>().firstOrNull;
      file = switch (directive) {
        PartOfDirective(uri: StringLiteral(:final stringValue?)) =>
          AssetId.resolve(Uri.parse(stringValue), from: file),
        PartOfDirective(:final libraryName?) => _namedLibrary(
          // The tokens of `shop.journal` include the periods.
          libraryName.tokens.map((token) => token.lexeme).join(),
          sources,
        ),
        _ => null,
      };
    }
    return null;
  }

  // The file of [sources] that declares `library name;` ([name]), for a
  // part that names its library (`part of name;`).
  static AssetId? _namedLibrary(String name, Map<AssetId, String> sources) {
    final directive = RegExp(
      '^\\s*library\\s+${RegExp.escape(name)}\\s*;',
      multiLine: true,
    );
    for (final MapEntry(key: id, value: text) in sources.entries) {
      if (directive.hasMatch(text)) {
        return id;
      }
    }
    return null;
  }

  // The formatted source of [output], the file of [loggers] of [root].
  Future<String> _source(
    BuildStep buildStep,
    AssetId output,
    String root,
    List<LogModel> loggers,
  ) async {
    final emitter = LogEmitter(
      output,
      root: root,
      dependencies: await SpringBuilder.directDependencies(
        buildStep,
        root: root,
      ),
    );
    final format = await DartFormat.forOutput(
      buildStep,
      output,
      directories: _packageDirectories,
    );
    return format.format(emitter.source(loggers));
  }
}

// What a source root's file is: its formatted source (`null` when the root
// has no logger), or the problems of its classes.
typedef _RootFile = ({String? source, List<InvalidGenerationSource> problems});
