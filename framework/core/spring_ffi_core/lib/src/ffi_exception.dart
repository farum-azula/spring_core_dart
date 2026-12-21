/// A failure of a compiled module, or of a call to one of its functions.
///
/// Spring (Java): none; its place is that of `DataAccessException`, the
/// root of what a template throws.
abstract class FfiException implements Exception {
  /// A failure of the module [module] (and of its function [function]).
  FfiException(this.message, {required this.module, this.function});

  /// What happened.
  final String message;

  /// The module's name (`spring.ffi.modules.<name>`).
  final String module;

  /// The function called, when a call failed.
  final String? function;

  // The class's name, written out: a release build minifies runtimeType.
  String get _type;

  @override
  String toString() {
    final where = function == null
        ? 'module $module'
        : 'module $module, function $function';
    return '$_type ($where): $message';
  }
}

/// The function returned an error (Rust's `Err`): the module is fine and
/// takes the next call as before.
final class FfiCallException extends FfiException {
  /// The error [message] of [function].
  FfiCallException(super.message, {required super.module, super.function});

  @override
  String get _type => 'FfiCallException';
}

/// The module trapped: a panic, memory it could not grow past its limit,
/// a stack overflow, an exit. Its instance is thrown away; the next call
/// gets a fresh one, whose memory starts over, and the module's open
/// streams end with this exception.
final class FfiTrapException extends FfiException {
  /// The trap of [function]: the panic's text when the module sent one.
  FfiTrapException(super.message, {required super.module, super.function});

  @override
  String get _type => 'FfiTrapException';
}

/// The module has no function of the name called.
final class FfiUnknownFunctionException extends FfiException {
  /// The call of [function], which the module does not have.
  FfiUnknownFunctionException(
    super.message, {
    required super.module,
    required String super.function,
  });

  @override
  String get _type => 'FfiUnknownFunctionException';
}

/// A module could not be loaded: its location, its sha256, its binary,
/// its imports, its ABI or its memory.
final class FfiModuleLoadException extends FfiException {
  /// The failure of the module [module] to load.
  FfiModuleLoadException(super.message, {required super.module});

  @override
  String get _type => 'FfiModuleLoadException';
}

/// No module of the name asked for is configured.
final class FfiModuleNotFoundException extends FfiException {
  /// The module [module], which [known] does not list.
  FfiModuleNotFoundException({
    required super.module,
    required Iterable<String> known,
  }) : super(
         known.isEmpty
             ? 'no module is configured (spring.ffi.modules)'
             : 'no module of this name is configured; the modules are '
                   '${known.join(', ')}',
       );

  @override
  String get _type => 'FfiModuleNotFoundException';
}

/// Modules failed to load when the application started: every one of
/// them, in one exception.
final class FfiModulesLoadException implements Exception {
  /// The [failures], one per module.
  FfiModulesLoadException(this.failures);

  /// What each module that failed says.
  final List<FfiException> failures;

  @override
  String toString() {
    final count = failures.length;
    final lines = [for (final failure in failures) '- $failure'];
    return 'FfiModulesLoadException: $count '
        '${count == 1 ? 'module' : 'modules'} failed to load:\n'
        '${lines.join('\n')}';
  }
}
