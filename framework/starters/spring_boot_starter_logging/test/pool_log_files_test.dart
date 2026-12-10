@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';
import 'package:test/test.dart';

const log = SpringLog('neon.shop');

StandardEnvironment environment(Map<String, Object> properties) =>
    StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(MapPropertySource('test', properties));

const maxFileSize = 4096;

Map<String, Object> fileProperties(String path) => {
  'logging.file.name': path,
  'logging.pattern.file': '%m%n',
  'logging.console.enabled': 'false',
  'logging.file.rolling-policy.max-file-size': '${maxFileSize}B',
  'logging.file.rolling-policy.max-history': '1000',
};

// An isolate of a pool with logging.async.enabled off, as the web
// server's pool starts it: its IsolateInfo is set before the application
// configures the logging system there.
Future<void> poolIsolate((String path, int index, int count) start) async {
  final (path, index, count) = start;
  IsolateInfo.current = IsolateInfo(
    name: 'isolate-$index',
    index: index,
    primary: false,
  );
  final system = LoggingSystem.instance
    ..configure(environment(fileProperties(path)))
    ..install();
  for (var i = 0; i < count; i++) {
    log.info('isolate-$index $i ${'x' * 40}');
  }
  await system.flush();
  system.uninstall();
}

// A top-level function, so the closure Isolate.run sends holds only these
// values.
Future<void> runPoolIsolate(String path, int index, int count) => Isolate.run(
  () => poolIsolate((path, index, count)),
  debugName: 'isolate-$index',
);

void main() {
  final system = LoggingSystem.instance;
  late Directory directory;
  late SpringLogLevel savedLevel;

  setUp(() {
    savedLevel = SpringLog.level;
    directory = Directory.systemTemp.createTempSync('pool_log_files_test');
  });
  tearDown(() {
    system
      ..uninstall()
      ..consoleEnabled = true;
    IsolateInfo.current = const IsolateInfo();
    SpringLog.level = savedLevel;
    directory.deleteSync(recursive: true);
  });

  String fileOf(Map<String, Object> properties) {
    system.configure(environment(properties));
    final file = system.file;
    expect(file, isNotNull);
    return file!.path.substring(directory.path.length + 1);
  }

  test('the first isolate writes the configured file, and so does an '
      'application without a pool', () {
    expect(
      fileOf({'logging.file.name': '${directory.path}/shop.log'}),
      'shop.log',
    );
  });

  test('another isolate of a pool writes a file named after it, as its '
      'lines name it', () {
    IsolateInfo.current = const IsolateInfo(
      name: 'isolate-2',
      index: 2,
      primary: false,
    );
    expect(
      fileOf({'logging.file.name': '${directory.path}/shop.log'}),
      'shop-isolate-2.log',
    );
    expect(
      fileOf({'logging.file.path': directory.path}),
      'spring-isolate-2.log',
    );
    expect(
      fileOf({'logging.file.name': '${directory.path}/shop'}),
      'shop-isolate-2',
    );
    expect(
      fileOf({'logging.file.name': '${directory.path}/v1.2/shop'}),
      'v1.2/shop-isolate-2',
      reason: 'a dot of the directory is no extension',
    );
  });

  test('with logging.async.enabled off, each isolate of a pool rolls its own '
      'file over: no line lost, none in the file of another', () async {
    final path = '${directory.path}/shop.log';
    const isolates = 3;
    const count = 400;
    system
      ..configure(environment(fileProperties(path)))
      ..install();
    await Future.wait([
      for (var index = 1; index <= isolates; index++)
        runPoolIsolate(path, index, count),
    ]);
    for (var i = 0; i < count; i++) {
      log.info('main $i ${'x' * 40}');
    }
    await system.flush();
    system.uninstall();

    for (final name in [
      'main',
      for (var index = 1; index <= isolates; index++) 'isolate-$index',
    ]) {
      final current = name == 'main'
          ? path
          : '${directory.path}/shop-$name.log';
      // The oldest file is the highest number; the current one is last.
      final files = [
        for (final entity in directory.listSync())
          if (entity is File &&
              (entity.path == current || entity.path.startsWith('$current.')))
            entity,
      ];
      int age(File file) {
        final suffix = file.path.substring(current.length);
        return suffix.isEmpty ? 0 : int.parse(suffix.substring(1));
      }

      files.sort((a, b) => age(b).compareTo(age(a)));
      expect(files.length, greaterThan(1), reason: '$name rolled over');
      expect(
        files.map(age).toList(),
        [for (var n = files.length - 1; n >= 0; n--) n],
        reason: 'no archive of $name is missing or overwritten',
      );
      final lines = <String>[];
      for (final file in files) {
        expect(file.lengthSync(), lessThanOrEqualTo(maxFileSize));
        lines.addAll(file.readAsLinesSync());
      }
      expect(lines, [
        for (var i = 0; i < count; i++) '$name $i ${'x' * 40}',
      ], reason: 'the lines of $name, in order, and no other');
    }
  });
}
