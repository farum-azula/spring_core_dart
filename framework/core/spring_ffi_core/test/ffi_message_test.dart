import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_ffi_core/src/abi/ffi_message.dart';
import 'package:test/test.dart';

/// A reply laid out as docs/abi.md says.
Uint8List _reply(
  int status, {
  int handle = 0,
  String? json,
  Map<String, List<int>> parts = const {},
  List<int> trailing = const [],
}) {
  final body = BytesBuilder();
  void word(int value) => body.add(
    (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List(),
  );
  void chunk(List<int> data) {
    word(data.length);
    body.add(data);
  }

  body.addByte(status);
  word(handle);
  chunk(json == null ? const [] : utf8.encode(json));
  word(parts.length);
  for (final MapEntry(:key, :value) in parts.entries) {
    chunk(utf8.encode(key));
    chunk(value);
  }
  body.add(trailing);
  final content = body.takeBytes();
  final length = ByteData(4)..setUint32(0, content.length + 4, Endian.little);
  return Uint8List.fromList([...length.buffer.asUint8List(), ...content]);
}

void main() {
  group('a call', () {
    test('lays out the name, the JSON and the parts with their lengths', () {
      final bytes = FfiMessages.encodeCall(
        'blur-v2',
        json: '{"sigma":2}',
        parts: {
          'picture': Uint8List.fromList([9, 8]),
        },
      );
      final words = ByteData.sublistView(bytes);
      expect(words.getUint32(0, Endian.little), 7);
      expect(utf8.decode(bytes.sublist(4, 11)), 'blur-v2');
      expect(words.getUint32(11, Endian.little), 11);
      expect(utf8.decode(bytes.sublist(15, 26)), '{"sigma":2}');
      expect(words.getUint32(26, Endian.little), 1);
      expect(words.getUint32(30, Endian.little), 7);
      expect(utf8.decode(bytes.sublist(34, 41)), 'picture');
      expect(words.getUint32(41, Endian.little), 2);
      expect(bytes.sublist(45), [9, 8]);
    });

    test('without JSON has a JSON length of zero', () {
      final bytes = FfiMessages.encodeCall('фыв');
      final words = ByteData.sublistView(bytes);
      expect(words.getUint32(0, Endian.little), utf8.encode('фыв').length);
      expect(bytes.length, 4 + 6 + 4 + 4);
      expect(words.getUint32(10, Endian.little), 0);
      expect(words.getUint32(14, Endian.little), 0);
    });
  });

  group('a reply', () {
    test('gives its status, handle, JSON and parts', () {
      final reply = FfiMessages.decodeReply(
        _reply(
          3,
          handle: 7,
          json: '{"a":1}',
          parts: {
            'result': [1, 2, 3],
          },
        ),
      );
      expect(reply.status, FfiReplyStatus.item);
      expect(reply.handle, 7);
      expect(reply.json, '{"a":1}');
      expect(reply.parts['result'], [1, 2, 3]);
    });

    test('of an error gives its message', () {
      final reply = FfiMessages.decodeReply(
        _reply(1, json: '{"message":"division by zero"}'),
      );
      expect(reply.status, FfiReplyStatus.error);
      expect(reply.message, 'division by zero');
    });

    test('with no JSON has none', () {
      final reply = FfiMessages.decodeReply(_reply(0));
      expect(reply.json, isNull);
      expect(reply.parts, isEmpty);
    });

    test('that lies about its length, ends early, has an unknown status or '
        'bytes after its parts is refused', () {
      final good = _reply(0, json: '{}');
      final longer = Uint8List.fromList([...good, 0]);
      final cut = Uint8List.sublistView(good, 0, good.length - 1);
      final unknown = _reply(9);
      final trailing = _reply(0, trailing: [1, 2]);
      final inside = _reply(
        0,
        parts: {
          'x': [1],
        },
      );
      ByteData.sublistView(inside).setUint32(22, 99, Endian.little);
      for (final bytes in [longer, cut, unknown, trailing, inside]) {
        expect(
          () => FfiMessages.decodeReply(bytes),
          throwsFormatException,
          reason: '$bytes',
        );
      }
    });
  });

  test('a status of a byte no status has is null', () {
    expect(FfiReplyStatus.of(5), FfiReplyStatus.unknown);
    expect(FfiReplyStatus.of(6), isNull);
    expect(FfiReplyStatus.of(-1), isNull);
  });
}
