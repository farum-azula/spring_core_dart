import 'dart:convert';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:build/build.dart' hide Resource;
import 'package:glob/glob.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_properties.dart';
import 'package:spring_core_dart_generator/src/core/builder/generated_path.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_message_keys.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';
import 'package:yaml/yaml.dart';

/// The Dart code of the key files a package gets, without header and
/// `part of`: `null` for a file that is not written.
typedef KeyParts = ({String? theme, String? messages});

/// What the two builders agree on about the typed key files
/// (`lib/spring_gen/theme.spring.keys.dart`,
/// `lib/spring_gen/messages.spring.keys.dart`): which of them exist for the
/// resources of a package (they are parts of the generated library of
/// `PartsOwnerLibrary.find`), so the main builder writes the `part`
/// directives of exactly the files the keys builder writes.
abstract final class SpringKeyFiles {
  /// The part with `context.theme`.
  static const themeFile = 'lib/spring_gen/theme.spring.keys.dart';

  /// The part with `context.messages`.
  static const messagesFile = 'lib/spring_gen/messages.spring.keys.dart';

  /// The imports the parts need, which the parent writes for them.
  static const imports = [
    'package:flutter/widgets.dart',
    'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart',
  ];

  /// The code of the parts for the resources [texts] (paths below
  /// `lib/resources/`); problems go to [diagnostics], and a part with an
  /// error is `null`.
  static KeyParts generate(
    Map<String, String> texts,
    KeysDiagnostics diagnostics, {
    LoaderKinds loaderKinds = LoaderKinds.none,
  }) {
    final properties = readProperties(texts, diagnostics);
    final theme = TypedThemeKeys.generate(
      properties,
      diagnostics,
      kinds: loaderKinds,
    );
    final messages = TypedMessageKeys.generate(texts, properties, diagnostics);
    if (diagnostics.errors.isNotEmpty) {
      return (theme: null, messages: null);
    }
    return (
      theme: theme == null
          ? null
          : '${theme.hasTheme ? '$_themeExtension\n' : ''}${theme.code}',
      messages: messages == null ? null : '$_messagesExtension\n$messages',
    );
  }

  static const _themeExtension = '''
/// Typed access to `spring.flutter.theme.*` from any widget.
extension SpringThemeKeys on BuildContext {
  /// The values `spring.flutter.theme.*` declares, from the active
  /// Spring theme; the widget rebuilds when it changes.
  AppTheme get theme => AppTheme._(
    ThemeKeyReader(
      SpringTheme.of(this),
      reduceMotion: MediaQuery.maybeDisableAnimationsOf(this) ?? false,
    ),
  );
}
''';

  static const _messagesExtension = '''
/// Typed access to the messages from any widget.
extension SpringMessageKeys on BuildContext {
  /// The messages, in the current language; the widget rebuilds when it
  /// changes.
  AppMessages get messages => AppMessages._(this);
}
''';

  /// The loader kinds the keys know: the `@ThemeLoaderKind` classes of
  /// the package's own `lib/` (found in the source text:
  /// [scanLoaderKinds]) and the `loaderKinds` of the
  /// `spring_metadata.json` of the packages it reaches, whose themes it may
  /// import ([SpringBuilder.resourcePackages]).
  static Future<LoaderKinds> loaderKinds(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    final own = <String, ({String name, String className})>{};
    final assets = await buildStep
        .findAssets(Glob('lib/**.dart'))
        .where((asset) => asset.package == package)
        .where((asset) => !isGeneratedSource(asset.path))
        .toList();
    assets.sort((a, b) => a.path.compareTo(b.path));
    for (final asset in assets) {
      final text = await buildStep.readAsString(asset);
      for (final kind in scanLoaderKinds(text)) {
        own.putIfAbsent(
          canonicalName(kind.name),
          () => (name: kind.name, className: kind.className),
        );
      }
    }
    final foreign = <String, String>{};
    for (final name in await SpringBuilder.resourcePackages(
      buildStep,
      root: 'lib',
    )) {
      final id = AssetId(name, 'lib/spring_gen/spring_metadata.json');
      if (!await buildStep.canRead(id)) {
        continue;
      }
      for (final kind in _kindsOfMetadata(await buildStep.readAsString(id))) {
        foreign.putIfAbsent(canonicalName(kind), () => kind);
      }
    }
    return LoaderKinds(own: own, foreign: foreign);
  }

