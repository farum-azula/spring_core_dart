import 'package:spring_core_dart/src/context/message/message_format.dart';
import 'package:spring_core_dart/src/core/convert/duration_style.dart';
import 'package:spring_core_dart/src/core/convert/lenient_enum.dart';
import 'package:spring_core_dart/src/json/date_format.dart';

/// The conversions the generated mappers call where a value changes type
/// and Dart has no one call for it, with the rules of the
/// `DefaultConversionService` (`'yes'` is `true`, `0x1F` is 31, `'PT5M'`
/// and `'5m'` are five minutes, an enum's name matches loosely).
///
/// The generated code calls them directly: no lookup, no reflection. An
/// application calls the mapper, not these.
///
/// ```dart
/// // Generated for `int quantity` from `String quantity`:
/// quantity: MappingConversions.parseInt(form.quantity),
/// ```
///
/// Spring (Java): the conversions MapStruct writes inline into a mapper
/// (`Integer.parseInt`, `Enum.valueOf`), which has no class of its own.
abstract final class MappingConversions {
  /// The `int` of [text] as the conversion service reads it: trimmed, with
  /// a sign, decimal or hexadecimal (`0x1F`, `#1F`).
  static int parseInt(String text) {
    final lower = text.trim().toLowerCase();
    final negative = lower.startsWith('-');
    final digits = negative || lower.startsWith('+')
        ? lower.substring(1)
        : lower;
    final hex = digits.startsWith('0x')
        ? digits.substring(2)
        : digits.startsWith('#')
        ? digits.substring(1)
        : null;
    final value = hex != null ? int.parse(hex, radix: 16) : int.parse(digits);
    return negative ? -value : value;
  }

  /// The `bool` of [text]: `true`, `on`, `yes`, `1` and `false`, `off`,
  /// `no`, `0`, in any case; anything else throws an [ArgumentError].
  static bool parseBool(String text) => switch (text.trim().toLowerCase()) {
    'true' || 'on' || 'yes' || '1' => true,
    'false' || 'off' || 'no' || '0' => false,
    _ => throw ArgumentError.value(text, 'text', 'Invalid boolean value'),
  };

  /// The `Duration` of [text]: ISO-8601 (`PT5M`), simple (`5m`, `10s`) or
  /// a number of milliseconds.
  static Duration parseDuration(String text) => DurationStyle.parse(text);

  /// [value] as ISO-8601 text (`PT5M`).
  static String formatDuration(Duration value) =>
      DurationStyle.formatIso(value);

  /// The value of [values] that [text] names: the exact name, else the name
  /// compared without case and separators (`PAID`, `paid`, `pa-id`).
  /// Throws an [ArgumentError] when none matches.
  static E parseEnum<E extends Enum>(List<E> values, String text) =>
      findLenientEnum(values, text.trim()) ??
      (throw ArgumentError.value(text, 'text', 'No enum constant of $E'));

  /// [value] as an `int`, failing on a value an `int` cannot hold.
  static int bigIntToInt(BigInt value) => value.isValidInt
      ? value.toInt()
      : throw ArgumentError.value(value, 'value', 'Overflow for int');

  /// The `ArgumentError` of a `MappingConstants.throwException` value
  /// mapping: [value] has no value in [target].
  static Never unmappedValue(Object? value, String target) =>
      throw ArgumentError.value(value, 'value', 'Unexpected value for $target');
}

/// A `dateFormat` of a mapper, compiled once by the generated mapper and
/// used at each call: text in the pattern from a `DateTime`, and back.
///
/// The letters are those of Java's `DateTimeFormatter` the JSON mapper's
/// `@JsonFormat` supports (`yyyy-MM-dd HH:mm:ss.SSS XXX`). A date is written
/// in its own time zone (local or UTC); text without an offset is read as
/// UTC.
///
/// ```dart
/// final format = MappingDateFormat('dd.MM.yyyy');
/// format.format(DateTime.utc(2026, 12, 1)); // 01.12.2026
/// format.parse('01.12.2026'); // 2026-12-01 00:00:00.000Z
/// ```
///
/// Spring (Java): the `java.time.format.DateTimeFormatter` a MapStruct
/// mapping's `dateFormat` compiles into.
final class MappingDateFormat {
  /// Compiles [pattern]; throws an [ArgumentError] for a letter it does
  /// not support.
  MappingDateFormat(String pattern) : _pattern = DatePattern(pattern);

  final DatePattern _pattern;

  /// [value] in the pattern, in its own time zone.
  String format(DateTime value) => _pattern.format(
    value,
    value.isUtc ? Duration.zero : value.timeZoneOffset,
  );

  /// The `DateTime` (UTC) [text] holds in the pattern; throws a
  /// [FormatException] when it does not match.
  DateTime parse(String text) => _pattern.parse(text.trim(), Duration.zero);
}

/// A `numberFormat` of a mapper, compiled once by the generated mapper and
/// used at each call: text in the pattern from a number, and back.
///
/// The pattern is Java's `DecimalFormat` (`#,##0.00`, `0.#%`, a negative
/// subpattern after `;`), with half-even rounding and US symbols.
///
/// ```dart
/// final format = MappingNumberFormat('#,##0.00');
/// format.format(1234.5); // 1,234.50
/// format.parse('1,234.50'); // 1234.5
/// ```
///
/// Spring (Java): the `java.text.DecimalFormat` a MapStruct mapping's
/// `numberFormat` compiles into.
final class MappingNumberFormat {
  /// Compiles [pattern]; throws a [FormatException] for an invalid one.
  MappingNumberFormat(String pattern) : _pattern = DecimalPattern(pattern);

  final DecimalPattern _pattern;

  /// [value] in the pattern.
  String format(num value) => _pattern.format(value);

  /// The number [text] holds in the pattern; throws a [FormatException]
  /// when it does not match.
  num parse(String text) => _pattern.parse(text);
}
