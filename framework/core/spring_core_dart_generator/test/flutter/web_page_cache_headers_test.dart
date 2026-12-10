// web/_headers from spring.web.resources.cache.cachecontrol.*: the
// Cache-Control value built as Spring builds it, the rules of the assets,
// and the page loader's builder writing them into the app's file, inside
// its own rules where it has them, replacing and removing them as the keys
// change.
@Timeout(Duration(minutes: 2))
library;

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart/core.dart'
    show MapPropertySource, StandardEnvironment;
import 'package:spring_core_dart_generator/src/flutter/web_cache_headers.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers_file.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader_builder.dart';
import 'package:test/test.dart';

// The Cache-Control value of [keys] (below the prefix) and the problems.
({String? value, List<String> problems}) _value(Map<String, Object> keys) {
  final environment = StandardEnvironment()
    ..propertySources.addFirst(
      MapPropertySource('test', {
        for (final MapEntry(:key, :value) in keys.entries)
          '${WebCacheHeaders.prefix}.$key': value,
      }),
    );
  final problems = <String>[];
  final value = WebCacheHeaders.cacheControl(
    environment,
    problem: problems.add,
  );
  return (value: value, problems: problems);
}

final class _Files implements WebPageFiles {
  _Files(this.files);

  final Map<String, String> files;

  @override
  Future<String?> read(
    BuildStep buildStep,
    String package,
    String path,
  ) async => files[path];

  @override
  Future<void> write(
    BuildStep buildStep,
    String package,
    String path,
    String content,
  ) async => files[path] = content;

  @override
  Future<void> delete(
    BuildStep buildStep,
    String package,
    String path,
  ) async => files.remove(path);
}

Future<List<String>> _build(_Files files, String yaml, {String? web}) async {
  final logs = <String>[];
  await testBuilder(
    WebPageLoaderBuilder(files: files),
    {
      'app|pubspec.yaml':
          'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n',
      'app|lib/app.dart': 'void main() {}',
      'app|lib/resources/application.yaml': yaml,
      'app|lib/resources/application-web.properties': ?web,
    },
    rootPackage: 'app',
    onLog: (record) => logs.add('${record.level.name}: ${record.message}'),
  );
  return logs;
}

const _page = '<html>\n<head>\n</head>\n<body>\n</body>\n</html>\n';

const _cacheYaml = '''
spring.web.resources.cache.cachecontrol:
  max-age: 30d
  cache-public: true
''';

// The app's own rules: /* with a header of its own.
const _app = "# The app's own rules.\n/*\n  X-Frame-Options: DENY\n";

// [_app] with the cache rules of [value].
String _written(String value) => WebHeadersFile.apply(
  _app,
  WebCacheHeaders.rules(value),
  problem: (message) => fail(message),
)!;