  /// The `@ThemeLoaderKind('name') class X` declarations in the source
  /// [text], with the 1-based line of each annotation. The text is read as
  /// syntax (nothing is resolved: the keys are written before the
  /// libraries are), so the name must be a string literal; the module's
  /// builder reports a kind this does not find.
  static List<({String name, String className, int line})> scanLoaderKinds(
    String text,
  ) {
    if (!text.contains('ThemeLoaderKind')) {
      return const [];
    }
    final parsed = parseString(content: text, throwIfDiagnostics: false);
    return [
      for (final declaration in parsed.unit.declarations)
        if (declaration is ClassDeclaration)
          for (final annotation in declaration.metadata)
            if (_annotationName(annotation) == 'ThemeLoaderKind')
              if (annotation.arguments?.arguments.firstOrNull
                  case StringLiteral(:final stringValue?))
                (
                  name: stringValue,
                  className: declaration.namePart.typeName.lexeme,
                  line: parsed.lineInfo
                      .getLocation(annotation.offset)
                      .lineNumber,
                ),
    ];
  }

  static String _annotationName(Annotation annotation) =>
      switch (annotation.name) {
        PrefixedIdentifier(:final identifier) => identifier.name,
        final name => name.name,
      };

  // The names in `loaderKinds` of a spring_metadata.json.
  static List<String> _kindsOfMetadata(String json) {
    try {
      final data = jsonDecode(json);
      final kinds = data is Map ? data['loaderKinds'] : null;
      return [
        if (kinds is List)
          for (final kind in kinds)
            if (kind is Map && kind['name'] is String) kind['name'] as String,
      ];
    } on FormatException {
      return const [];
    }
  }

  /// Whether the package of [buildStep] depends on the Flutter starter.
  static Future<bool> usesFlutterStarter(BuildStep buildStep) async {
    final id = AssetId(buildStep.inputId.package, 'pubspec.yaml');
    if (!await buildStep.canRead(id)) {
      return false;
    }
    try {
      final pubspec = loadYaml(await buildStep.readAsString(id));
      if (pubspec is! YamlMap) {
        return false;
      }
      for (final section in const ['dependencies', 'dev_dependencies']) {
        final dependencies = pubspec[section];
        if (dependencies is YamlMap &&
            dependencies.keys.any(
              (name) => '$name'.startsWith('spring_boot_starter_flutter'),
            )) {
          return true;
        }
      }
    } on YamlException {
      return false;
    }
    return false;
  }

  /// The files [texts] of the package's own `lib/resources/` with those they
  /// import from the packages it depends on ([ConfigFiles]): a theme a
  /// library ships, imported as `resources:themes/neon.yml`. A file nobody
  /// has is skipped here: the application stops on it at start.
  static Future<Map<String, String>> withImports(
    BuildStep buildStep,
    Map<String, String> texts,
  ) async {
    final files = await ConfigFiles.of(buildStep, texts, root: 'lib');
    return files.texts;
  }

  /// Every property of the `.properties`, `.yml` and `.yaml` files in
  /// [texts], by path ([ConfigProperties.read]). A file that does not parse
  /// is a warning and is skipped.
  static List<ConfigProperty> readProperties(
    Map<String, String> texts,
    KeysDiagnostics diagnostics,
  ) => ConfigProperties.read(
    texts,
    onError: (path, error) {
      if (!_isMessageFile(path)) {
        diagnostics.warnings.add(
          'lib/resources/$path does not parse (${error.message}): its keys '
          'are not typed.',
        );
      }
    },
  );

  // Message files are read as properties too, but only for their keys.
  static bool _isMessageFile(String path) =>
      path.split('/').last.startsWith('messages');
}
