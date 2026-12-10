// `@Log` (spring_core_dart): a logger for a class, like Lombok's `@Slf4j`,
// held by a generated class and reached by the class's instances through a
// generated extension.
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';

/// Recognises the `@Log` annotation of `spring_core_dart` (matched by name
/// and package).
const logChecker = TypeChecker.typeNamedLiterally(
  'Log',
  inPackage: 'spring_core_dart',
);

/// A class annotated `@Log` and its logger: the constant [fieldName] of the
/// class [holderName], the logger named [topic], which the class's
/// instances reach through a getter [fieldName] of an extension.
///
/// ```dart
/// // Input: lib/checkout.dart
/// @Log()
/// class Checkout { ... }
///
/// // Output: lib/spring_gen/log.spring.dart
/// abstract final class CheckoutLog {
///   static const log = SpringLog('my_app.Checkout');
/// }
///
/// extension $CheckoutLog on Checkout {
///   SpringLog get log => CheckoutLog.log;
/// }
/// ```
final class LogModel {
  /// The logger of [element], declared in the file [path].
  LogModel(
    this.element, {
    required this.path,
    required this.fieldName,
    required this.topic,
  });

  /// The annotated class; the extension is declared on it.
  final ClassElement element;

  /// The file that declares the class, below its package
  /// (`lib/checkout.dart`): a part's own path for a class of a part.
  final String path;

  /// The name of the logger constant and of the getter:
  /// `@Log(fieldName: ...)`, `log` by default.
  final String fieldName;

  /// The logger name: `@Log(topic: ...)`, `<package>.<Class>` by default.
  final String topic;

  /// The class's name.
  String get className => element.name!;

  /// The class that holds the logger: `CheckoutLog` for `Checkout`.
  String get holderName => '${className}Log';
}

/// The `@Log` classes of one source root of a package, all of whose
/// loggers go into one file, [output], and the problems found reading
/// them, which the build reports together.
///
/// ```dart
/// final classes = LogClasses(
///   package: 'my_app',
///   root: 'lib',
///   runtimeTypes: {'SpringLog'},
/// );
/// classes.read(checkout, annotation, 'lib/checkout.dart');
/// classes.checkNames(ApplicationDeclarations(sources));
/// classes.loggers;  // [LogModel(Checkout)]
/// classes.problems; // []
/// ```
final class LogClasses {
  /// The classes of the source root [root] (`lib`) of [package]; no
  /// `<Class>Log` may be one of [runtimeTypes].
  LogClasses({
    required this.package,
    required this.root,
    this.runtimeTypes = const {},
  });

  /// The package being built.
  final String package;

  /// The source root: `lib`, `bin`, `test` or `example`.
  final String root;

  /// The names of the types `spring_core_dart` exports that end with
  /// `Log` (`SpringLog`): a `<Class>Log` of one of these names would hide
  /// that type from the libraries that import [output].
  final Set<String> runtimeTypes;

  /// The loggers read so far, in the order the classes were read.
  final loggers = <LogModel>[];

  /// The problems found so far, in the order they were found.
  final problems = <InvalidGenerationSource>[];

  /// The file the loggers go into, below the package.
  String get output => '$root/spring_gen/log.spring.dart';

  /// How the libraries of the root import [output]:
  /// `package:my_app/spring_gen/log.spring.dart` in `lib/`, a path
  /// relative to the root (`spring_gen/log.spring.dart`) elsewhere, from a
  /// file right in it.
  String get import => root == 'lib'
      ? 'package:$package/spring_gen/log.spring.dart'
      : 'spring_gen/log.spring.dart';

