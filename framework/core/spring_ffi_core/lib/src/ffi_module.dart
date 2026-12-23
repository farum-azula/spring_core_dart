import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/abi/ffi_message.dart';
import 'package:spring_ffi_core/src/abi/wasm_binary.dart';
import 'package:spring_ffi_core/src/engine/wasm_engine.dart';
import 'package:spring_ffi_core/src/ffi_exception.dart';
import 'package:spring_ffi_core/src/ffi_module_settings.dart';
import 'package:spring_ffi_core/src/wasi/wasi_preview1.dart';

/// One compiled module, called by function name: a WebAssembly binary
/// that speaks the ABI of `docs/abi.md` (Rust's `#[spring_ffi::module]`).
///
/// Each module of `spring.ffi.modules` is a bean of this type, named
/// `ffiModule.<name>` and found by the qualifier `<name>`; `FfiModules`
/// holds them all and loads them, and `FfiTemplate` calls them by name.
///
/// ```dart
/// @Service()
/// class Codec {
///   Codec(@Qualifier('codec') this._codec);
///
///   final FfiModule _codec;
///
///   Future<Uint8List> encode(Uint8List frames) =>
///       _codec.call<Uint8List>('encode', parts: {'frames': frames});
/// }
/// ```
///
/// Arguments by parameter name: [Uint8List]s as binary parts (`parts`),
/// any other value as JSON through the `ObjectMapper` (`arguments`). A
/// result of `Uint8List` is the module's binary part `result`, `void` is
/// nothing, any other type is read from the JSON. A function that fails
/// throws an [FfiCallException]; a trap an [FfiTrapException], and the
/// next call gets a fresh instance.
///
/// Spring (Java): none; a `DataSource` is the nearest in its place: what a
/// template reaches by name.
final class FfiModule {
  /// The module [name] of [settings], compiled by `engine`, read through
  /// `locations` (the `ResourceLocations` bean), its JSON written and read
  /// by `objectMapper`.
  FfiModule(
    this.name,
    this.settings, {
    required this._engine,
    required this._locations,
    required this._objectMapper,
  }) : _log = SpringLog('spring_ffi_core.module.$name');

  /// The module's name: its key in `spring.ffi.modules`.
  final String name;

  /// Where it comes from and its limits.
  final FfiModuleSettings settings;

  final WasmEngine _engine;
  final ResourceLocations _locations;
  final ObjectMapper _objectMapper;
  final SpringLog _log;

  Future<WasmCompiledModule>? _loading;
  WasmCompiledModule? _compiled;
  Future<_Instance>? _instantiating;
  _Instance? _current;
  bool _closed = false;

  /// The size of the module's binary, once it is loaded.
  int? get byteLength => _byteLength;
  int? _byteLength;

  /// Whether the module is loaded (compiled, its ABI checked).
  bool get isLoaded => _compiled != null;

  /// Loads the module now: reads the binary, checks its sha256, its
  /// memory, its imports and its ABI, and compiles it. Calls do it
  /// themselves; `FfiModules` does it at the start for the modules that
  /// are not lazy. Throws an [FfiModuleLoadException]; a later call tries
  /// again.
  Future<void> load() async {
    await _compiledModule();
  }

  /// Calls [function] with [arguments] (JSON, by parameter name) and
  /// [parts] (bytes, by parameter name) and gives its result as a `T`:
  /// the binary part `result` for a [Uint8List], nothing for `void`, the
  /// JSON read through the `ObjectMapper` otherwise ([type] for a generic
  /// `T`).
  ///
  /// ```dart
  /// final gray = await effects.call<Uint8List>(
  ///   'grayscale',
  ///   parts: {'picture': picture},
  /// );
  /// ```
  Future<T> call<T>(
    String function, {
    Map<String, Object?> arguments = const {},
    Map<String, Uint8List> parts = const {},
    TypeInfo<T>? type,
  }) async {
    final instance = await _instance();
    final reply = _start(instance, function, arguments, parts);
    if (reply.status == FfiReplyStatus.stream) {
      _closeStream(instance, reply.handle);
      throw FfiCallException(
        'the function returns a stream: call stream<T>() for it',
        module: name,
        function: function,
      );
    }
    return _result<T>(reply, function, type);
  }

