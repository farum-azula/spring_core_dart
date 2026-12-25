import 'dart:convert';

import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

void main() {
  test('the lines are the same wherever a chunk ends', () {
    const text = 'one\r\nдва\n\n三つ 🍃 four\nlast';
    for (var chunk = 4; chunk < 40; chunk++) {
      expect(
        utf8Lines(utf8.encode(text), chunk: chunk),
        const LineSplitter().convert(text),
        reason: 'chunks of $chunk bytes',
      );
    }
  });

  test('an end of a line at the end of the file begins no other', () {
    expect(utf8Lines(utf8.encode('a\nb\n')), ['a', 'b']);
    expect(utf8Lines(utf8.encode('')), isEmpty);
  });

  test('a line is decoded only when it is asked for', () {
    final bytes = utf8.encode('fine\n${'x' * 64}\n');
    bytes[bytes.length - 2] = 0xFF;
    final lines = utf8Lines(bytes, chunk: 8).iterator;
    expect(lines.moveNext(), isTrue);
    expect(lines.current, 'fine');
    expect(lines.moveNext, throwsFormatException);
  });
}
