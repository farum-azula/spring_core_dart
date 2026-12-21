import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/engine/wasm_engine.dart';

/// The module name of WASI preview 1's imports.
const String wasiPreview1 = 'wasi_snapshot_preview1';

/// The host's WASI preview 1, the same on every engine: what Rust's `std`
/// on `wasm32-wasip1` and C or C++ built with wasi-libc import.
///
/// - Allowed: secure random numbers, the real-time and monotonic clocks,
///   lines written to 1 and 2 (to the log: stdout at `info`, stderr at
///   `warn`, under `spring_ffi_core.module.<name>`), empty arguments and
///   environment, nothing to read on 0, no directories.
/// - Denied: files, directories, sockets and polling (`ENOTCAPABLE`), and
///   `proc_exit`, which ends the call with a trap ([exitCode] says so).
///
/// The host's environment is never visible to a module.
final class WasiPreview1 {
  /// The shim of the module [module], whose output goes to its log.
  WasiPreview1(String module)
    : _log = SpringLog('spring_ffi_core.module.$module');

  final SpringLog _log;
  final _random = Random.secure();
  final _started = Stopwatch()..start();
  final _lines = [BytesBuilder(), BytesBuilder()];

  /// The code of the module's last `proc_exit`; `null` when it has not
  /// exited.
  int? exitCode;

  static const _success = 0;
  static const _badDescriptor = 8;
  static const _fault = 21;
  static const _invalid = 28;
  static const _notSeekable = 70;
  static const _notCapable = 76;

  /// The functions for the WASI imports [names] of a module: those of the
  /// shim, and a denial for every other one.
  Map<String, WasmHostFunction> functionsFor(Iterable<String> names) => {
    for (final name in names)
      name: _functions[name] ?? WasmHostFunction(0, (_, _) => _notCapable),
  };

  late final Map<String, WasmHostFunction> _functions = {
    'args_sizes_get': const WasmHostFunction(2, _sizes),
    'args_get': WasmHostFunction(2, (_, _) => _success),
    'environ_sizes_get': const WasmHostFunction(2, _sizes),
    'environ_get': WasmHostFunction(2, (_, _) => _success),
    'clock_res_get': const WasmHostFunction(2, _clockResolution),
    'clock_time_get': WasmHostFunction(3, _clockTime),
    'random_get': WasmHostFunction(2, _randomBytes),
    'fd_write': WasmHostFunction(4, _write),
    'fd_read': const WasmHostFunction(4, _read),
    'fd_close': WasmHostFunction(1, (_, arguments) => _standard(arguments[0])),
    'fd_fdstat_get': const WasmHostFunction(2, _descriptorStatus),
    'fd_filestat_get': const WasmHostFunction(2, _fileStatus),
    'fd_prestat_get': WasmHostFunction(2, (_, _) => _badDescriptor),
    'fd_prestat_dir_name': WasmHostFunction(3, (_, _) => _badDescriptor),
    'fd_seek': WasmHostFunction(4, (_, arguments) {
      final standard = _standard(arguments[0]);
      return standard == _success ? _notSeekable : standard;
    }),
    'sched_yield': WasmHostFunction(0, (_, _) => _success),
    'proc_exit': WasmHostFunction(1, (_, arguments) {
      exitCode = (arguments[0] ?? 0).toSigned(32);
      throw StateError('the module exited with code $exitCode');
    }),
  };

  /// Writes out what the module printed without ending the line, after a
  /// call.
  void flush() {
    for (final (index, line) in _lines.indexed) {
      if (line.isNotEmpty) {
        _emit(index + 1, line.takeBytes());
      }
    }
  }

  static int _standard(int? descriptor) =>
      descriptor != null && descriptor <= 2 ? _success : _badDescriptor;

  // A count and a size of zero: no arguments, no environment.
  static int _sizes(WasmMemory memory, List<int?> arguments) {
    memory
      ..write(arguments[0]!, _u32(0))
      ..write(arguments[1]!, _u32(0));
    return _success;
  }

  static int _clockResolution(WasmMemory memory, List<int?> arguments) {
    if ((arguments[0] ?? 99) > 3) {
      return _invalid;
    }
    memory.write(arguments[1]!, _u64(BigInt.from(1000)));
    return _success;
  }

  int _clockTime(WasmMemory memory, List<int?> arguments) {
    final BigInt nanoseconds;
    switch (arguments[0]) {
      case 0:
        nanoseconds =
            BigInt.from(DateTime.now().microsecondsSinceEpoch) *
            BigInt.from(1000);
      case 1 || 2 || 3:
        nanoseconds =
            BigInt.from(_started.elapsedMicroseconds) * BigInt.from(1000);
      default:
        return _invalid;
    }
    memory.write(arguments[2]!, _u64(nanoseconds));
    return _success;
  }

  int _randomBytes(WasmMemory memory, List<int?> arguments) {
    final bytes = Uint8List(arguments[1]!);
    for (var index = 0; index < bytes.length; index++) {
      bytes[index] = _random.nextInt(256);
    }
    memory.write(arguments[0]!, bytes);
    return _success;
  }

  int _write(WasmMemory memory, List<int?> arguments) {
    final [descriptor, vectors, count, written] = arguments;
    if (descriptor != 1 && descriptor != 2) {
      return _badDescriptor;
    }
    if (vectors == null || count == null || written == null) {
      return _fault;
    }
    final table = ByteData.sublistView(memory.read(vectors, count * 8));
    final line = _lines[descriptor! - 1];
    var total = 0;
    for (var index = 0; index < count; index++) {
      final address = table.getUint32(index * 8, Endian.little);
      final length = table.getUint32(index * 8 + 4, Endian.little);
      final bytes = memory.read(address, length);
      total += length;
      var start = 0;
      for (var at = 0; at < bytes.length; at++) {
        if (bytes[at] == 0x0A) {
          line.add(Uint8List.sublistView(bytes, start, at));
          _emit(descriptor, line.takeBytes());
          start = at + 1;
        }
      }
      line.add(Uint8List.sublistView(bytes, start));
    }
    memory.write(written, _u32(total));
    return _success;
  }

  static int _read(WasmMemory memory, List<int?> arguments) {
    if (arguments[0] != 0) {
      return _badDescriptor;
    }
    memory.write(arguments[3]!, _u32(0));
    return _success;
  }

  // A character device, with no rights to anything else.
  static int _descriptorStatus(WasmMemory memory, List<int?> arguments) {
    final standard = _standard(arguments[0]);
    if (standard != _success) {
      return standard;
    }
    memory.write(arguments[1]!, Uint8List(24)..[0] = 2);
    return _success;
  }

  static int _fileStatus(WasmMemory memory, List<int?> arguments) {
    final standard = _standard(arguments[0]);
    if (standard != _success) {
      return standard;
    }
    memory.write(arguments[1]!, Uint8List(64)..[16] = 2);
    return _success;
  }

  void _emit(int descriptor, Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    if (descriptor == 1) {
      _log.info(text);
    } else {
      _log.warning(text);
    }
  }

  static Uint8List _u32(int value) =>
      Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.little);

  static Uint8List _u64(BigInt value) {
    final mask = BigInt.from(0xFFFFFFFF);
    final bytes = Uint8List(8);
    bytes.buffer.asByteData()
      ..setUint32(0, (value & mask).toInt(), Endian.little)
      ..setUint32(4, ((value >> 32) & mask).toInt(), Endian.little);
    return bytes;
  }
}
