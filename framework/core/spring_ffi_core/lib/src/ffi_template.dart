import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/ffi_module.dart';
import 'package:spring_ffi_core/src/ffi_modules.dart';

/// Calls the functions of compiled modules by module and function name:
/// the imperative API of `spring_ffi_core`. `@FfiExchange` interfaces are
/// written on it.
///
/// The template itself is not generic, its methods are: each function
/// returns a type of its own, as each `RestTemplate.getForObject<T>`
/// call does.
///
/// ```dart
/// @Service()
/// class Thumbnails {
///   Thumbnails(this._ffi);
///
///   final FfiTemplate _ffi;
///
///   Future<Uint8List> gray(Uint8List picture) => _ffi.call<Uint8List>(
///     'effects',
///     'grayscale',
///     parts: {'picture': picture},
///   );
/// }
/// ```
///
/// Arguments, results and failures are those of [FfiModule.call] and
/// [FfiModule.stream]; a module that is not configured throws an
/// `FfiModuleNotFoundException`.
///
/// Spring (Java): the place of `JdbcTemplate` or `RestTemplate`: the one
/// class an application calls, on what the configuration set up.
final class FfiTemplate {
  /// The template over [modules].
  FfiTemplate(this.modules);

  /// The modules it calls.
  final FfiModules modules;

  /// Calls [function] of [module]; see [FfiModule.call].
  Future<T> call<T>(
    String module,
    String function, {
    Map<String, Object?> arguments = const {},
    Map<String, Uint8List> parts = const {},
    TypeInfo<T>? type,
  }) async {
    final target = modules.module(module);
    final result = await target.call<T>(
      function,
      arguments: arguments,
      parts: parts,
      type: type,
    );
    return result;
  }

  /// Calls [function] of [module], whose result is a stream; see
  /// [FfiModule.stream].
  Stream<T> stream<T>(
    String module,
    String function, {
    Map<String, Object?> arguments = const {},
    Map<String, Uint8List> parts = const {},
    TypeInfo<T>? type,
  }) async* {
    final target = modules.module(module);
    yield* target.stream<T>(
      function,
      arguments: arguments,
      parts: parts,
      type: type,
    );
  }
}
