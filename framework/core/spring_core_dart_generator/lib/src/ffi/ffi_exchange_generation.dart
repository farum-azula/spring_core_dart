// spring_ffi_core's part of the module build: each `@FfiExchange`
// interface becomes a bean made as a generated class whose methods call
// the module's functions on `FfiTemplate`, checked while the build runs.
import 'package:analyzer/dart/element/element.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/ffi/ffi_exchange_emitter.dart';
import 'package:spring_core_dart_generator/src/ffi/ffi_exchange_model.dart';
import 'package:spring_core_dart_generator/src/ffi/ffi_exchange_scanner.dart';

/// The compiled modules' part of the module build.
///
/// - An `@FfiExchange('<module>')` interface is a bean, made as the
///   generated class `_$<Interface>FfiExchange` over the `FfiTemplate`
///   bean; the start fails when the module is not configured.
/// - Each abstract method calls the function of its name in `snake_case`
///   (or of its own `@FfiExchange('<function>')`): its `Uint8List`
///   parameters as binary parts, the others as JSON, each under its name
///   in `snake_case`; a `Future<T>` result with `call`, a `Stream<T>` with
///   `stream`.
/// - What cannot be called fails the build, all problems in one report:
///   a method that is not asynchronous, a parameter that cannot travel,
///   two methods calling one function, and in an application a module its
///   configuration files do not name.
///
/// ```dart
/// // Input:
/// @FfiExchange('effects')
/// abstract interface class Effects {
///   @FfiExchange('blur-v2')
///   Future<Uint8List> blur(Uint8List picture, Blur blur);
/// }
///
/// // Output (in the module):
/// final class _$EffectsFfiExchange implements Effects {
///   _$EffectsFfiExchange(this._ffi) {
///     _ffi.modules.module('effects');
///   }
///   final FfiTemplate _ffi;
///   @override
///   Future<Uint8List> blur(Uint8List picture, Blur blur) =>
///       _ffi.call<Uint8List>('effects', 'blur-v2',
///           arguments: {'blur': blur}, parts: {'picture': picture});
/// }
/// ```
///
/// Spring (Java): none; the place of `HttpServiceProxyFactory` for an
/// `@HttpExchange` interface.
final class FfiExchangeGeneration extends PackageGeneration {
  /// The part; it keeps no state of a build.
  const FfiExchangeGeneration();

  @override
  String get package => 'spring_ffi_core';

  @override
  PackageBuild get build => const PackageBuild(
    'spring.ffi.enabled',
    whenMissing: BuildInclusion.always,
  );

  @override
  List<AnnotationPlacement> get placements => const [_FfiExchangePlacement()];

  @override
  bool claimClass(ClassElement element, ModuleScan scan) =>
      FfiExchangeScanner(scan).claim(element);

  @override
  Future<void> checkModule(ModuleBuild build) async =>
      FfiExchangeScanner.checkModules(build);

  @override
  Iterable<Spec> classes(ModuleEmission emission) =>
      _emitter(emission).classes();

  @override
  Expression? beanCreation(BeanModel bean, ModuleEmission emission) =>
      switch (bean.creation) {
        FfiExchangeCreation(:final model) => _emitter(
          emission,
        ).creation(model),
        _ => null,
      };

  static FfiExchangeEmitter _emitter(ModuleEmission emission) =>
      FfiExchangeEmitter(emission, FfiExchangeModuleModel.of(emission.module));
}

// `@FfiExchange` goes on an interface (its module) or on an abstract
// method of one (its function); elsewhere nothing reads it.
final class _FfiExchangePlacement extends CheckedPlacement {
  const _FfiExchangePlacement() : super(const [ffiExchangeChecker]);

  @override
  String? problem(AnnotationSite site) {
    final element = site.element;
    return switch (site.kind) {
      PlaceKind.classDeclaration when element is ClassElement =>
        ffiExchangeClassProblem(element),
      PlaceKind.method when !site.ownerHas(const [ffiExchangeChecker]) =>
        '${site.name} on ${site.subject}: ${site.ownerName} has no '
            '@FfiExchange naming its module, so nothing reads it. Add '
            "@FfiExchange('<module>') to ${site.ownerName}.",
      PlaceKind.method when element is MethodElement && element.isAbstract =>
        null,
      PlaceKind.method =>
        '${site.name} on ${site.subject}: a method with a body is no call; '
            'the build writes the abstract methods of an @FfiExchange '
            'interface. Remove the body, or the annotation.',
      _ =>
        '${site.name} on ${site.subject}: it goes on an interface of calls '
            '(its module) or on one of its methods (its function).',
    };
  }
}