  /// Calls [function], whose result is a stream, and gives its elements
  /// as `T`s, each computed when the subscription asks for it (`await
  /// for` asks after each element is handled). Cancelling the
  /// subscription closes the stream in the module, so its other elements
  /// are never computed. An error of the module ends the stream with an
  /// [FfiCallException]; a trap with an [FfiTrapException].
  ///
  /// ```dart
  /// await for (final frame in effects.stream<Uint8List>(
  ///   'pulse',
  ///   arguments: {'pulse': pulse},
  ///   parts: {'picture': picture},
  /// )) {
  ///   frames.add(frame);
  /// }
  /// ```
  Stream<T> stream<T>(
    String function, {
    Map<String, Object?> arguments = const {},
    Map<String, Uint8List> parts = const {},
    TypeInfo<T>? type,
  }) async* {
    final instance = await _instance();
    final opened = _start(instance, function, arguments, parts);
    if (opened.status != FfiReplyStatus.stream) {
      if (opened.status == FfiReplyStatus.ok) {
        throw FfiCallException(
          'the function returns no stream: call call<T>() for it',
          module: name,
          function: function,
        );
      }
      _result<T>(opened, function, type);
      return;
    }
    final handle = opened.handle;
    var open = true;
    try {
      while (true) {
        if (instance.discarded) {
          open = false;
          throw FfiTrapException(
            "the module's instance was thrown away after a trap, so its "
            'open streams ended',
            module: name,
            function: function,
          );
        }
        final reply = _exchange(
          instance,
          function,
          (wasm) => wasm.call('spring_next', [handle]),
        );
        switch (reply.status) {
          case FfiReplyStatus.item:
            yield _value<T>(reply, function, type);
          case FfiReplyStatus.end:
            open = false;
            return;
          case FfiReplyStatus.error:
            open = false;
            throw FfiCallException(
              reply.message,
              module: name,
              function: function,
            );
          case final status:
            open = false;
            throw FfiTrapException(
              'the module answered ${status.name} to the next element of a '
              'stream',
              module: name,
              function: function,
            );
        }
      }
    } finally {
      if (open && !instance.discarded) {
        _closeStream(instance, handle);
      }
    }
  }

  /// Drops the module's instance and what it compiled; a later call loads
  /// it again. The context calls it when it closes.
  void close() {
    _closed = true;
    _current?.discarded = true;
    _current = null;
    _instantiating = null;
    _compiled = null;
    _loading = null;
  }

