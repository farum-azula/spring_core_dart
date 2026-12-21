import 'dart:convert';
import 'dart:typed_data';

/// The status of a module's reply (`docs/abi.md`).
enum FfiReplyStatus {
  /// The call's result.
  ok(0),

  /// The call failed, or a stream did: `{"message": "…"}`.
  error(1),

  /// A stream was opened; its handle is in the reply.
  stream(2),

  /// One element of a stream.
  item(3),

  /// The stream has no more elements.
  end(4),

  /// The module has no function of the call's name.
  unknown(5);

  FfiReplyStatus(this.code);

  /// The status byte.
  final int code;

  /// The status of the byte [code], or null for a byte no status has.
  static FfiReplyStatus? of(int code) =>
      code >= 0 && code < values.length ? values[code] : null;
}

/// What a module answered: a status, the handle of a stream, JSON and
/// binary parts.
final class FfiReply {
  /// A reply of [status].
  const FfiReply(
    this.status, {
    this.handle = 0,
    this.json,
    this.parts = const {},
  });

  /// What the reply says.
  final FfiReplyStatus status;

  /// The stream's handle ([FfiReplyStatus.stream]), `0` otherwise.
  final int handle;

  /// The JSON of the reply; `null` when it has none.
  final String? json;

  /// The binary parts by name; a result of bytes is the part `result`.
  final Map<String, Uint8List> parts;

  /// The message of an error reply (`{"message": "…"}`), or the JSON
  /// itself when it has no message.
  String get message {
    final json = this.json;
    if (json == null) {
      return 'no message';
    }
    try {
      if (jsonDecode(json) case {'message': final String message}) {
        return message;
      }
    } on FormatException {
      return json;
    }
    return json;
  }
}

/// The bytes of calls and replies as `docs/abi.md` lays them out: lengths
/// as little-endian `u32`, text as UTF-8.
abstract final class FfiMessages {
  /// The envelope of a call of [function] with [json] arguments (an
  /// object; `null` for none) and binary [parts].
  static Uint8List encodeCall(
    String function, {
    String? json,
    Map<String, Uint8List> parts = const {},
  }) {
    final name = utf8.encode(function);
    final arguments = json == null ? Uint8List(0) : utf8.encode(json);
    final names = {for (final name in parts.keys) name: utf8.encode(name)};
    var length = 4 + name.length + 4 + arguments.length + 4;
    for (final MapEntry(:key, :value) in parts.entries) {
      length += 4 + names[key]!.length + 4 + value.length;
    }
    final bytes = Uint8List(length);
    final words = ByteData.sublistView(bytes);
    var offset = 0;
    void chunk(List<int> data) {
      words.setUint32(offset, data.length, Endian.little);
      bytes.setRange(offset + 4, offset + 4 + data.length, data);
      offset += 4 + data.length;
    }

    chunk(name);
    chunk(arguments);
    words.setUint32(offset, parts.length, Endian.little);
    offset += 4;
    for (final MapEntry(:key, :value) in parts.entries) {
      chunk(names[key]!);
      chunk(value);
    }
    return bytes;
  }

  /// Reads a reply, whose first four bytes are its whole length. Throws a
  /// [FormatException] for bytes that are no reply.
  static FfiReply decodeReply(Uint8List bytes) {
    final words = ByteData.sublistView(bytes);
    var offset = 0;
    int word() {
      if (offset + 4 > bytes.length) {
        throw const FormatException('the reply ends inside a length');
      }
      final value = words.getUint32(offset, Endian.little);
      offset += 4;
      return value;
    }

    Uint8List chunk() {
      final length = word();
      if (offset + length > bytes.length) {
        throw const FormatException('the reply ends inside a value');
      }
      final value = Uint8List.sublistView(bytes, offset, offset + length);
      offset += length;
      return value;
    }

    final length = word();
    if (length != bytes.length) {
      throw FormatException(
        'the reply says it has $length bytes, not ${bytes.length}',
      );
    }
    if (offset >= bytes.length) {
      throw const FormatException('the reply has no status');
    }
    final status = FfiReplyStatus.of(bytes[offset]);
    if (status == null) {
      throw FormatException('the reply has the unknown status ${bytes[4]}');
    }
    offset += 1;
    final handle = word();
    final json = chunk();
    final count = word();
    final parts = <String, Uint8List>{};
    for (var index = 0; index < count; index++) {
      final name = utf8.decode(chunk());
      parts[name] = Uint8List.fromList(chunk());
    }
    if (offset != bytes.length) {
      throw const FormatException('the reply has bytes after its last part');
    }
    return FfiReply(
      status,
      handle: handle,
      json: json.isEmpty ? null : utf8.decode(json),
      parts: parts,
    );
  }
}
