/// Formats values for log lines: what the framework writes about values
/// from outside (a path, a user name, a header) goes through it.
///
/// A value from a client can hold line breaks and terminal escapes: logged
/// as it is, `ada\nINFO ... root logged in` would add a forged line to the
/// log, and an escape code would change what a terminal shows. [formatValue]
/// replaces them, and cuts long values; [escapeControlCharacters] makes a
/// whole message safe to print, keeping its lines readable.
///
/// Spring (Java): `org.springframework.core.log.LogFormatUtils`.
abstract final class LogFormatUtils {
  /// [value] for a log line: a `String` in quotes, `null` as `null`,
  /// anything else by `toString()`; cut to [maxLength] characters
  /// (`-1`: no limit) followed by ` (truncated)...`; with
  /// [replaceNewlinesAndControlCharacters] (the default here), `\n` and
  /// `\r` as `<EOL>` and every other control character (`\p{Cc}`, escape
  /// codes included) as `?`, as Spring.
  ///
  /// Spring (Java): `LogFormatUtils.formatValue(value, maxLength,
  /// replaceNewlinesAndControlCharacters)`.
  static String formatValue(
    Object? value, {
    int maxLength = 100,
    bool replaceNewlinesAndControlCharacters = true,
  }) {
    if (value == null) {
      return '';
    }
    var text = value is String ? '"$value"' : value.toString();
    if (maxLength != -1 && text.length > maxLength) {
      text = '${text.substring(0, maxLength)} (truncated)...';
    }
    if (!replaceNewlinesAndControlCharacters) {
      return text;
    }
    final out = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x0A || rune == 0x0D) {
        out.write('<EOL>');
      } else if (rune < 0x20 || (rune >= 0x7F && rune < 0xA0)) {
        out.write('?');
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  /// What starts every line of a message after its first one in
  /// [escapeControlCharacters]: two spaces.
  static const continuationIndent = '  ';

  /// [text], a message as a log line prints it, with what could forge a
  /// record or drive the terminal made harmless:
  ///
  /// - a line break (`\n` or `\r\n`) is written as `\n` followed by
  ///   [continuationIndent], so the lines after the first read as the
  ///   rest of the record and never start one of their own (a record's
  ///   line starts with its time);
  /// - a carriage return alone, which would let the next characters
  ///   overwrite the line in a terminal, is written `\r`;
  /// - every other control character, C0 but the tab, DEL and C1, is
  ///   written as `\x` and its code (`\x1B` for the escape that starts a
  ///   terminal sequence, `\x00`, `\x7F`, `\x9B`), and the Unicode line
  ///   and paragraph separators as `\u2028` and `\u2029`;
  /// - the tab, a backslash and every other character stay as they are.
  ///
  /// With [keepLineBreaks] the line breaks stay as they are, unindented:
  /// an error and its stack trace, which the framework prints on lines of
  /// their own after the record. The rest is escaped all the same.
  ///
  /// Returns [text] itself, allocating nothing, when it holds none of
  /// these characters: one pass over its code units. The console and the
  /// file of spring_boot_starter_logging (`%m`, the fields of `%X`, the
  /// error of `%ex`) and `printLogHandler` write through it; output that
  /// encodes the record itself, such as a line of JSON, already escapes
  /// these characters and takes `SpringLogRecord.message` as it is.
  ///
  /// ```dart
  /// LogFormatUtils.escapeControlCharacters('ada\n2026-12-10 INFO root in');
  /// // 'ada\n  2026-12-10 INFO root in'
  /// LogFormatUtils.escapeControlCharacters('\x1B[2Jcleared');
  /// // r'\x1B[2Jcleared'
  /// ```
  ///
  /// Spring (Java): no counterpart; Logback prints messages as they are,
  /// and `%replace(%msg){'[\r\n]', ' '}` is the usual guard.
  static String escapeControlCharacters(
    String text, {
    bool keepLineBreaks = false,
  }) {
    final length = text.length;
    var i = 0;
    // Printable ASCII, the common case, four characters at a time.
    while (i + 3 < length &&
        _isPrintableAscii(text.codeUnitAt(i)) &&
        _isPrintableAscii(text.codeUnitAt(i + 1)) &&
        _isPrintableAscii(text.codeUnitAt(i + 2)) &&
        _isPrintableAscii(text.codeUnitAt(i + 3))) {
      i += 4;
    }
    for (; i < length; i++) {
      final unit = text.codeUnitAt(i);
      if (_isPrintableAscii(unit) || unit == 0x09) {
        continue;
      }
      if (unit < 0x20) {
        if (keepLineBreaks && _isLineBreak(text, i, unit)) {
          continue;
        }
        return _escape(text, i, keepLineBreaks);
      }
      if (unit < 0xA0 || unit == 0x2028 || unit == 0x2029) {
        return _escape(text, i, keepLineBreaks);
      }
    }
    return text;
  }

  // A space to a tilde, in one comparison.
  static bool _isPrintableAscii(int unit) =>
      ((unit - 0x20) & 0xFFFFFFFF) < 0x5F;

  // `\n`, or a `\r` that `\n` follows.
  static bool _isLineBreak(String text, int index, int unit) =>
      unit == 0x0A ||
      (unit == 0x0D &&
          index + 1 < text.length &&
          text.codeUnitAt(index + 1) == 0x0A);

  // [text] escaped from [from] on, the first character to escape.
  static String _escape(String text, int from, bool keepLineBreaks) {
    final out = StringBuffer(text.substring(0, from));
    var start = from;
    for (var i = from; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      final String replacement;
      var end = i + 1;
      if (unit == 0x0A || (unit == 0x0D && _isLineBreak(text, i, unit))) {
        if (keepLineBreaks) {
          continue;
        }
        replacement = '\n$continuationIndent';
        if (unit == 0x0D) {
          end++;
        }
      } else if (unit < 0x20 ? unit != 0x09 : _isOtherControl(unit)) {
        replacement = _visible(unit);
      } else {
        continue;
      }
      out
        ..write(text.substring(start, i))
        ..write(replacement);
      start = end;
      i = end - 1;
    }
    out.write(text.substring(start));
    return out.toString();
  }

  static bool _isOtherControl(int unit) =>
      (unit >= 0x7F && unit < 0xA0) || unit == 0x2028 || unit == 0x2029;

  static String _visible(int unit) => switch (unit) {
    0x0D => r'\r',
    0x2028 => r'\u2028',
    0x2029 => r'\u2029',
    _ => '\\x${unit.toRadixString(16).toUpperCase().padLeft(2, '0')}',
  };
}
