import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// The lines of the UTF-8 text in [bytes], without their ends (`\n` or
/// `\r\n`), decoded as they are asked for, [chunk] bytes at a time.
///
/// For a file of megabytes with a record per line, read with a pause now and
/// then: decoding it whole holds the thread for several frames where the app
/// has one thread for its work and its drawing, as on the web.
///
/// ```dart
/// final watch = Stopwatch()..start();
/// for (final line in utf8Lines(await resource.readAsBytes())) {
///   if (watch.elapsedMilliseconds > 4) {
///     await Future<void>.delayed(Duration.zero);
///     watch.reset();
///   }
///   add(jsonDecode(line));
/// }
/// ```
///
/// Spring has no counterpart; Java's is `BufferedReader.lines()`.
Iterable<String> utf8Lines(Uint8List bytes, {int chunk = 256 * 1024}) sync* {
  RangeError.checkValueInInterval(chunk, 4, 1 << 30, 'chunk');
  var rest = '';
  for (var start = 0; start < bytes.length;) {
    final end = _characterEnd(bytes, start, min(start + chunk, bytes.length));
    final lines = (rest + utf8.decode(Uint8List.sublistView(bytes, start, end)))
        .split('\n');
    for (final line in lines.take(lines.length - 1)) {
      yield _withoutReturn(line);
    }
    rest = lines.last;
    start = end;
  }
  if (rest.isNotEmpty) {
    yield _withoutReturn(rest);
  }
}

// Where the character that [end] cuts begins; [end] when it cuts none.
int _characterEnd(Uint8List bytes, int start, int end) {
  if (end == bytes.length) {
    return end;
  }
  var cut = end;
  while (cut > start && end - cut < 3 && bytes[cut] & 0xC0 == 0x80) {
    cut--;
  }
  return cut > start ? cut : end;
}

String _withoutReturn(String line) =>
    line.endsWith('\r') ? line.substring(0, line.length - 1) : line;