  /// Reads the logger of [element], annotated with [annotation] (a `@Log`)
  /// and declared in the file [path]. A logger that could not work is a
  /// problem instead: a private class (the generated file cannot name it),
  /// a class whose `<Class>Log` would be one of [runtimeTypes], a name
  /// that is no public identifier, a reserved word or the name of the class
  /// that holds it, or a member of the class or its supertypes with that
  /// name, which would win over the getter.
  void read(ClassElement element, DartObject annotation, String path) {
    final reader = ConstantReader(annotation);
    final name = element.name ?? '?';
    final fieldName = reader.peek('fieldName')?.stringValue ?? 'log';
    final topic = reader.peek('topic')?.stringValue ?? '$package.$name';
    final yourself =
        "declare the logger yourself: const log = SpringLog('$topic');";
    final holder = '${name}Log';
    if (element.isPrivate) {
      problems.add(
        InvalidGenerationSource(
          '@Log on $name: the class is private, so $output, which holds '
          'its logger, cannot name it; make the class public, or $yourself',
          element: element,
        ),
      );
      return;
    }
    if (runtimeTypes.contains(holder)) {
      problems.add(
        InvalidGenerationSource(
          '@Log on $name: $output would hold its logger in a class $holder, '
          'and spring_core_dart exports a type $holder, so a library that '
          "imports '$import' could not tell them apart; rename $name "
          '(fieldName renames the getter and the constant, not the class '
          '$holder), or $yourself',
          element: element,
        ),
      );
      return;
    }
    if (!RegExp(r'^[a-zA-Z$][a-zA-Z0-9_$]*$').hasMatch(fieldName) ||
        _reserved.contains(fieldName)) {
      problems.add(
        InvalidGenerationSource(
          '@Log on $name: fieldName "$fieldName" is not a valid getter name '
          '(a public Dart identifier that is no reserved word).',
          element: element,
        ),
      );
      return;
    }
    if (fieldName == holder || fieldName == '\$$holder') {
      problems.add(
        InvalidGenerationSource(
          '@Log on $name: fieldName "$fieldName" is the name of a '
          'declaration that $output writes for $name; choose another name.',
          element: element,
        ),
      );
      return;
    }
    final members = {
      for (final type in [element.thisType, ...element.allSupertypes]) ...[
        for (final method in type.methods) method.name,
        for (final getter in type.getters) getter.name,
        for (final setter in type.setters) setter.name?.replaceAll('=', ''),
      ],
      for (final field in element.fields) field.name,
    };
    if (members.contains(fieldName)) {
      problems.add(
        InvalidGenerationSource(
          '@Log on $name: $name already has a member "$fieldName", which '
          'would win over the generated getter; choose another name with '
          "@Log(fieldName: '...').",
          element: element,
        ),
      );
      return;
    }
    loggers.add(
      LogModel(element, path: path, fieldName: fieldName, topic: topic),
    );
  }

  /// Reports [element], a mixin, an enum, an extension or an extension type
  /// annotated with [annotation] (a `@Log`): `@Log` takes a class, whose
  /// instances get the getter.
  void misplaced(Element element, DartObject annotation) {
    final name = element.name;
    final (kind, subject) = switch (element) {
      MixinElement() => ('a mixin', 'mixin $name'),
      EnumElement() => ('an enum', 'enum $name'),
      ExtensionTypeElement() => ('an extension type', 'extension type $name'),
      ExtensionElement(name: null, :final extendedType) => (
        'an extension',
        'the extension on ${extendedType.getDisplayString()}',
      ),
      // A named extension.
      _ => ('an extension', 'extension $name'),
    };
    final topic =
        ConstantReader(annotation).peek('topic')?.stringValue ??
        (name == null ? package : '$package.$name');
    final mixedIn = element is MixinElement
        ? 'put it on the classes that mix $name in, or '
        : '';
    problems.add(
      InvalidGenerationSource(
        '@Log on $subject: @Log takes a class (public, bean or not), not '
        '$kind; ${mixedIn}declare the logger yourself: '
        "const log = SpringLog('$topic');",
        element: element,
      ),
    );
  }

