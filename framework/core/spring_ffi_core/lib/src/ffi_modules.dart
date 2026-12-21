import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/ffi_exception.dart';
import 'package:spring_ffi_core/src/ffi_module.dart';

/// Every compiled module of the application, by name: the registry that
/// loads them and that `FfiTemplate` asks.
///
/// When the context starts it loads the modules that are not lazy, all at
/// once, checks each one's sha256, memory, imports and ABI, and fails the
/// start with one [FfiModulesLoadException] that lists every module that
/// failed; then it logs one line. Modules are kept apart: a trap in one
/// throws away that module's instance only. With `spring.ffi.total-memory`
/// the modules' memory limits together must fit in it (an edge function's
/// memory: 256 MB on Supabase), or the start fails.
///
/// ```dart
/// final modules = FfiModules(
///   [effects, codec],
///   totalMemory: DataSize.ofMegabytes(256),
/// );
/// await modules.afterPropertiesSet();
/// final gray = await modules.module('effects').call<Uint8List>(
///   'grayscale',
///   parts: {'picture': picture},
/// );
/// ```
///
/// Spring (Java): none; the nearest is a registry of named connections,
/// as Spring Cloud's binders.
final class FfiModules implements InitializingBean, DisposableBean {
  /// The registry of [modules]; [totalMemory] limits their memory
  /// together.
  FfiModules(Iterable<FfiModule> modules, {this.totalMemory})
    : _modules = {for (final module in modules) module.name: module};

  static const _log = SpringLog('spring_ffi_core.FfiModules');

  final Map<String, FfiModule> _modules;

  /// The most memory the modules may have together; `null`: no limit.
  final DataSize? totalMemory;

  /// The modules, in the order they are configured.
  Iterable<FfiModule> get modules => _modules.values;

  /// The names of the modules.
  Iterable<String> get names => _modules.keys;

  /// The module [name]; an [FfiModuleNotFoundException] when there is
  /// none.
  FfiModule module(String name) =>
      _modules[name] ??
      (throw FfiModuleNotFoundException(module: name, known: _modules.keys));

  /// Checks the memory of the modules together and loads those that are
  /// not lazy, in parallel.
  @override
  FutureOr<void> afterPropertiesSet() {
    _checkTotalMemory();
    final eager = [
      for (final module in _modules.values)
        if (!module.settings.lazy) module,
    ];
    if (eager.isEmpty) {
      return null;
    }
    return _load(eager);
  }

  Future<void> _load(List<FfiModule> eager) async {
    final watch = Stopwatch()..start();
    final results = await Future.wait([
      for (final module in eager)
        module.load().then<FfiException?>(
          (_) => null,
          onError: (Object error) => error is FfiException
              ? error
              : FfiModuleLoadException('$error', module: module.name),
        ),
    ]);
    final failures = results.nonNulls.toList();
    if (failures.isNotEmpty) {
      throw FfiModulesLoadException(failures);
    }
    final sizes = [
      for (final module in eager)
        '${module.name} ${_megabytes(module.byteLength ?? 0)}',
    ];
    _log.info(
      () =>
          'Loaded ${eager.length} WebAssembly '
          '${eager.length == 1 ? 'module' : 'modules'} (${sizes.join(', ')}) '
          'in ${watch.elapsedMilliseconds} ms',
    );
  }

  /// Drops every module's instance.
  @override
  void destroy() {
    for (final module in _modules.values) {
      module.close();
    }
  }

  void _checkTotalMemory() {
    final total = totalMemory;
    if (total == null) {
      return;
    }
    var sum = 0;
    for (final module in _modules.values) {
      sum += module.settings.memory.toBytes();
    }
    if (sum <= total.toBytes()) {
      return;
    }
    final limits = [
      for (final module in _modules.values)
        '${module.name} ${_megabytes(module.settings.memory.toBytes())}',
    ];
    throw FfiModulesLoadException([
      FfiModuleLoadException(
        'the modules may use ${_megabytes(sum)} of memory together '
        '(${limits.join(', ')}), over spring.ffi.total-memory '
        '(${_megabytes(total.toBytes())}): lower their '
        'spring.ffi.modules.<name>.memory',
        module: _modules.keys.join(', '),
      ),
    ]);
  }

  static String _megabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
