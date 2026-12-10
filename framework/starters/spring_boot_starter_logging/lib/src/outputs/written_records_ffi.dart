import 'dart:ffi';
import 'dart:io' show Platform;

/// How many records the log isolate has written for one isolate that
/// logs, in memory both isolates reach: the log isolate adds each batch
/// once it is written ([add]); the isolate that logs reads it ([value])
/// while it waits for room at a full queue, when the log isolate's
/// answers, which come through its event loop, cannot reach it.
///
/// One 32-bit count, which every platform reads and writes whole, kept
/// modulo 2^32; only the log isolate writes it. Not exported.
final class WrittenRecords {
  WrittenRecords._(this._cell);

  /// A count at zero; `null` where such memory cannot be had, and a full
  /// queue then drops records instead of waiting.
  static WrittenRecords? allocate() {
    try {
      return WrittenRecords._(_NativeMemory.instance.allocate()..value = 0);
    } on Object {
      return null;
    }
  }

  final Pointer<Uint32> _cell;

  /// Where the count is, for the log isolate.
  int get address => _cell.address;

  /// The records written so far, modulo 2^32.
  int get value => _cell.value;

  /// Adds [records] to the count at [address]: what the log isolate does
  /// after writing a batch, before it answers it.
  static void add(int address, int records) {
    final cell = Pointer<Uint32>.fromAddress(address);
    cell.value = (cell.value + records) & 0xFFFFFFFF;
  }

  /// Gives the memory back, once the log isolate has answered every batch
  /// that carried [address].
  void free() => _NativeMemory.instance.free(_cell);
}

// The C library's allocator, found in the process (no dependency on
// package:ffi): calloc and free, LocalAlloc and LocalFree on Windows.
final class _NativeMemory {
  _NativeMemory._(this._allocate, this._free);

  factory _NativeMemory._open() {
    if (Platform.isWindows) {
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final localAlloc = kernel32
          .lookupFunction<
            Pointer<Void> Function(Uint32, IntPtr),
            Pointer<Void> Function(int, int)
          >('LocalAlloc');
      final localFree = kernel32
          .lookupFunction<
            Pointer<Void> Function(Pointer<Void>),
            Pointer<Void> Function(Pointer<Void>)
          >('LocalFree');
      // LMEM_ZEROINIT: zeroed, fixed memory.
      return _NativeMemory._(
        (size) => localAlloc(0x40, size),
        (pointer) => localFree(pointer),
      );
    }
    final process = DynamicLibrary.process();
    final calloc = process
        .lookupFunction<
          Pointer<Void> Function(IntPtr, IntPtr),
          Pointer<Void> Function(int, int)
        >('calloc');
    final free = process
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('free');
    return _NativeMemory._((size) => calloc(1, size), free);
  }

  static final instance = _NativeMemory._open();

  final Pointer<Void> Function(int size) _allocate;
  final void Function(Pointer<Void> pointer) _free;

  Pointer<Uint32> allocate() {
    final pointer = _allocate(8);
    if (pointer == nullptr) {
      throw StateError('out of native memory');
    }
    return pointer.cast();
  }

  void free(Pointer<Uint32> pointer) => _free(pointer.cast());
}
