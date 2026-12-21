import 'dart:convert';
import 'dart:typed_data';

/// The size of a WebAssembly memory page.
const int wasmPageSize = 65536;

/// The memory a module declares: its own (a memory section) or one it
/// imports.
final class WasmMemoryType {
  /// A memory of [minimumPages] pages, at most [maximumPages].
  const WasmMemoryType({
    required this.minimumPages,
    this.maximumPages,
    this.shared = false,
    this.is64 = false,
    this.customPageSize = false,
  });

  /// The pages the memory starts with.
  final int minimumPages;

  /// The most pages it may grow to; `null`: no maximum of its own.
  final int? maximumPages;

  /// A memory shared between threads.
  final bool shared;

  /// A 64-bit memory (`memory64`).
  final bool is64;

  /// A memory with pages of another size (custom page sizes).
  final bool customPageSize;
}

/// What the loader reads of a module's binary before it compiles it.
final class WasmBinaryInfo {
  /// A module with these [memories] and [importedMemories].
  const WasmBinaryInfo({
    required this.memories,
    required this.importedMemories,
  });

  /// The memories the module defines.
  final List<WasmMemoryType> memories;

  /// The names of the memories it imports (`env.memory`).
  final List<String> importedMemories;
}

/// Reads the memory of a module's binary and writes a maximum into it,
/// without compiling it: the engines refuse to grow a memory past its
/// declared maximum, on every platform.
abstract final class WasmBinary {
  /// The memories of [bytes]; a [FormatException] for bytes that are no
  /// WebAssembly module.
  static WasmBinaryInfo read(Uint8List bytes) {
    final memories = <WasmMemoryType>[];
    final imported = <String>[];
    for (final section in _sections(bytes)) {
      final reader = _Reader(bytes, section.start, section.end);
      if (section.id == _importSection) {
        final count = reader.unsigned();
        for (var index = 0; index < count; index++) {
          final module = reader.name();
          final name = reader.name();
          switch (reader.byte()) {
            case 0x00:
              reader.unsigned();
            case 0x01:
              reader
                ..referenceType()
                ..limits();
            case 0x02:
              reader.limits();
              imported.add('$module.$name');
            case 0x03:
              reader
                ..valueType()
                ..byte();
            case 0x04:
              reader
                ..byte()
                ..unsigned();
            case final kind:
              throw FormatException('an import of the unknown kind $kind');
          }
        }
      } else if (section.id == _memorySection) {
        final count = reader.unsigned();
        for (var index = 0; index < count; index++) {
          memories.add(reader.limits());
        }
      }
    }
    return WasmBinaryInfo(memories: memories, importedMemories: imported);
  }

  /// [bytes] with the one memory of the module limited to [maximumPages]
  /// (or its own maximum, when that is lower); the other sections are
  /// kept as they are.
  static Uint8List withMemoryMaximum(Uint8List bytes, int maximumPages) {
    final builder = BytesBuilder(copy: false)
      ..add(Uint8List.sublistView(bytes, 0, 8));
    for (final section in _sections(bytes)) {
      if (section.id != _memorySection) {
        builder.add(Uint8List.sublistView(bytes, section.header, section.end));
        continue;
      }
      final reader = _Reader(bytes, section.start, section.end);
      if (reader.unsigned() != 1) {
        throw const FormatException('a module with more than one memory');
      }
      final memory = reader.limits();
      final own = memory.maximumPages;
      final maximum = own != null && own < maximumPages ? own : maximumPages;
      final contents = [
        ..._leb(1),
        0x01,
        ..._leb(memory.minimumPages),
        ..._leb(maximum),
      ];
      builder
        ..addByte(_memorySection)
        ..add(_leb(contents.length))
        ..add(contents);
    }
    return builder.takeBytes();
  }

  static const _importSection = 2;
  static const _memorySection = 5;

  static Iterable<_Section> _sections(Uint8List bytes) sync* {
    if (bytes.length < 8 ||
        bytes[0] != 0x00 ||
        bytes[1] != 0x61 ||
        bytes[2] != 0x73 ||
        bytes[3] != 0x6D) {
      throw const FormatException(r'not a WebAssembly module (no \0asm)');
    }
    if (bytes[4] != 1 || bytes[5] != 0 || bytes[6] != 0 || bytes[7] != 0) {
      throw const FormatException(
        'a WebAssembly binary of another version than 1 (a component?)',
      );
    }
    final reader = _Reader(bytes, 8, bytes.length);
    while (!reader.done) {
      final header = reader.offset;
      final id = reader.byte();
      final size = reader.unsigned();
      final start = reader.offset;
      final end = start + size;
      if (end > bytes.length) {
        throw const FormatException('a section goes past the end');
      }
      yield _Section(id, header, start, end);
      reader.offset = end;
    }
  }

  static List<int> _leb(int value) {
    final bytes = <int>[];
    var rest = value;
    do {
      var byte = rest % 128;
      rest ~/= 128;
      if (rest != 0) {
        byte |= 0x80;
      }
      bytes.add(byte);
    } while (rest != 0);
    return bytes;
  }
}

final class _Section {
  const _Section(this.id, this.header, this.start, this.end);

  final int id;
  final int header;
  final int start;
  final int end;
}

final class _Reader {
  _Reader(this.bytes, this.offset, this.end);

  final Uint8List bytes;
  int offset;
  final int end;

  bool get done => offset >= end;

  int byte() {
    if (offset >= end) {
      throw const FormatException('the module ends inside a section');
    }
    return bytes[offset++];
  }

  // Multiplied rather than shifted: on the web a shift keeps 32 bits.
  int unsigned() {
    var result = 0;
    var factor = 1;
    for (var count = 0; count < 8; count++) {
      final value = byte();
      result += (value & 0x7F) * factor;
      if (value & 0x80 == 0) {
        return result;
      }
      factor *= 128;
    }
    throw const FormatException('a number too long');
  }

  void signed() {
    while (byte() & 0x80 != 0) {}
  }

  String name() {
    final length = unsigned();
    if (offset + length > end) {
      throw const FormatException('a name goes past its section');
    }
    final text = utf8.decode(
      Uint8List.sublistView(bytes, offset, offset + length),
      allowMalformed: true,
    );
    offset += length;
    return text;
  }

  void referenceType() {
    final type = byte();
    if (type == 0x63 || type == 0x64) {
      signed();
    }
  }

  void valueType() => referenceType();

  WasmMemoryType limits() {
    final flags = byte();
    final minimum = unsigned();
    final maximum = flags & 0x01 != 0 ? unsigned() : null;
    final customPageSize = flags & 0x08 != 0;
    if (customPageSize) {
      unsigned();
    }
    return WasmMemoryType(
      minimumPages: minimum,
      maximumPages: maximum,
      shared: flags & 0x02 != 0,
      is64: flags & 0x04 != 0,
      customPageSize: customPageSize,
    );
  }
}
