@TestOn('vm')
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

// Runs the fixture to its end. Its path is resolved from the package, so
// the test runs from the workspace root too.
Future<ProcessResult> _run(List<String> arguments) async {
  final lib = await Isolate.resolvePackageUri(
    Uri.parse('package:spring_boot_starter_logging/'),
  );
  final fixture = lib!.resolve('../test/fixtures/async_console_app.dart');
  return await Process.run(Platform.resolvedExecutable, [
    'run',
    fixture.toFilePath(),
    ...arguments,
  ]).timeout(const Duration(seconds: 60));
}

void main() {
  const count = 3000;
  final expected = [
    for (var i = 0; i < count; i++) 'main line $i',
    'main last',
  ];

  test('the log isolate writes the console in the order of the records, '
      '%t naming the isolate that logged, and the end of main does not cut '
      'the last lines', () async {
    final result = await _run(['$count']);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(LineSplitter.split(result.stdout as String), expected);
  });

  test('logging.console.target=stderr: the log isolate writes standard '
      'error', () async {
    final result = await _run(['$count', 'stderr']);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(result.stdout, isEmpty);
    expect(LineSplitter.split(result.stderr as String), expected);
  });
}