void main() {
  group('the Cache-Control value', () {
    test("built from the keys in the order of Spring's CacheControl", () {
      expect(
        _value({'max-age': '30d', 'cache-public': true}).value,
        'max-age=2592000, public',
      );
      expect(
        _value({
          'stale-while-revalidate': '1m',
          'proxy-revalidate': 'true',
          's-max-age': '1h',
          'cache-private': 'true',
          'no-transform': 'true',
          'stale-if-error': '1d',
          'must-revalidate': 'true',
          'max-age': '10m',
        }).value,
        'max-age=600, must-revalidate, no-transform, private, '
        'proxy-revalidate, s-maxage=3600, stale-if-error=86400, '
        'stale-while-revalidate=60',
      );
    });

    test('no-store wins over no-cache and max-age, no-cache over max-age', () {
      expect(
        _value({'no-store': true, 'no-cache': true, 'max-age': '1d'}).value,
        'no-store',
      );
      expect(
        _value({'no-cache': 'true', 'max-age': '1d', 'cache-public': true})
            .value,
        'no-cache, public',
      );
    });

    test('durations are seconds in the header, a plain number is seconds', () {
      expect(_value({'max-age': '3600'}).value, 'max-age=3600');
      expect(_value({'max-age': 3600}).value, 'max-age=3600');
      expect(_value({'max-age': '2h'}).value, 'max-age=7200');
      expect(_value({'max-age': 'PT1H30M'}).value, 'max-age=5400');
      expect(_value({'max-age': '1500ms'}).value, 'max-age=1');
      expect(_value({'s-max-age': '7d'}).value, 's-maxage=604800');
      expect(
        _value({'stale-while-revalidate': '90'}).value,
        'stale-while-revalidate=90',
      );
    });

    test('none set, or only false, makes no value', () {
      expect(_value({}).value, isNull);
      expect(
        _value({'no-cache': false, 'cache-public': 'false'}).value,
        isNull,
      );
    });

    test('a value it cannot read is a problem and counts as not set', () {
      final (:value, :problems) = _value({
        'max-age': '30 days',
        'cache-public': 'maybe',
        'no-transform': true,
      });
      expect(value, 'no-transform');
      const prefix = WebCacheHeaders.prefix;
      expect(problems, [
        '$prefix.max-age is a duration (30d, 3600, PT1H), not 30 days.',
        '$prefix.cache-public is true or false, not maybe.',
      ]);
    });
  });

  test('the rules: everything no-cache, the assets the value, the assets '
      'that change with every build no-cache again, the most general '
      'first', () {
    final rules = WebCacheHeaders.rules('max-age=2592000, public');
    expect(
      [for (final rule in rules) rule.path],
      [
        '/*',
        '/assets/*',
        ...WebCacheHeaders.changingAssets,
      ],
    );
    expect(
      [for (final rule in rules) rule.level],
      [
        0,
        1,
        for (final _ in WebCacheHeaders.changingAssets) 2,
      ],
    );
    for (final rule in rules) {
      expect(
        [for (final line in rule.lines) line.text],
        [
          '! Cache-Control',
          if (rule.path == '/assets/*')
            'Cache-Control: max-age=2592000, public'
          else
            'Cache-Control: no-cache',
        ],
      );
      expect(
        {for (final line in rule.lines) line.source},
        {
          WebCacheHeaders.source,
        },
      );
    }
  });

  group('the page loader builder', () {
    test('writes web/_headers from the keys, creating it', () async {
      final files = _Files({'web/index.html': _page});
      await _build(files, _cacheYaml);
      expect(
        files.files[WebHeadersFile.path],
        WebHeadersFile.apply(
          null,
          WebCacheHeaders.rules('max-age=2592000, public'),
          problem: (message) => fail(message),
        ),
      );
    });

    test("writes /* into the app's own /*, replaces its lines as the keys "
        'change, and removes them, and the file they alone made, when the '
        'keys go', () async {
      final files = _Files({
        'web/index.html': _page,
        WebHeadersFile.path: _app,
      });
      await _build(files, _cacheYaml);
      final written = files.files[WebHeadersFile.path]!;
      expect(written, _written('max-age=2592000, public'));
      expect(written, startsWith('$_app  ${WebHeadersFile.start}\n'));
      expect(written.split('\n').where((line) => line == '/*'), hasLength(1));
      await _build(files, _cacheYaml);
      expect(files.files[WebHeadersFile.path], written, reason: 'again');
      await _build(files, '${WebCacheHeaders.prefix}.no-cache: true\n');
      expect(files.files[WebHeadersFile.path], _written('no-cache'));
      await _build(files, 'spring.flutter.app.title: App\n');
      expect(files.files[WebHeadersFile.path], _app);

      final alone = _Files({'web/index.html': _page});
      await _build(alone, _cacheYaml);
      await _build(alone, 'spring.flutter.app.title: App\n');
      expect(alone.files, isNot(contains(WebHeadersFile.path)));
    });

    test('replaces the block of 0.11, which wrote a second /*', () async {
      final files = _Files({
        'web/index.html': _page,
        WebHeadersFile.path:
            '$_app\n# spring:cache:start\n/*\n  ! Cache-Control\n'
            '  Cache-Control: no-cache\n# spring:cache:end\n',
      });
      await _build(files, _cacheYaml);
      expect(
        files.files[WebHeadersFile.path],
        _written('max-age=2592000, public'),
      );
    });

    test("the web profile's values count", () async {
      final files = _Files({'web/index.html': _page});
      await _build(
        files,
        _cacheYaml,
        web: '${WebCacheHeaders.prefix}.max-age=1h\n',
      );
      expect(
        files.files[WebHeadersFile.path],
        contains('  Cache-Control: max-age=3600, public\n'),
      );
    });

    test('a value it cannot read fails the build and leaves the file as it '
        'is', () async {
      final files = _Files({
        'web/index.html': _page,
        WebHeadersFile.path: _app,
      });
      final logs = await _build(
        files,
        '${WebCacheHeaders.prefix}.max-age: thirty days\n',
      );
      expect(files.files[WebHeadersFile.path], _app);
      expect(
        logs.where((log) => log.startsWith('SEVERE: ')).single,
        endsWith(
          '\nweb/_headers: ${WebCacheHeaders.prefix}.max-age is a duration '
          '(30d, 3600, PT1H), not thirty days.\n'
          'web/_headers is left as it is.',
        ),
      );
    });

    test("a header the app's /* sets itself fails the build and leaves the "
        'file as it is', () async {
      const app = '/*\n  Cache-Control: no-store\n';
      final files = _Files({'web/index.html': _page, WebHeadersFile.path: app});
      final logs = await _build(files, _cacheYaml);
      expect(files.files[WebHeadersFile.path], app);
      expect(
        logs.where((log) => log.startsWith('SEVERE: ')).single,
        endsWith(
          '\nweb/_headers: line 2 sets Cache-Control for /* itself, and the '
          'build writes it there from ${WebCacheHeaders.source}: keep one of '
          'them.\nweb/_headers is left as it is.',
        ),
      );
    });

    test('no keys and no file: no file', () async {
      final files = _Files({'web/index.html': _page});
      await _build(files, 'spring.flutter.app.title: App\n');
      expect(files.files, isNot(contains(WebHeadersFile.path)));
    });
  });
}
