// Line coverage of the published Dart packages: coverage:test_with_coverage
// in each of them (without the integration and differential tests, which
// need servers, node or the Spring application), the lcov files merged into
// coverage/lcov.info for CI's coverage gate, and the total printed.
//
// The generated code (spring_gen/, *.spring.dart) is left out: it is the
// generator's output, tested by the generator's own tests, and a package
// with many generated classes would otherwise weigh on the total for code
// nobody writes by hand.
//
// With `--min-coverage <percent>` it is CI's coverage gate: it fails when
// the line coverage is below the percentage, or when no line was found.
//
//   dart pub global activate coverage
//   dart run tool/coverage.dart
//   dart run tool/coverage.dart --min-coverage 88
import 'dart:io';

import 'package_dirs.dart';
import 'test_all.dart' show discontinued, experimental, ownPipeline;
import 'version.dart' as family;

Future<void> main(List<String> args) async {
  final double? minimum;
  try {
    minimum = minCoverage(args);
  } on FormatException catch (error) {
    stderr
      ..writeln(error.message)
      ..writeln(
        'Usage: dart run tool/coverage.dart [--min-coverage <percent>]',
      );
    exit(64);
  }
  Directory.current = File.fromUri(Platform.script).parent.parent;
  final packages = [
    for (final package in family.family)
      if (!package.startsWith('spring_boot_starter_flutter') &&
          // Tested in a pipeline of its own (see ownPipeline),
          // discontinued or experimental.
          !ownPipeline.contains(package) &&
          !discontinued.contains(package) &&
          !experimental.contains(package))
        package,
  ];
  final merged = StringBuffer();
  for (final package in packages) {
    stdout.writeln('== $package');
    final process = await Process.start(
      Platform.resolvedExecutable,
      [
        'pub',
        'global',
        'run',
        'coverage:test_with_coverage',
        '--',
        '--exclude-tags',
        'integration || differential',
      ],
      workingDirectory: packageDir(package),
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      stderr.writeln('The tests of $package failed.');
      exit(1);
    }
    merged.write(
      withoutGenerated(
        File('${packageDir(package)}/coverage/lcov.info').readAsStringSync(),
      ),
    );
  }
  File('coverage/lcov.info')
    ..createSync(recursive: true)
    ..writeAsStringSync('$merged');
  final (:found, :hit) = lineCounts('$merged');
  if (found > 0) {
    stdout.writeln(
      'Line coverage: ${_percent(_coverage(hit, found))} % '
      '($hit of $found lines, coverage/lcov.info)',
    );
  }
  if (minimum != null) {
    final failure = coverageFailure('$merged', minimum);
    if (failure != null) {
      stderr.writeln(failure);
      exit(1);
    }
    stdout.writeln('At least the minimum of ${_percent(minimum)} %.');
  } else if (found == 0) {
    stdout.writeln('No lines found (coverage/lcov.info).');
  }
}

/// The minimum line coverage, in percent, that `--min-coverage <percent>`
/// (or `--min-coverage=<percent>`) in [args] asks for; `null` without it.
///
/// Throws a [FormatException] for a missing value, one that is not a
/// number from 0 to 100, or another argument.
double? minCoverage(List<String> args) {
  double? minimum;
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    final String? value;
    if (arg == '--min-coverage') {
      value = i + 1 < args.length ? args[++i] : null;
    } else if (arg.startsWith('--min-coverage=')) {
      value = arg.substring('--min-coverage='.length);
    } else {
      throw FormatException('Unknown argument: $arg');
    }
    final percent = value == null ? null : double.tryParse(value);
    if (percent == null || percent.isNaN || percent < 0 || percent > 100) {
      throw FormatException(
        '--min-coverage takes a percentage from 0 to 100, '
        'not ${value == null ? 'nothing' : "'$value'"}',
      );
    }
    minimum = percent;
  }
  return minimum;
}

/// The lines found (`LF:`) and hit (`LH:`) in [lcov], an lcov file's text.
({int found, int hit}) lineCounts(String lcov) {
  var found = 0;
  var hit = 0;
  for (final line in lcov.split('\n')) {
    if (line.startsWith('LF:')) found += int.parse(line.substring(3).trim());
    if (line.startsWith('LH:')) hit += int.parse(line.substring(3).trim());
  }
  return (found: found, hit: hit);
}

/// Why the line coverage of [lcov] fails the gate of [minimum] percent:
/// below it, or no line found at all; `null` when it passes.
String? coverageFailure(String lcov, double minimum) {
  final (:found, :hit) = lineCounts(lcov);
  if (found == 0) {
    return 'No lines found in the coverage (coverage/lcov.info): the tests '
        'ran no code of the packages, or every file was left out as '
        'generated. The gate of ${_percent(minimum)} % cannot pass.';
  }
  if (hit * 100 / found < minimum) {
    return 'Line coverage ${_percent(_coverage(hit, found))} % ($hit of '
        '$found lines) is '
        'below the minimum of ${_percent(minimum)} % (--min-coverage): '
        'add tests for the code that lost its coverage.';
  }
  return null;
}

// [value] with two decimals, without them when it is whole.
String _percent(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

// The percentage of [hit] in [found], cut to two decimals: never rounded
// up to a minimum it is below.
double _coverage(int hit, int found) => (hit * 10000 ~/ found) / 100;

/// The records of [lcov] (an lcov file's text) without those of generated
/// files: a `SF:` path under a `spring_gen/` folder or ending in
/// `.spring.dart`.
String withoutGenerated(String lcov) {
  final kept = StringBuffer();
  for (final record in lcov.split('end_of_record\n')) {
    final source = RegExp(r'^SF:(.*)$', multiLine: true).firstMatch(record);
    if (source == null) {
      continue;
    }
    final path = source[1]!.replaceAll(r'\', '/');
    if (path.contains('/spring_gen/') || path.endsWith('.spring.dart')) {
      continue;
    }
    kept.write('${record.trimLeft()}end_of_record\n');
  }
  return '$kept';
}
