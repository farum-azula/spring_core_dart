// tool/coverage.dart leaves the generated code out of the total: CI's
// coverage gate measures the code written by hand. With --min-coverage it
// is the gate itself: below the minimum, or with no line at all, it fails.
import 'package:test/test.dart';

import '../coverage.dart';

void main() {
  const handWritten =
      'SF:/repo/spring_core_dart/lib/src/books/book.dart\n'
      'DA:1,1\nLF:1\nLH:1\nend_of_record\n';
  const generated =
      'SF:/repo/spring_core_dart/lib/spring_gen/src/books.spring.dart\n'
      'DA:1,0\nLF:1\nLH:0\nend_of_record\n';
  const generatedFile =
      'SF:/repo/example/books/lib/main.spring.dart\n'
      'DA:1,0\nLF:1\nLH:0\nend_of_record\n';

  test('the records of generated files are dropped, the rest kept', () {
    expect(
      withoutGenerated('$handWritten$generated$generatedFile'),
      handWritten,
    );
  });

  test('a Windows path is read with its backslashes', () {
    const windows =
        r'SF:C:\repo\spring_core_dart\lib\spring_gen\books.spring.dart'
        '\nDA:1,0\nLF:1\nLH:0\nend_of_record\n';
    expect(withoutGenerated('$handWritten$windows'), handWritten);
  });

  test('nothing is lost from a file of hand-written code only', () {
    expect(withoutGenerated(handWritten + handWritten), handWritten * 2);
  });

  group('--min-coverage', () {
    test('absent: no gate', () {
      expect(minCoverage([]), isNull);
    });

    test('a percentage, as two arguments or with =', () {
      expect(minCoverage(['--min-coverage', '88']), 88);
      expect(minCoverage(['--min-coverage=89.5']), 89.5);
      expect(minCoverage(['--min-coverage', '0']), 0);
      expect(minCoverage(['--min-coverage', '100']), 100);
    });

    test('a missing, non-numeric or out-of-range value is refused', () {
      for (final args in [
        ['--min-coverage'],
        ['--min-coverage', 'high'],
        ['--min-coverage='],
        ['--min-coverage', '-1'],
        ['--min-coverage', '100.5'],
        ['--min-coverage', 'NaN'],
      ]) {
        expect(
          () => minCoverage(args),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('percentage from 0 to 100'),
            ),
          ),
          reason: '$args',
        );
      }
    });

    test('another argument is refused', () {
      expect(
        () => minCoverage(['--min_coverage', '88']),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('Unknown argument: --min_coverage'),
          ),
        ),
      );
    });
  });

  group('the gate', () {
    String lcov(int found, int hit) =>
        'SF:/repo/a.dart\nLF:$found\nLH:$hit\nend_of_record\n'
        'SF:/repo/b.dart\nLF:0\nLH:0\nend_of_record\n';

    test('lines found and hit are summed over the records', () {
      expect(lineCounts(lcov(10, 9) + lcov(30, 20)), (found: 40, hit: 29));
    });

    test('at or above the minimum it passes', () {
      expect(coverageFailure(lcov(100, 88), 88), isNull);
      expect(coverageFailure(lcov(1000, 999), 88), isNull);
    });

    test('below the minimum it fails, naming both figures', () {
      // 87.99 %: not rounded up to the minimum.
      expect(
        coverageFailure(lcov(10000, 8799), 88),
        'Line coverage 87.99 % (8799 of 10000 lines) is below the minimum '
        'of 88 % (--min-coverage): add tests for the code that lost its '
        'coverage.',
      );
      expect(coverageFailure(lcov(3, 2), 66.67), contains('66.66 %'));
    });

    test('no line found fails, whatever the minimum', () {
      for (final empty in ['', lcov(0, 0), withoutGenerated(generated)]) {
        expect(
          coverageFailure(empty, 0),
          startsWith('No lines found in the coverage'),
        );
      }
    });
  });
}