  Future<WasmCompiledModule> _compiledModule() {
    final compiled = _compiled;
    if (compiled != null) {
      return Future.syncValue(compiled);
    }
    return _loading ??= _load().then(
      (compiled) {
        _compiled = compiled;
        return compiled;
      },
      onError: (Object error, StackTrace stackTrace) {
        _loading = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  Future<WasmCompiledModule> _load() async {
    _closed = false;
    final location = SecretNames.maskedUrl(settings.location);
    final property = 'spring.ffi.modules.$name';
    final Uint8List bytes;
    try {
      bytes = await _locations.readAsBytes(
        settings,
        property: property,
        pinned: !settings.allowUnverified,
      );
    } on ResourceLocationException catch (error) {
      final unpinned = error.problems.any(
        (problem) => problem.contains('without a sha256'),
      );
      final optOut = unpinned
          ? ', or allow it with $property.allow-unverified: true'
          : '';
      throw _loadFailure('${error.problems.join('; ')}$optOut');
    } on Object catch (error) {
      throw _loadFailure('its location $location could not be read: $error');
    }
    try {
      return await _loaded(bytes, location);
    } on Object {
      // The next load asks the server, not the copy a cache kept.
      await _locations.evict(settings);
      rethrow;
    }
  }

  // Compiles and checks what was read from [location].
  Future<WasmCompiledModule> _loaded(Uint8List bytes, String location) async {
    final limited = _limitMemory(bytes);
    final WasmCompiledModule compiled;
    try {
      compiled = await _engine.compile(limited);
    } on WasmCompileException catch (error) {
      throw _loadFailure(
        'the ${_engine.name} engine does not compile it: ${error.message}',
      );
    }
    _checkImports(compiled);
    _checkExports(compiled);
    final instance = await _instantiate(compiled);
    final int? version;
    try {
      version = instance.wasm.call('spring_abi_version');
    } on WasmTrap catch (trap) {
      throw _loadFailure('spring_abi_version trapped: $trap');
    }
    if (version != abiVersion) {
      throw _loadFailure(
        'it speaks version $version of the ABI, and this host version '
        '$abiVersion; rebuild it with the spring_ffi crate of this release',
      );
    }
    _current = instance;
    _byteLength = bytes.length;
    _log.debug(
      () =>
          'Loaded the module $name ($location, ${bytes.length} bytes) on '
          'the ${_engine.name} engine',
    );
    return compiled;
  }

  /// The version of the ABI this host speaks.
  static const int abiVersion = 1;

  Uint8List _limitMemory(Uint8List bytes) {
    final WasmBinaryInfo info;
    try {
      info = WasmBinary.read(bytes);
    } on FormatException catch (error) {
      throw _loadFailure('it is no WebAssembly module: ${error.message}');
    }
    if (info.importedMemories.isNotEmpty) {
      throw _loadFailure(
        'it imports its memory (${info.importedMemories.join(', ')}); the '
        'ABI wants a module that exports its own',
      );
    }
    if (info.memories.length > 1) {
      throw _loadFailure(
        'it has ${info.memories.length} memories; the ABI uses one',
      );
    }
    if (info.memories.isEmpty) {
      return bytes;
    }
    final memory = info.memories.single;
    if (memory.shared || memory.is64 || memory.customPageSize) {
      throw _loadFailure(
        'its memory is ${_memoryKind(memory)}, '
        'which this host does not run: build it without threads, for '
        'wasm32',
      );
    }
    final limit = settings.memory.toBytes();
    final pages = limit ~/ wasmPageSize;
    if (memory.minimumPages > pages) {
      throw _loadFailure(
        'it starts with ${_megabytes(memory.minimumPages * wasmPageSize)} '
        'of memory, over its limit of ${_megabytes(limit)} '
        '(spring.ffi.modules.$name.memory)',
      );
    }
    final own = memory.maximumPages;
    if (own != null && own <= pages) {
      // Its own maximum is the stricter limit: the bytes stay as they are,
      // so a module compiled by the build (Cloudflare Workers) is found by
      // its sha256.
      return bytes;
    }
    return WasmBinary.withMemoryMaximum(bytes, pages);
  }

  void _checkImports(WasmCompiledModule compiled) {
    final refused = [
      for (final import in compiled.imports)
        if (!(import.kind == WasmExternKind.function &&
            (import.module == wasiPreview1 ||
                (import.module == 'spring_ffi' && import.name == 'panic'))))
          '$import',
    ];
    if (refused.isNotEmpty) {
      throw _loadFailure(
        'it imports what this host does not give: ${refused.join(', ')}. A '
        'module imports only wasi_snapshot_preview1 and spring_ffi.panic',
      );
    }
  }

  void _checkExports(WasmCompiledModule compiled) {
    final functions = {
      for (final export in compiled.exports)
        if (export.kind == WasmExternKind.function) export.name,
    };
    final hasMemory = compiled.exports.any(
      (export) => export.kind == WasmExternKind.memory,
    );
    final missing = [
      for (final name in _abiExports)
        if (!functions.contains(name)) name,
      if (!hasMemory) 'memory',
    ];
    if (missing.isNotEmpty) {
      throw _loadFailure(
        'it does not export ${missing.join(', ')} of the ABI: build it with '
        '#[spring_ffi::module] (docs/abi.md)',
      );
    }
  }

  static const _abiExports = [
    'spring_abi_version',
    'spring_alloc',
    'spring_free',
    'spring_call',
    'spring_next',
    'spring_close',
  ];

  Future<_Instance> _instance() async {
    final current = _current;
    if (current != null && !current.discarded) {
      return current;
    }
    final compiled = await _compiledModule();
    final again = _current;
    if (again != null && !again.discarded) {
      return again;
    }
    final instantiating = _instantiating ??= _instantiate(compiled).then(
      (instance) {
        _instantiating = null;
        if (_closed) {
          instance.discarded = true;
        } else {
          _current = instance;
        }
        return instance;
      },
      onError: (Object error, StackTrace stackTrace) {
        _instantiating = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    return await instantiating;
  }

  Future<_Instance> _instantiate(WasmCompiledModule compiled) async {
    final wasi = WasiPreview1(name);
    final instance = _Instance(wasi);
    final functions = <String, Map<String, WasmHostFunction>>{};
    final wasiNames = [
      for (final import in compiled.imports)
        if (import.module == wasiPreview1) import.name,
    ];
    if (wasiNames.isNotEmpty) {
      functions[wasiPreview1] = wasi.functionsFor(wasiNames);
    }
    if (compiled.imports.any((import) => import.module == 'spring_ffi')) {
      functions['spring_ffi'] = {
        'panic': WasmHostFunction(2, (memory, arguments) {
          instance.panic = utf8.decode(
            memory.read(arguments[0]!, arguments[1]!),
            allowMalformed: true,
          );
          return null;
        }),
      };
    }
    try {
      instance.wasm = await compiled.instantiate(functions);
      if (instance.wasm.exportsFunction('_initialize')) {
        instance.wasm.call('_initialize');
      }
    } on WasmTrap catch (trap) {
      throw _loadFailure(
        'its instance could not start: ${instance.panic ?? trap.message}',
      );
    } finally {
      wasi.flush();
    }
    return instance;
  }

  // Writes the call into the instance and reads its reply.
  FfiReply _start(
    _Instance instance,
    String function,
    Map<String, Object?> arguments,
    Map<String, Uint8List> parts,
  ) {
    final message = FfiMessages.encodeCall(
      function,
      json: arguments.isEmpty
          ? null
          : _objectMapper.writeValueAsString(arguments),
      parts: parts,
    );
    return _exchange(instance, function, (wasm) {
      final address = wasm.call('spring_alloc', [message.length])!;
      wasm.write(address, message);
      final reply = wasm.call('spring_call', [address, message.length]);
      wasm.call('spring_free', [address, message.length]);
      return reply;
    });
  }

  // Runs [step] (an export returning a reply's address) and reads the
  // reply; a trap throws the instance away.
  FfiReply _exchange(
    _Instance instance,
    String function,
    int? Function(WasmInstance wasm) step,
  ) {
    final wasm = instance.wasm;
    try {
      final address = step(wasm);
      if (address == null || address == 0) {
        throw const FormatException('the module returned no reply');
      }
      final length = ByteData.sublistView(
        wasm.read(address, 4),
      ).getUint32(0, Endian.little);
      if (length < 17 || address + length > wasm.length) {
        throw FormatException('a reply of $length bytes at $address');
      }
      final bytes = wasm.read(address, length);
      wasm.call('spring_free', [address, length]);
      return FfiMessages.decodeReply(bytes);
    } on WasmTrap catch (trap) {
      _discard(instance);
      final exit = instance.wasi.exitCode;
      throw FfiTrapException(
        exit != null
            ? 'the module exited with code $exit'
            : instance.panic ?? trap.message,
        module: name,
        function: function,
      );
    } on FormatException catch (error) {
      _discard(instance);
      throw FfiTrapException(
        "the module's reply is broken: ${error.message}",
        module: name,
        function: function,
      );
    } finally {
      instance.wasi.flush();
    }
  }

  void _closeStream(_Instance instance, int handle) {
    try {
      instance.wasm.call('spring_close', [handle]);
    } on WasmTrap {
      _discard(instance);
    }
  }

  void _discard(_Instance instance) {
    instance.discarded = true;
    if (identical(_current, instance)) {
      _current = null;
    }
    _log.warning(
      () => 'The module $name trapped; its next call gets a fresh instance',
    );
  }

  T _result<T>(FfiReply reply, String function, TypeInfo<T>? type) =>
      switch (reply.status) {
        FfiReplyStatus.ok => _value<T>(reply, function, type),
        FfiReplyStatus.error => throw FfiCallException(
          reply.message,
          module: name,
          function: function,
        ),
        FfiReplyStatus.unknown => throw FfiUnknownFunctionException(
          reply.message,
          module: name,
          function: function,
        ),
        final status => throw FfiTrapException(
          'the module answered ${status.name} to a call',
          module: name,
          function: function,
        ),
      };

  T _value<T>(FfiReply reply, String function, TypeInfo<T>? type) {
    if (T == _typeOf<void>()) {
      return null as T;
    }
    if (T == Uint8List || T == _typeOf<Uint8List?>()) {
      final bytes = reply.parts['result'];
      if (bytes == null) {
        if (null is T) {
          return null as T;
        }
        throw FfiCallException(
          'the function returned no bytes (no part "result")',
          module: name,
          function: function,
        );
      }
      return bytes as T;
    }
    final json = reply.json;
    if (json == null) {
      if (null is T) {
        return null as T;
      }
      throw FfiCallException(
        'the function returned nothing, where a $T was expected',
        module: name,
        function: function,
      );
    }
    try {
      return _objectMapper.readValue<T>(json, type);
    } on Exception catch (error) {
      throw FfiCallException(
        'its result is no $T: $error',
        module: name,
        function: function,
      );
    }
  }

  static String _memoryKind(WasmMemoryType memory) {
    if (memory.shared) {
      return 'shared';
    }
    if (memory.is64) {
      return '64-bit';
    }
    return 'of pages of another size';
  }

  FfiModuleLoadException _loadFailure(String message) =>
      FfiModuleLoadException(message, module: name);

  static String _megabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  static Type _typeOf<X>() => X;
}

// An instance of the module, with its WASI and the text of its last panic.
final class _Instance {
  _Instance(this.wasi);

  final WasiPreview1 wasi;
  late WasmInstance wasm;
  String? panic;
  bool discarded = false;
}
