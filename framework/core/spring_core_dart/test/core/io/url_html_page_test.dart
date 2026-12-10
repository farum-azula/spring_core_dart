import 'dart:io';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

// The text of every HTML page of the test server: no failure message may
// contain it.
const _marker = 'sign-in-page-marker-4c1e';

// A page as a sign-in portal or a static host's index page gives it.
const _page =
    '<!DOCTYPE html>\n<html><head><title>Sign in</title></head>\n'
    '<body><p>$_marker</p>\nkey=value\n</body></html>\n';

// How the test server answers a path: 200 with [body] and [contentType]
// (no Content-Type header at all when `null`).
final class _Answer {
  const _Answer(this.body, this.contentType);

  final String body;
  final String? contentType;
}

void main() {
  late String base;
  late int port;
  final answers = <String, _Answer>{};

  setUp(() async {
    answers
      ..clear()
      ..['/app.properties'] = const _Answer('from.base=1', 'text/plain');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final answer = answers[request.uri.path];
      final response = request.response;
      if (answer == null) {
        response.statusCode = HttpStatus.notFound;
      } else {
        response.headers.removeAll(HttpHeaders.contentTypeHeader);
        if (answer.contentType case final type?) {
          response.headers.set(HttpHeaders.contentTypeHeader, type);
        }
        response.write(answer.body);
      }
      await response.close();
    });
    port = server.port;
    base = 'http://127.0.0.1:$port';
  });

  StandardEnvironment env(Map<String, Object?> props) =>
      StandardEnvironment(systemEnvironment: {})
        ..propertySources.addFirst(MapPropertySource('cli', props));

  Future<void> process(StandardEnvironment environment) =>
      ConfigDataEnvironment(
        environment,
        defaultLocations: const [],
      ).processAndApply();

  // What every refusal names: the status, the type, the size and what the
  // page usually is, never the page.
  List<Matcher> namesThePage(String contentType) => [
    contains('HTTP 200'),
    contains('Content-Type $contentType'),
    contains('${_page.length} bytes'),
    contains('sign-in portal'),
    contains('index page'),
    isNot(contains(_marker)),
  ];

  // A failed start naming [location] and the page.
  Matcher refusedConfig(
    String location, {
    String contentType = 'text/html; charset=utf-8',
  }) => throwsA(
    isA<ConfigDataLoadException>()
        .having((e) => e.location, 'location', location)
        .having(
          (e) => '$e',
          'message',
          allOf([contains(location), ...namesThePage(contentType)]),
        ),
  );

  // A failed read naming the URL [url] and the page.
  Matcher refusedRead(
    String url, {
    String contentType = 'text/html; charset=utf-8',
  }) => throwsA(
    isA<HttpException>().having(
      (e) => '$e',
      'message',
      allOf([contains('URL [$url]'), ...namesThePage(contentType)]),
    ),
  );

  group('PageInsteadOfFile', () {
    test('takes text/html and application/xhtml+xml, with parameters and in '
        'any case, for a page', () {
      for (final type in [
        'text/html',
        'text/html; charset=utf-8',
        ' TEXT/HTML ;charset=ISO-8859-1',
        'application/xhtml+xml',
        'Application/XHTML+XML; charset=utf-8',
      ]) {
        expect(PageInsteadOfFile.isPage(type), isTrue, reason: type);
      }
    });

    test('takes no type and the types of a file for no page', () {
      for (final type in [
        null,
        '',
        'text/plain',
        'text/plain; charset=utf-8',
        'application/yaml',
        'application/x-yaml',
        'text/yaml',
        'application/octet-stream',
        'text/htmlx',
      ]) {
        expect(PageInsteadOfFile.isPage(type), isFalse, reason: type);
        expect(
          PageInsteadOfFile.reason(status: 200, contentType: type, size: 1),
          isNull,
        );
      }
    });
  });

  group('spring.config.import refuses an HTML page', () {
    setUp(() {
      answers['/extra.properties'] = const _Answer(
        _page,
        'text/html; charset=utf-8',
      );
    });

    test('for a required import, applying nothing', () async {
      final environment = env({
        'spring.config.import': '$base/app.properties,$base/extra.properties',
      });
      await expectLater(
        process(environment),
        refusedConfig('$base/extra.properties'),
      );
      expect(environment.getProperty('key'), isNull);
      expect(environment.getProperty('from.base'), isNull);
    });

    test('for an optional import: a page is no missing file', () async {
      await expectLater(
        process(
          env({
            'spring.config.import':
                '$base/app.properties,optional:$base/extra.properties',
          }),
        ),
        refusedConfig('$base/extra.properties'),
      );
    });

    test('for a profile variant', () async {
      answers['/app-prod.properties'] = const _Answer(
        _page,
        'text/html; charset=utf-8',
      );
      final environment = env({
        'spring.profiles.active': 'prod',
        'spring.config.import': 'optional:$base/app.properties',
      });
      await expectLater(
        process(environment),
        refusedConfig('$base/app-prod.properties'),
      );
      expect(environment.getProperty('from.base'), isNull);
    });

    test('with spring.config.on-not-found=ignore', () async {
      await expectLater(
        process(
          env({
            'spring.config.on-not-found': 'ignore',
            'spring.config.import': '$base/extra.properties',
          }),
        ),
        refusedConfig('$base/extra.properties'),
      );
    });

    test('for a YAML file served as application/xhtml+xml', () async {
      answers['/app.yaml'] = const _Answer(_page, 'application/xhtml+xml');
      await expectLater(
        process(env({'spring.config.import': '$base/app.yaml'})),
        refusedConfig('$base/app.yaml', contentType: 'application/xhtml+xml'),
      );
    });

    test('naming the URL with its password masked', () async {
      final location = 'http://ada:s3cret@127.0.0.1:$port/extra.properties';
      await expectLater(
        process(env({'spring.config.import': location})),
        throwsA(
          isA<ConfigDataLoadException>()
              .having(
                (e) => e.location,
                'location',
                'http://ada:******@127.0.0.1:$port/extra.properties',
              )
              .having(
                (e) => '$e',
                'message',
                allOf(isNot(contains('s3cret')), isNot(contains(_marker))),
              ),
        ),
      );
    });
  });

  group('a file served with the type of a file loads as before', () {
    for (final type in [
      null,
      'text/plain; charset=utf-8',
      'application/yaml',
      'application/x-yaml',
      'application/octet-stream',
    ]) {
      test('.properties and .yaml with ${type ?? 'no Content-Type'}', () async {
        answers
          ..['/a.properties'] = _Answer('from.properties=1', type)
          ..['/b.yaml'] = _Answer('from:\n  yaml: 2\n', type);
        final environment = env({
          'spring.config.import': '$base/a.properties,$base/b.yaml',
        });
        await process(environment);
        expect(environment.getProperty('from.properties'), '1');
        expect(environment.getProperty('from.yaml'), '2');
      });
    }
  });

  group('@PropertySource refuses an HTML page', () {
    setUp(() {
      answers['/page.properties'] = const _Answer(
        _page,
        'text/html; charset=utf-8',
      );
    });

    AnnotationConfigApplicationContext context({
      required bool ignoreResourceNotFound,
    }) => AnnotationConfigApplicationContext([
      BeanModule(
        'm',
        const [],
        propertySources: [
          PropertySourceDeclaration([
            '$base/app.properties',
            '$base/page.properties',
          ], ignoreResourceNotFound: ignoreResourceNotFound),
        ],
      ),
    ], environment: StandardEnvironment(systemEnvironment: {}));

    for (final ignoreResourceNotFound in [false, true]) {
      test('with ignoreResourceNotFound: $ignoreResourceNotFound', () async {
        final refused = context(ignoreResourceNotFound: ignoreResourceNotFound);
        await expectLater(
          refused.refreshAsync(),
          refusedRead('$base/page.properties'),
        );
        expect(refused.environment.getProperty('key'), isNull);
      });
    }

    test('and loads a file served as text/plain', () async {
      answers['/page.properties'] = const _Answer('from.page=1', 'text/plain');
      final loaded = context(ignoreResourceNotFound: false);
      await loaded.refreshAsync();
      expect(loaded.environment.getProperty('from.base'), '1');
      expect(loaded.environment.getProperty('from.page'), '1');
      loaded.close();
    });
  });

  group('UrlResource', () {
    test('readAsPropertyFile refuses a page, naming the URL with its '
        'password masked', () async {
      answers['/page.properties'] = const _Answer(_page, 'text/html');
      await expectLater(
        UrlResource(Uri.parse('$base/page.properties')).readAsPropertyFile(),
        refusedRead('$base/page.properties', contentType: 'text/html'),
      );
      await expectLater(
        UrlResource(
          Uri.parse('http://ada:s3cret@127.0.0.1:$port/page.properties'),
        ).readAsPropertyFile(),
        throwsA(
          isA<HttpException>().having(
            (e) => '$e',
            'message',
            allOf(
              contains('http://ada:******@127.0.0.1:$port/page.properties'),
              isNot(contains('s3cret')),
            ),
          ),
        ),
      );
    });

    test('readAsBytes still reads a page, which is no property file', () async {
      answers['/index.html'] = const _Answer(_page, 'text/html');
      final resource = UrlResource(Uri.parse('$base/index.html'));
      expect(await resource.readAsString(), _page);
    });
  });

  test('a message bundle of a URL basename refuses a page', () async {
    answers['/messages.properties'] = const _Answer(_page, 'text/html');
    final source = ReloadableResourceBundleMessageSource(
      basenames: ['$base/messages'],
      fallbackToSystemLocale: false,
    );
    await expectLater(
      source.preload(const []),
      refusedRead('$base/messages.properties', contentType: 'text/html'),
    );
  });
}
