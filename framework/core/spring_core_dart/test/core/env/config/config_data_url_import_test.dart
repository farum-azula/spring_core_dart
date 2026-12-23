import 'dart:io';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

// The body of every answer of the test server that is not a file: no
// failure message may contain it.
const _marker = 'answer-body-marker-7f3a';

// A URL whose server gives no answer: nothing listens on port 1.
const _refused = 'http://127.0.0.1:1';

// How the test server answers a path: [status] with [body] ([headStatus]
// to a HEAD request when given), or no answer at all for [_Answer.none]
// (the connection is closed before any header).
final class _Answer {
  const _Answer(this.status, {this.body = _marker, this.headStatus})
    : none = false;

  const _Answer.none() : status = 0, body = '', headStatus = null, none = true;

  final int status;
  final String body;
  final int? headStatus;
  final bool none;
}

void main() {
  late String base;
  final answers = <String, _Answer>{};
  final logged = <SpringLogRecord>[];
  late SpringLogHandler savedHandler;

  setUp(() async {
    answers
      ..clear()
      ..['/app.properties'] = const _Answer(200, body: 'from.base=1');
    logged.clear();
    savedHandler = SpringLog.handler;
    SpringLog.handler = logged.add;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final answer = answers[request.uri.path] ?? const _Answer(404);
      if (answer.none) {
        final socket = await request.response.detachSocket(
          writeHeaders: false,
        );
        socket.destroy();
        return;
      }
      request.response
        ..statusCode = request.method == 'HEAD'
            ? answer.headStatus ?? answer.status
            : answer.status
        ..write(answer.body);
      await request.response.close();
    });
    base = 'http://127.0.0.1:${server.port}';
  });
  tearDown(() => SpringLog.handler = savedHandler);

  StandardEnvironment env(Map<String, Object?> props) =>
      StandardEnvironment(systemEnvironment: {})
        ..propertySources.addFirst(MapPropertySource('cli', props));

  Future<void> process(StandardEnvironment environment) =>
      ConfigDataEnvironment(
        environment,
        defaultLocations: const [],
        loaders: const [PropertiesPropertySourceLoader()],
      ).processAndApply();

  // A failed start naming [location] and every one of [parts], never the
  // body of an answer.
  Matcher failsLoading(String location, List<String> parts) => throwsA(
    isA<ConfigDataLoadException>()
        .having((e) => e.location, 'location', location)
        .having(
          (e) => '$e',
          'message',
          allOf([
            contains(location),
            for (final part in parts) contains(part),
            isNot(contains(_marker)),
          ]),
        ),
  );

  Iterable<SpringLogRecord> warnings() =>
      logged.where((record) => record.level == SpringLogLevel.warning);

  group('an error status other than 404 and 410 fails the start', () {
    test('for a profile variant, naming the location and the status', () async {
      answers['/app-prod.properties'] = const _Answer(503);
      final environment = env({
        'spring.profiles.active': 'prod',
        'spring.config.import': '$base/app.properties',
      });
      await expectLater(
        process(environment),
        failsLoading('$base/app-prod.properties', ['HTTP 503']),
      );
      expect(environment.getProperty('from.base'), isNull);
    });

    test('for an optional import', () async {
      answers['/extra.properties'] = const _Answer(403);
      await expectLater(
        process(
          env({
            'spring.config.import':
                '$base/app.properties,optional:$base/extra.properties',
          }),
        ),
        failsLoading('$base/extra.properties', ['HTTP 403']),
      );
    });

    test('for a location of spring.config.on-not-found=ignore', () async {
      answers['/extra.properties'] = const _Answer(401);
      await expectLater(
        process(
          env({
            'spring.config.on-not-found': 'ignore',
            'spring.config.import': '$base/extra.properties',
          }),
        ),
        failsLoading('$base/extra.properties', ['HTTP 401']),
      );
    });

    test('when the server rejects HEAD and answers GET with it', () async {
      answers['/app.properties'] = const _Answer(503, headStatus: 405);
      await expectLater(
        process(env({'spring.config.import': '$base/app.properties'})),
        failsLoading('$base/app.properties', ['HTTP 503']),
      );
    });

    test('when HEAD is answered 200 and the read gets it', () async {
      answers['/app.properties'] = const _Answer(503, headStatus: 200);
      await expectLater(
        process(env({'spring.config.import': '$base/app.properties'})),
        failsLoading('$base/app.properties', ['HTTP 503']),
      );
    });
  });

  for (final status in [404, 410]) {
    group('a $status is a missing file', () {
      test('an optional import and a profile variant answered $status are '
          'skipped and the base file applies', () async {
        answers
          ..['/app-prod.properties'] = _Answer(status)
          ..['/extra.properties'] = _Answer(status);
        final environment = env({
          'spring.profiles.active': 'prod',
          'spring.config.import':
              '$base/app.properties,optional:$base/extra.properties',
        });
        await process(environment);
        expect(environment.getProperty('from.base'), '1');
        expect(warnings(), isEmpty);
      });

      test('a required import answered $status is not found', () async {
        answers['/app.properties'] = _Answer(status);
        await expectLater(
          process(env({'spring.config.import': '$base/app.properties'})),
          throwsA(
            isA<ConfigDataResourceNotFoundException>().having(
              (e) => '$e',
              'message',
              isNot(contains(_marker)),
            ),
          ),
        );
      });
    });
  }

  group('a server that gives no answer', () {
    test('fails a required import', () async {
      await expectLater(
        process(env({'spring.config.import': '$_refused/app.properties'})),
        failsLoading('$_refused/app.properties', [
          'the server gave no answer',
          "Only a location written with 'optional:' is skipped",
        ]),
      );
    });

    test('is skipped, with a warning, for an optional import', () async {
      final environment = env({
        'spring.config.import':
            '$base/app.properties,optional:$_refused/extra.properties',
      });
      await process(environment);
      expect(environment.getProperty('from.base'), '1');
      expect(
        warnings().map((record) => record.message),
        contains(
          allOf(
            contains('$_refused/extra.properties'),
            contains('the server gave no answer'),
          ),
        ),
      );
    });

    test('fails a profile variant of a required import', () async {
      answers['/app-prod.properties'] = const _Answer.none();
      final environment = env({
        'spring.profiles.active': 'prod',
        'spring.config.import': '$base/app.properties',
      });
      await expectLater(
        process(environment),
        failsLoading('$base/app-prod.properties', [
          'the server gave no answer',
          'A profile variant is skipped then only when its location',
          "written with 'optional:'",
        ]),
      );
      expect(environment.getProperty('from.base'), isNull);
    });

    test('is skipped for a profile variant of an optional import', () async {
      answers['/app-prod.properties'] = const _Answer.none();
      final environment = env({
        'spring.profiles.active': 'prod',
        'spring.config.import': 'optional:$base/app.properties',
      });
      await process(environment);
      expect(environment.getProperty('from.base'), '1');
      expect(
        warnings().map((record) => record.message),
        contains(contains('$base/app-prod.properties')),
      );
    });

    test('fails with spring.config.on-not-found=ignore', () async {
      await expectLater(
        process(
          env({
            'spring.config.on-not-found': 'ignore',
            'spring.config.import': '$_refused/app.properties',
          }),
        ),
        failsLoading('$_refused/app.properties', ['no answer']),
      );
    });

    for (final imports in [
      'optional:$_refused/extra.properties,$_refused/extra.properties',
      '$_refused/extra.properties,optional:$_refused/extra.properties',
    ]) {
      test('fails a required location that names the URL of an optional '
          'one too ($imports)', () async {
        await expectLater(
          process(env({'spring.config.import': imports})),
          failsLoading('$_refused/extra.properties', ['no answer']),
        );
      });
    }
  });

  group('the password and the secret query parameters of a URL are masked '
      'in every message and log line', () {
    const password = 's3cret-pass';
    const token = 't0ken-value';
    late String secretBase;
    late SpringLogLevel savedLevel;

    setUp(() {
      secretBase = base.replaceFirst('http://', 'http://ada:$password@');
      savedLevel = SpringLog.level;
      SpringLog.level = SpringLogLevel.trace;
    });
    tearDown(() => SpringLog.level = savedLevel);

    String plain(String path) => '$secretBase$path';

    String maskedPlain(String path) =>
        '${base.replaceFirst('http://', 'http://ada:******@')}$path';

    String url(String path) => '${plain(path)}?token=$token';

    String masked(String path) => '${maskedPlain(path)}?token=******';

    // A config import of [url]: an extension hint, as the query hides the
    // extension of its path.
    String imported(String path) => '${url(path)}[.properties]';

    final noSecret = allOf(
      isNot(contains(password)),
      isNot(contains(token)),
    );

    // Every log line, down to trace level, with its error, holds no secret.
    void expectNoSecretLogged() {
      for (final record in logged) {
        expect(record.message, noSecret);
        expect('${record.error}', noSecret);
      }
    }

    Matcher failsMasked(String path, List<String> parts) => throwsA(
      isA<ConfigDataLoadException>()
          .having((e) => e.location, 'location', masked(path))
          .having(
            (e) => '$e',
            'message',
            allOf([noSecret, for (final part in parts) contains(part)]),
          ),
    );

    test('an error status', () async {
      answers['/app.properties'] = const _Answer(503);
      await expectLater(
        process(env({'spring.config.import': imported('/app.properties')})),
        failsMasked('/app.properties', ['HTTP 503']),
      );
      expectNoSecretLogged();
    });

    test('an error status of the read, which names the URL too', () async {
      answers['/app.properties'] = const _Answer(503, headStatus: 200);
      await expectLater(
        process(env({'spring.config.import': imported('/app.properties')})),
        failsMasked('/app.properties', [
          'HTTP 503',
          'Cannot read URL [${masked('/app.properties')}]',
        ]),
      );
      expectNoSecretLogged();
    });

    test('a required import whose server gives no answer', () async {
      answers['/app.properties'] = const _Answer.none();
      await expectLater(
        process(env({'spring.config.import': imported('/app.properties')})),
        failsMasked('/app.properties', ['the server gave no answer']),
      );
      expectNoSecretLogged();
    });

    test('the warning of an optional import whose server gives no '
        'answer', () async {
      answers['/extra.properties'] = const _Answer.none();
      final environment = env({
        'spring.config.import':
            '$base/app.properties,optional:${imported('/extra.properties')}',
      });
      await process(environment);
      expect(environment.getProperty('from.base'), '1');
      expect(
        warnings().map((record) => record.message),
        contains(
          allOf(
            contains(masked('/extra.properties')),
            contains('the server gave no answer'),
          ),
        ),
      );
      expectNoSecretLogged();
    });

    test('a required import that is missing', () async {
      await expectLater(
        process(env({'spring.config.import': imported('/missing.properties')})),
        throwsA(
          isA<ConfigDataResourceNotFoundException>().having(
            (e) => '$e',
            'message',
            allOf(noSecret, contains(masked('/missing.properties'))),
          ),
        ),
      );
      expectNoSecretLogged();
    });

    test('an import no loader reads, one of an unknown charset, and one '
        'whose address does not parse', () async {
      for (final location in [
        plain('/app.toml'),
        '${imported('/app.properties')}[encoding=klingon]',
        'http://ada:#$password@127.0.0.1/app.yml?token=$token',
      ]) {
        await expectLater(
          process(env({'spring.config.import': location})),
          throwsA(isA<Object>().having((e) => '$e', 'message', noSecret)),
          reason: location,
        );
      }
      expectNoSecretLogged();
    });

    test('an optional import that is missing, and one that loads', () async {
      final environment = env({
        'spring.config.import': [
          imported('/app.properties'),
          'optional:${imported('/missing.properties')}',
        ].join(','),
      });
      await process(environment);
      expect(environment.getProperty('from.base'), '1');
      expect(
        logged.map((record) => record.message),
        containsAll([
          contains('Skipping missing resource'),
          contains('Loaded config file'),
        ]),
      );
      expectNoSecretLogged();
    });

    group('@PropertySource', () {
      AnnotationConfigApplicationContext context(String location) =>
          AnnotationConfigApplicationContext([
            BeanModule(
              'm',
              const [],
              propertySources: [
                PropertySourceDeclaration([location]),
              ],
            ),
          ], environment: StandardEnvironment(systemEnvironment: {}));

      test('an error status', () async {
        answers['/page.properties'] = const _Answer(503);
        await expectLater(
          context(plain('/page.properties')).refreshAsync(),
          throwsA(
            isA<HttpException>().having(
              (e) => '$e',
              'message',
              allOf(
                noSecret,
                contains('URL [${maskedPlain('/page.properties')}]: HTTP 503'),
              ),
            ),
          ),
        );
      });

      test('a server that gives no answer', () async {
        answers['/page.properties'] = const _Answer.none();
        await expectLater(
          context(plain('/page.properties')).refreshAsync(),
          throwsA(
            isA<PropertySourceNotFoundException>().having(
              (e) => '$e',
              'message',
              allOf(noSecret, contains(maskedPlain('/page.properties'))),
            ),
          ),
        );
      });
    });

    test('UrlResource.readAsBytes of an error status', () async {
      answers['/page.properties'] = const _Answer(503);
      await expectLater(
        UrlResource(Uri.parse(url('/page.properties'))).readAsBytes(),
        throwsA(
          isA<HttpException>()
              .having(
                (e) => '$e',
                'message',
                allOf(noSecret, contains(masked('/page.properties'))),
              )
              .having((e) => '${e.uri}', 'uri', masked('/page.properties')),
        ),
      );
    });

    test('SecretNames.maskedUrlsIn masks every URL of a text', () {
      expect(
        SecretNames.maskedUrlsIn(
          'HttpException: Cannot read URL [${url('/a.yml')}]: HTTP 503, '
          'uri = ${url('/a.yml')}',
        ),
        'HttpException: Cannot read URL [${masked('/a.yml')}]: HTTP 503, '
        'uri = ${masked('/a.yml')}',
      );
      expect(SecretNames.maskedUrlsIn('no URL here'), 'no URL here');
    });
  });
}
