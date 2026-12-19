// A starter's optional dependencies: the packages its pubspec.yaml lists
// under `spring: optional_dependencies:`, which the generator does not
// follow when it collects the auto-configurations of an application
// (Maven's `<optional>true</optional>`). An optional package is in an
// application only when the application, or another of its dependencies
// that does not mark it optional, depends on it. What a module of the
// starter needs of it is read from the module's code: the packages its
// libraries import, as Spring Boot's `@ConditionalOnClass` asks the class
// path.
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';

/// The section of a package's pubspec.yaml the generator reads,
/// `spring:`.
const springPubspecSection = 'spring';

/// The key of [springPubspecSection] that lists a package's optional
/// dependencies, `optional_dependencies`.
const optionalDependenciesKey = 'optional_dependencies';

/// The dependencies [pubspec] (a package's pubspec.yaml, parsed) marks
/// optional: the names listed under `spring: optional_dependencies:` that
/// are among its `dependencies`. Empty when it marks none.
///
/// ```yaml
/// dependencies:
///   spring_boot_starter_ai: ^0.12.3
///
/// spring:
///   optional_dependencies:
///     - spring_boot_starter_ai
/// ```
Set<String> optionalDependencies(Object? pubspec) {
  if (pubspec is! Map) {
    return const {};
  }
  final dependencies = pubspec['dependencies'];
  final section = pubspec[springPubspecSection];
  final listed = section is Map ? section[optionalDependenciesKey] : null;
  if (dependencies is! Map || listed is! List) {
    return const {};
  }
  return {
    for (final name in listed)
      if (name is String && dependencies.containsKey(name)) name,
  };
}

/// The other packages the code of an auto-configuration module uses: the
/// packages of what its initializer names, and of what the declarations of
/// its auto-configuration library it names name in turn; and the packages
/// the libraries of its own package that it names import or export, as
/// far as they go in that package. The auto-configuration library's own
/// imports are not counted: it imports what every module of the package
/// needs.
///
/// ```dart
/// final used = await ModuleDependencies(buildStep.resolver).of(module);
/// // {'spring_boot_dart', 'spring_boot_starter_ai', ...}
/// ```
final class ModuleDependencies {
  /// Reads the code with [resolver].
  ModuleDependencies(this.resolver);

  /// Resolves the declarations read.
  final Resolver resolver;

  // The packages each library of a module's package reaches through its
  // imports and exports, there.
  final _libraries = <Uri, Set<String>>{};

  /// The packages the code of the module [module] (a top-level variable of
  /// its package's auto-configuration library) uses, its own package
  /// left out.
  Future<Set<String>> of(TopLevelVariableElement module) async {
    final home = module.library;
    final package = _packageOf(home.uri);
    if (package == null) {
      return const {};
    }
    final used = <String>{};
    final read = <Element>{};
    final pending = <Element>[module];
    final libraries = <LibraryElement>{};
    while (pending.isNotEmpty) {
      final declaration = pending.removeLast();
      if (!read.add(declaration)) {
        continue;
      }
      final fragment = declaration.firstFragment;
      final node = await resolver.astNodeFor(fragment, resolve: true);
      if (node == null) {
        continue;
      }
      final visitor = _NamedElements();
      node.accept(visitor);
      for (final element in visitor.found) {
        final library = element.library;
        if (library == null) {
          continue;
        }
        if (library == home) {
          // A declaration of the auto-configuration library itself: what
          // it names counts.
          if (_topLevel(element) case final declared?) {
            pending.add(declared);
          }
          continue;
        }
        switch (_packageOf(library.uri)) {
          case null:
            break;
          case final other when other != package:
            used.add(other);
          default:
            libraries.add(library);
        }
      }
    }
    for (final library in libraries) {
      used.addAll(_reached(library, home, package));
    }
    return used;
  }

  // The packages [library] of [package] imports or exports, and those the
  // libraries of [package] it imports or exports do, as far as they go;
  // [home], the auto-configuration library, is not followed.
  Set<String> _reached(
    LibraryElement library,
    LibraryElement home,
    String package,
  ) {
    final cached = _libraries[library.uri];
    if (cached != null) {
      return cached;
    }
    final reached = <String>{};
    final seen = <Uri>{library.uri};
    final pending = [library];
    while (pending.isNotEmpty) {
      final next = pending.removeLast();
      for (final other in [
        for (final fragment in next.fragments) ...fragment.importedLibraries,
        ...next.exportedLibraries,
      ]) {
        final name = _packageOf(other.uri);
        if (name == null || other == home) {
          continue;
        }
        if (name != package) {
          reached.add(name);
        } else if (seen.add(other.uri)) {
          pending.add(other);
        }
      }
    }
    return _libraries[library.uri] = reached;
  }

  // The declaration of [element] at the top of its library: the variable
  // of a getter, the class of a member; `null` for what is not declared
  // at the top (a parameter, a local).
  static Element? _topLevel(Element element) {
    var current = element;
    if (current case PropertyAccessorElement(
      isOriginDeclaration: false,
      :final variable,
    )) {
      current = variable;
    }
    while (true) {
      final enclosing = current.enclosingElement;
      if (enclosing is LibraryElement) {
        return current;
      }
      if (enclosing == null) {
        return null;
      }
      current = enclosing;
    }
  }

  // The package of a `package:` library URI; `null` for `dart:` and the
  // rest.
  static String? _packageOf(Uri uri) =>
      uri.isScheme('package') && uri.pathSegments.isNotEmpty
      ? uri.pathSegments.first
      : null;
}

// The elements a declaration names: by an identifier (a variable, a
// function, a constructor's class) or by a type.
final class _NamedElements extends RecursiveAstVisitor<void> {
  final found = <Element>{};

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    super.visitSimpleIdentifier(node);
    if (node.element case final element?) {
      found.add(element);
    }
  }

  @override
  void visitNamedType(NamedType node) {
    super.visitNamedType(node);
    if (node.element case final element?) {
      found.add(element);
    }
  }
}
