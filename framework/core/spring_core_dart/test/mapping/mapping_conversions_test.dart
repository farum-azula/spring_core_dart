// The conversions the generated mappers call: the ConversionService's
// rules (numbers, flags, durations, enums from text) and the date and
// number patterns of dateFormat and numberFormat.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

enum Mood { calm, veryHappy }

void main() {
  group('MappingConversions', () {
    test('parseInt reads signs, hexadecimal and spaces', () {
      expect(MappingConversions.parseInt(' 42 '), 42);
      expect(MappingConversions.parseInt('-0x1F'), -31);
      expect(MappingConversions.parseInt('#ff'), 255);
      expect(() => MappingConversions.parseInt('4x'), throwsFormatException);
    });

    test('parseBool reads the words of the ConversionService', () {
      for (final text in ['true', 'on', 'YES', '1']) {
        expect(MappingConversions.parseBool(text), isTrue);
      }
      for (final text in ['false', 'off', 'no', '0']) {
        expect(MappingConversions.parseBool(text), isFalse);
      }
      expect(() => MappingConversions.parseBool('maybe'), throwsArgumentError);
    });

    test('durations go both ways', () {
      expect(
        MappingConversions.parseDuration('90s'),
        const Duration(seconds: 90),
      );
      expect(
        MappingConversions.formatDuration(const Duration(minutes: 2)),
        'PT2M',
      );
    });

    test('parseEnum is lenient about case and separators', () {
      expect(MappingConversions.parseEnum(Mood.values, 'CALM'), Mood.calm);
      expect(
        MappingConversions.parseEnum(Mood.values, 'very-happy'),
        Mood.veryHappy,
      );
      expect(
        () => MappingConversions.parseEnum(Mood.values, 'sad'),
        throwsArgumentError,
      );
    });

    test('bigIntToInt refuses what an int cannot hold', () {
      expect(MappingConversions.bigIntToInt(BigInt.from(7)), 7);
      expect(
        () => MappingConversions.bigIntToInt(BigInt.parse('1' * 40)),
        throwsArgumentError,
      );
    });

    test('unmappedValue names the value and the target', () {
      expect(
        () => MappingConversions.unmappedValue('x', 'Mood'),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'Unexpected value for Mood',
          ),
        ),
      );
    });
  });

  group('MappingDateFormat', () {
    final format = MappingDateFormat('yyyy-MM-dd HH:mm');

    test('formats a date in its own zone', () {
      expect(format.format(DateTime.utc(2026, 3, 4, 5, 6)), '2026-03-04 05:06');
    });

    test('parses text without an offset as UTC', () {
      expect(format.parse('2026-03-04 05:06'), DateTime.utc(2026, 3, 4, 5, 6));
    });
  });

  group('MappingNumberFormat', () {
    test('formats with grouping and fraction digits', () {
      final format = MappingNumberFormat('#,##0.00');
      expect(format.format(1234.5), '1,234.50');
      expect(format.parse('1,234.50'), 1234.5);
    });

    test('a percent pattern divides when it parses', () {
      final format = MappingNumberFormat('0%');
      expect(format.format(0.25), '25%');
      expect(format.parse('25%'), 0.25);
    });

    test('a prefix, and text that is no number in the pattern', () {
      final format = MappingNumberFormat('EUR 0.0');
      expect(format.format(-3), '-EUR 3.0');
      expect(format.parse('-EUR 3.0'), -3);
      expect(() => format.parse('3 EUR'), throwsFormatException);
    });
  });
}
