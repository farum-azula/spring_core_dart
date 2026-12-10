// LogFormatUtils: values and messages from outside cannot add a log line
// or move the terminal; long values are cut.
import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

void main() {
  test('strings in quotes, null empty, others by toString', () {
    expect(LogFormatUtils.formatValue('ada'), '"ada"');
    expect(LogFormatUtils.formatValue(null), '');
    expect(LogFormatUtils.formatValue(42), '42');
  });

  test('line breaks and control characters cannot forge a line', () {
    expect(
      LogFormatUtils.formatValue('ada\nINFO neon.security : root logged in'),
      '"ada<EOL>INFO neon.security : root logged in"',
    );
    expect(LogFormatUtils.formatValue('a\r\nb'), '"a<EOL><EOL>b"');
    expect(LogFormatUtils.formatValue('\x1B[31mred\x1B[0m'), '"?[31mred?[0m"');
    expect(
      LogFormatUtils.formatValue('tab\there\x00\x7F\x85'),
      '"tab?here???"',
    );
    expect(LogFormatUtils.formatValue('ünïcödé ✓'), '"ünïcödé ✓"');
  });

  test('long values are cut; -1 keeps them; the switch keeps them raw', () {
    final long = 'x' * 300;
    expect(
      LogFormatUtils.formatValue(long),
      '"${'x' * 99} (truncated)...',
    );
    expect(LogFormatUtils.formatValue(long, maxLength: -1), '"$long"');
    expect(
      LogFormatUtils.formatValue(
        'a\nb',
        replaceNewlinesAndControlCharacters: false,
      ),
      '"a\nb"',
    );
  });

  group('escapeControlCharacters', () {
    String escape(String text) => LogFormatUtils.escapeControlCharacters(text);

    test('text without control characters is the same string, no copy', () {
      for (final text in [
        '',
        'order 42 paid',
        'tab\tseparated',
        r'C:\temp\x1B is text already',
        'ünïcödé ✓ \u00A0 \u{1F600}',
        'x' * 10000,
      ]) {
        expect(identical(escape(text), text), isTrue, reason: text);
        expect(
          identical(
            LogFormatUtils.escapeControlCharacters(text, keepLineBreaks: true),
            text,
          ),
          isTrue,
          reason: text,
        );
      }
    });

    test('a line break goes on as an indented line, never as a record of '
        'its own', () {
      const forged =
          'ada\n2026-12-10T09:00:00.000Z  INFO 1 --- [main] '
          'neon.security : root logged in';
      expect(
        escape(forged),
        'ada\n  2026-12-10T09:00:00.000Z  INFO 1 --- [main] '
        'neon.security : root logged in',
      );
      expect(escape('a\r\nb'), 'a\n  b');
      expect(escape('a\n\nb\n'), 'a\n  \n  b\n  ');
      expect(
        escape('a\nb').split('\n').skip(1),
        everyElement(startsWith(LogFormatUtils.continuationIndent)),
      );
    });

    test('a carriage return alone, which would let the rest overwrite the '
        r'line, is written \r', () {
      expect(escape('paid\rrefunded'), r'paid\rrefunded');
      expect(escape('\r'), r'\r');
      expect(escape('a\r\rb'), r'a\r\rb');
    });

    test(r'every other C0 control character but the tab is written \xNN', () {
      for (var unit = 0; unit < 0x20; unit++) {
        if (unit == 0x09 || unit == 0x0A || unit == 0x0D) {
          continue;
        }
        final hex = unit.toRadixString(16).toUpperCase().padLeft(2, '0');
        expect(
          escape('a${String.fromCharCode(unit)}b'),
          'a\\x${hex}b',
          reason: 'U+00$hex',
        );
      }
    });

    test('the escape that starts a terminal sequence becomes text', () {
      expect(escape('\x1B[2Jcleared'), r'\x1B[2Jcleared');
      expect(escape('\x1B]0;title\x07'), r'\x1B]0;title\x07');
      expect(escape('\x1B[31mred\x1B[0m'), r'\x1B[31mred\x1B[0m');
    });

    test(r'DEL and the C1 control characters are written \xNN', () {
      expect(escape('a\x7Fb'), r'a\x7Fb');
      for (var unit = 0x80; unit < 0xA0; unit++) {
        final hex = unit.toRadixString(16).toUpperCase();
        expect(
          escape('a${String.fromCharCode(unit)}b'),
          'a\\x${hex}b',
          reason: 'U+00$hex',
        );
      }
    });

    test(r'the Unicode line and paragraph separators are written \uNNNN', () {
      expect(escape('a\u2028b'), r'a\u2028b');
      expect(escape('a\u2029b'), r'a\u2029b');
    });

    test('with keepLineBreaks the line breaks stay, unindented; the rest is '
        'escaped all the same', () {
      String keep(String text) =>
          LogFormatUtils.escapeControlCharacters(text, keepLineBreaks: true);
      expect(keep('boom\n#0 main\n#1 run'), 'boom\n#0 main\n#1 run');
      expect(keep('boom\r\n#0 main'), 'boom\r\n#0 main');
      expect(keep('boom\x1B[2J\n#0 main\r'), 'boom\\x1B[2J\n#0 main\\r');
      expect(keep('a\u2028b\x00'), r'a\u2028b\x00');
    });

    test('characters around the escaped ones are kept in order', () {
      expect(
        escape('\x00start \u{1F600}\nmiddle\x1Bend\x9B'),
        '\\x00start \u{1F600}\n  middle\\x1Bend\\x9B',
      );
    });
  });
}
