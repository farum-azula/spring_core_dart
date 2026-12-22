import 'dart:convert';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

// The same answers on every platform: the Dart VM reads with HttpClient,
// node (`dart test -p node`) with fetch. The server runs on the VM, in a
// hybrid isolate.
const _server = r'''
import 'dart:convert';
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final secret = 'Basic ${base64Encode(utf8.encode('ada:s3cret'))}';
  server.listen((request) async {
    final response = request.response;
    final head = request.method == 'HEAD';
    switch (request.uri.path) {
      case '/app.properties':
        response.headers.contentType = ContentType('text', 'plain');
        response.write('greeting=hello');
      case '/app.yml':
        response.headers.contentType = ContentType('application', 'yaml');
        response.write('greeting: from yaml');
      case '/page.properties':
        response.headers.contentType = ContentType.html;
        response.write('<html>page-body-marker</html>');
      case '/no-head.properties':
        if (head) {
          response.statusCode = 405;
        } else {
          response.write('from.get=1');
        }
      case '/private.properties':
        if (request.headers.value('authorization') == secret) {
          response.write('private=1');
        } else {
          response.statusCode = 401;
        }
      case '/old.properties':
        response
          ..statusCode = 302
          ..headers.set('location', '/app.properties');
      case '/gone':
        response.statusCode = 410;
      case '/down.properties':
        response.statusCode = 503;
        response.write('answer-body-marker');
      case '/big':
        response
          ..contentLength = 2000
          ..add(List.filled(2000, 7));
      case '/endless':
        response.bufferOutput = false;
        try {
          for (var i = 0; i < 4000; i++) {
            response.add(List.filled(1024, 1));
            await response.flush();
          }
          await response.close();
        } on Object {
          return;
        }
        return;
      default:
        response.statusCode = 404;
    }
    await response.close();
  });
  channel.sink.add(server.port);
  await channel.stream.drain<void>();
  await server.close(force: true);
}
''';

void main() {
  late String base;

  setUpAll(() async {
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final port = await channel.stream.first;
    base = 'http://127.0.0.1:$port';
  });

  UrlResource resource(String path) => UrlResource(Uri.parse('$base$path'));

  group('UrlResource', () {
    test('reads the body of a file', () async {
      final text = await resource('/app.properties').readAsString();
      expect(text, 'greeting=hello');
    });

    test('stops at its limit: a Content-Length over it, or a body that goes '
        'past it', () async {
      Matcher tooLarge(int limit) => throwsA(
        isA<DataBufferLimitException>().having((e) => e.limit, 'limit', limit),
      );
      await expectLater(
        UrlResource(Uri.parse('$base/big'), maxBytes: 1000).readAsBytes(),
        tooLarge(1000),
      );
      await expectLater(
        UrlResource(Uri.parse('$base/endless'), maxBytes: 4096).readAsBytes(),
        tooLarge(4096),
      );
      final small = await UrlResource(
        Uri.parse('$base/app.properties'),
        maxBytes: 14,
      ).readAsString();
      expect(small, 'greeting=hello');
    });

    test('follows a redirect', () async {
      final text = await resource('/old.properties').readAsString();
      expect(text, 'greeting=hello');
    });

    test('sends the credentials of the URL as Basic authentication', () async {
      final url = Uri.parse(base.replaceFirst('//', '//ada:s3cret@'));
      final text = await UrlResource(
        url.resolve('/private.properties'),
      ).readAsString();
      expect(text, 'private=1');
    });

    test('fails a read on an error status, naming the URL with its '
        'password masked and the status, never the body', () async {
      final url = Uri.parse(
        base.replaceFirst('//', '//ada:s3cret@'),
      ).resolve('/down.properties');
      await expectLater(
        UrlResource(url).readAsBytes(),
        throwsA(
          isA<Exception>().having(
            (e) => '$e',
            'message',
            allOf([
              contains('HTTP 503'),
              contains('ada:'),
              isNot(contains('s3cret')),
              isNot(contains('answer-body-marker')),
            ]),
          ),
        ),
      );
    });

    test('exists unless the server answers 404, 410 or not at all', () async {
      final file = await resource('/app.properties').existsAsync();
      final down = await resource('/down.properties').existsAsync();
      final missing = await resource('/missing').existsAsync();
      final gone = await resource('/gone').existsAsync();
      final refused = await UrlResource(
        Uri.parse('http://127.0.0.1:1/app.properties'),
      ).existsAsync();
      expect(file, isTrue);
      expect(down, isTrue);
      expect(missing, isFalse);
      expect(gone, isFalse);
      expect(refused, isFalse);
    });

    test('asks again with GET when the server rejects HEAD', () async {
      final exists = await resource('/no-head.properties').existsAsync();
      expect(exists, isTrue);
    });

    test('refuses an HTML page as a property file', () async {
      await expectLater(
        resource('/page.properties').readAsPropertyFile(),
        throwsA(
          isA<Exception>().having(
            (e) => '$e',
            'message',
            allOf([
              contains('as a property file'),
              isNot(contains('page-body-marker')),
            ]),
          ),
        ),
      );
      final bytes = await resource('/app.properties').readAsPropertyFile();
      expect(utf8.decode(bytes), 'greeting=hello');
    });
  });

  group('spring.config.import of a URL', () {
    StandardEnvironment env(Map<String, Object?> props) =>
        StandardEnvironment(systemEnvironment: {})
          ..propertySources.addFirst(MapPropertySource('cli', props));

    Future<void> process(StandardEnvironment environment) =>
        ConfigDataEnvironment(
          environment,
          defaultLocations: const [],
        ).processAndApply();

    test('loads a .properties and a YAML file', () async {
      final properties = env({
        'spring.config.import': '$base/app.properties',
      });
      await process(properties);
      expect(properties.getProperty('greeting'), 'hello');
      final yaml = env({'spring.config.import': '$base/app.yml'});
      await process(yaml);
      expect(yaml.getProperty('greeting'), 'from yaml');
    });

    test('skips an optional location that is missing or gives no '
        'answer', () async {
      final environment = env({
        'spring.config.import':
            'optional:$base/missing.properties,'
            'optional:http://127.0.0.1:1/app.properties',
      });
      await process(environment);
      expect(environment.getProperty('greeting'), isNull);
    });

    test('fails the start on an error status', () async {
      final environment = env({
        'spring.config.import': '$base/down.properties',
      });
      await expectLater(
        process(environment),
        throwsA(
          isA<ConfigDataLoadException>().having(
            (e) => '$e',
            'message',
            contains('HTTP 503'),
          ),
        ),
      );
    });

    test('fails the start on an HTML page', () async {
      final environment = env({
        'spring.config.import': '$base/page.properties',
      });
      await expectLater(
        process(environment),
        throwsA(isA<ConfigDataLoadException>()),
      );
    });
  });
}