  /// Checks the names of the loggers read, which [output] declares: two
  /// classes of one name in the root would give it two classes `<Class>Log`
  /// (the later class is the problem), and a `<Class>Log` that the
  /// application declares itself ([declarations]) could not be told apart
  /// from the generated one in a library that imports both.
  void checkNames(ApplicationDeclarations declarations) {
    final first = <String, LogModel>{};
    for (final logger in [...loggers]) {
      final name = logger.className;
      if (first[name] case final other?) {
        loggers.remove(logger);
        problems.add(
          InvalidGenerationSource(
            '@Log on $name: ${other.path} declares a @Log class $name too, '
            'and $output holds the loggers of every class of $root/ as '
            '<Class>Log, so it cannot hold two ${logger.holderName}; rename '
            'one of the classes, or for one of them declare the logger '
            "yourself: const log = SpringLog('${logger.topic}');",
            element: logger.element,
          ),
        );
        continue;
      }
      first[name] = logger;
    }
    final declared = declarations.declaring({
      for (final logger in loggers) logger.holderName,
    });
    for (final logger in loggers) {
      if (declared[logger.holderName] case [final path, ...]) {
        problems.add(
          InvalidGenerationSource(
            '@Log on ${logger.className}: $path declares '
            '${logger.holderName}, the name of the class that holds the '
            'logger of ${logger.className} in $output '
            '(${logger.holderName}.${logger.fieldName}), so a library that '
            "imports '$import' and that file could not tell them apart; "
            'rename one of them, or declare the logger yourself: '
            "const log = SpringLog('${logger.topic}');",
            element: logger.element,
          ),
        );
      }
    }
    loggers.removeWhere((logger) => declared.containsKey(logger.holderName));
  }
}

/// The top-level declarations of the application's own Dart files (its
/// source roots, Spring's generated files aside), read from their text
/// without resolving them: only a file whose text has one of the names
/// looked for is parsed.
///
/// ```dart
/// final declarations = ApplicationDeclarations(sources);
/// declarations.declaring({'CheckoutLog'});
/// // {'CheckoutLog': ['lib/checkout_log.dart']}
/// ```
final class ApplicationDeclarations {
  /// The declarations of the files whose texts are given, by asset.
  ApplicationDeclarations(this._texts);

  final Map<AssetId, String> _texts;

  final _names = <AssetId, Set<String>>{};

  /// Each name of [names] that some file declares at its top level (a
  /// class, mixin, enum, extension type, extension, type alias, function or
  /// variable), with the paths of the files that declare it, in path order.
  Map<String, List<String>> declaring(Set<String> names) {
    if (names.isEmpty) {
      return const {};
    }
    final mention = RegExp(
      '(?<![\\w\$])(${names.map(RegExp.escape).join('|')})(?![\\w\$])',
    );
    final result = <String, List<String>>{};
    for (final MapEntry(key: id, value: text) in _texts.entries) {
      final mentioned = {
        for (final match in mention.allMatches(text)) match[1]!,
      };
      if (mentioned.isEmpty) {
        continue;
      }
      final declared = _namesOf(id, text);
      for (final name in mentioned) {
        if (declared.contains(name)) {
          (result[name] ??= []).add(id.path);
        }
      }
    }
    return result;
  }

  // The names [text] (the file [id]) declares at its top level.
  Set<String> _namesOf(AssetId id, String text) => _names.putIfAbsent(
    id,
    () => {
      for (final declaration in parseString(
        content: text,
        throwIfDiagnostics: false,
      ).unit.declarations)
        ...switch (declaration) {
          ClassDeclaration(:final namePart) ||
          EnumDeclaration(:final namePart) ||
          ExtensionTypeDeclaration(:final namePart) => [
            namePart.typeName.lexeme,
          ],
          MixinDeclaration(name: final token) ||
          TypeAlias(name: final token) ||
          FunctionDeclaration(name: final token) => [token.lexeme],
          ExtensionDeclaration(name: final token?) => [token.lexeme],
          TopLevelVariableDeclaration(:final variables) => [
            for (final variable in variables.variables) variable.name.lexeme,
          ],
          _ => const <String>[],
        },
    },
  );
}

const _reserved = {
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'Function',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'type',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
};
