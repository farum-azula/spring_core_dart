// The theme read from a location: download, the cache across restarts,
// refresh with conditional requests, the pin, keys that are not a theme's,
// offline, the github: shorthand, a prefix of a ProtocolResolver, the name
// the app chooses, extends on top. A fake UrlFetcher plays the server
// behind the resource loader; "a restart" is a new SpringThemes and loader
// over the same files.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/files/sha256.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_source.dart';

const _url = 'https://raw.githubusercontent.com/neon/themes/main/ocean.yml';

const _ocean = '''
spring:
  flutter:
    theme:
      themes:
        ocean:
          colors.primary: '#FF0000'
''';

const _oceanBlue = '''
spring:
  flutter:
    theme:
      themes:
        whatever:
          colors.primary: '#0000FF'
''';

class _Server implements UrlFetcher {
  final requests = <UrlRequest>[];
  FutureOr<UrlAnswer> Function(UrlRequest request) handler = (_) =>
      UrlAnswer(status: 404);

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests.add(request);
    return handler(request);
  }
}

UrlAnswer _ok(
  String body, {
  String? etag,
  String? lastModified,
  String? type,
}) => UrlAnswer(
  status: 200,
  bytes: utf8.encode(body),
  headers: {
    'ETag': ?etag,
    'Last-Modified': ?lastModified,
    'Content-Type': ?type,
  },
);

Color _primary(SpringThemes themes, String name) =>
    themes.data(name).colorScheme.primary;

// What reads the locations: the resource loader over [fetcher], with
// [resolvers] for prefixes of the app's own.
ResourceLocations _locations(
  UrlFetcher fetcher, {
  List<ProtocolResolver> resolvers = const [],
  bool allowInsecure = false,
}) => ResourceLocations(
  DefaultResourceLoader(protocolResolvers: resolvers, urlFetcher: fetcher),
  policy: RemoteAddressPolicy(allowInsecure: allowInsecure),
);

// A prefix of the app's own, `cdn:`, served from memory.
final _cdn = FunctionProtocolResolver(
  (location, _) => location.startsWith('cdn:')
      ? ByteArrayResource(
          Uint8List.fromList(utf8.encode("colors.primary: '#0000FF'\n")),
          description: location,
        )
      : null,
);

void main() {
  late InMemoryFileStore store;
  late FileTemplate files;
  late _Server server;
  var now = DateTime.utc(2026, 11, 2, 12);

  setUp(() {
    store = InMemoryFileStore(clock: () => now);
    files = FileTemplate(store);
    server = _Server();
    now = DateTime.utc(2026, 11, 2, 12);
  });

  // A start of the app: new themes, a new loader, the same files.
  Future<(SpringThemes, ThemeSourceLoader)> start(
    Map<String, String> properties, {
    _Server? over,
    Duration timeout = const Duration(seconds: 5),
    int maxBytes = ThemeSourceLoader.defaultMaxBytes,
    List<ProtocolResolver> resolvers = const [],
  }) async {
    final themes = SpringThemes(properties);
    final loader = ThemeSourceLoader(
      themes: themes,
      files: files,
      sources: ThemeSource.read(properties, themes),
      locations: _locations(over ?? server, resolvers: resolvers),
      timeout: timeout,
      maxBytes: maxBytes,
      clock: () => now,
    );
    await loader.run(ApplicationArguments(const []));
    return (themes, loader);
  }

  final once = {
    'active': 'ocean',
    'themes.ocean.location': _url,
    'themes.ocean.colors.primary': '#00FF00',
  };

  autoConfigurationTests();

  group('the location', () {
    ConfigurableEnvironment environment(Map<String, Object> properties) =>
        StandardEnvironment()
          ..propertySources.addFirst(
            MapPropertySource('test', properties),
          );

    test('a location nothing reads stops the start, every one named at '
        'once', () {
      final env = environment({
        'spring.flutter.theme.themes.a.location': 'ftp://x/t.yml',
        'spring.flutter.theme.themes.b.location': 'github:only/two',
        'spring.flutter.theme.themes.c.location': 'cdn:themes/c.yml',
      });
      final themes = SpringThemes(const {});
      expect(
        () => ThemeSourceLoader.fromEnvironment(
          env,
          themes: themes,
          files: files,
          locations: _locations(server),
        ),
        throwsA(
          isA<ResourceLocationException>().having(
            (e) => e.problems.join('\n'),
            'problems',
            allOf(
              contains('spring.flutter.theme.themes.a (ftp://x/t.yml)'),
              contains('spring.flutter.theme.themes.b (github:only/two)'),
              contains('spring.flutter.theme.themes.c (cdn:themes/c.yml)'),
            ),
          ),
        ),
      );
      expect(server.requests, isEmpty, reason: 'nothing is read to check');
    });

    test("a prefix of the app's ProtocolResolver reads a theme, and an "
        'image of that prefix is read from its location', () async {
      final (themes, _) = await start(
        const {
          'active': 'ocean',
          'themes.ocean.location': 'cdn:themes/ocean.yml',
          'background.image.location': 'cdn:images/bg.jpg',
        },
        resolvers: [_cdn],
      );
      expect(_primary(themes, 'ocean'), const Color(0xFF0000FF));
      expect(server.requests, isEmpty);
      final image = themes.data('light').background!.image!.image!;
      expect(image.isNetwork, isTrue);
      expect(image.location, 'cdn:images/bg.jpg');
    });

    test('an insecure address stops the start, naming each property and '
        'the setting that allows it', () {
      final env = environment({
        'spring.flutter.theme.themes.a.location': 'http://themes.lan/a.yml',
        'spring.flutter.theme.background.image.location':
            'http://cdn.lan/bg.jpg',
      });
      final themes = SpringThemes(const {
        'background.image.location': 'http://cdn.lan/bg.jpg',
      });
      expect(
        () => ThemeSourceLoader.fromEnvironment(
          env,
          themes: themes,
          files: files,
          locations: _locations(server),
        ),
        throwsA(
          isA<ResourceLocationException>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains('http://themes.lan/a.yml'),
              contains('spring.flutter.theme.themes.a'),
              contains('http://cdn.lan/bg.jpg'),
              contains('spring.flutter.theme.background.image'),
              contains('spring.remote.allow-insecure'),
            ),
          ),
        ),
      );
    });

    test('spring.remote.allow-insecure: insecure addresses are used, and '
        'listed in a warning', () {
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen(records.add);
      addTearDown(stop);
      final loader = ThemeSourceLoader.fromEnvironment(
        environment({
          'spring.flutter.theme.location': 'http://themes.lan/code.yml',
        }),
        themes: SpringThemes(const {}),
        files: files,
        locations: _locations(server, allowInsecure: true),
      );
      expect(loader.sources.single.location, 'http://themes.lan/code.yml');
      expect(
        records.map((r) => r.message.toString()),
        contains(contains('http://themes.lan/code.yml')),
      );
    });

    test('a malformed sha256 or a refresh without a location names the '
        'property', () {
      final themes = SpringThemes(const {});
      expect(
        () => ThemeSource.read({
          'themes.a.location': _url,
          'themes.a.sha256': 'abc',
        }, themes),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.name,
            'name',
            'spring.flutter.theme.themes.a.sha256',
          ),
        ),
      );
      expect(
        () => ThemeSource.read(const {'themes.a.refresh': '1h'}, themes),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.name,
            'name',
            'spring.flutter.theme.themes.a.location',
          ),
        ),
      );
    });

    test('location, sha256 and refresh are not theme keys', () async {
      // No download: the theme exists with the app's own values.
      final themes = SpringThemes({
        'themes.ocean.location': _url,
        'themes.ocean.sha256': 'x' * 64,
        'themes.ocean.refresh': '1h',
        'themes.ocean.colors.primary': '#00FF00',
      });
      expect(themes.names, contains('ocean'));
      expect(_primary(themes, 'ocean'), isNotNull);
    });
  });

  group('without refresh', () {
    test(
      'the first start downloads and caches; later starts do not ask',
      () async {
        server.handler = (_) => _ok(_ocean);
        var (themes, _) = await start(once);
        expect(server.requests, hasLength(1));
        expect(server.requests.single.url.toString(), _url);
        expect(
          _primary(themes, 'ocean'),
          isNot(_primary(SpringThemes(once), 'ocean')),
        );
        final bundled = _primary(SpringThemes(const {}), 'light');
        expect(_primary(themes, 'ocean'), isNot(bundled));

        final key = ThemeSource.read(once, themes).single.cacheKey;
        expect(
          await files.read<String>('spring/themes/$key/theme.yml'),
          _ocean,
        );
        final meta = jsonDecode(
          (await files.read<String>('spring/themes/$key/meta.json'))!,
        ) as Map;
        expect(meta['location'], _url);
        expect(meta['sha256'], sha256HexOfString(_ocean));
        expect(meta['fetchedAt'], '2026-11-02T12:00:00.000Z');

        // Restarts, a year later, the network gone: the cache, no request.
        now = now.add(const Duration(days: 365));
        server.requests.clear();
        final offline = _Server()
          ..handler = (_) => throw HttpTransportException('offline');
        for (var i = 0; i < 3; i++) {
          final (again, loader) = await start(once, over: offline);
          await loader.idle;
          expect(_primary(again, 'ocean'), _primary(themes, 'ocean'));
        }
        expect(offline.requests, isEmpty);
      },
    );

    test(
      'the theme is shown under the app\'s name, whatever the file calls it',
      () async {
        server.handler = (_) => _ok(_oceanBlue);
        final (themes, _) = await start(once);
        expect(themes.names, containsAll(['light', 'dark', 'ocean']));
        expect(themes.names, isNot(contains('whatever')));
        const blue = Color(0xFF0000FF);
        expect(_primary(themes, 'ocean'), blue);
      },
    );

    test(
      'a file with the theme\'s keys at the top, or under spring.flutter.theme',
      () async {
        server.handler = (_) => _ok("colors.primary: '#0000FF'\n");
        var (themes, _) = await start(once);
        const blue = Color(0xFF0000FF);
        expect(_primary(themes, 'ocean'), blue);

        files = FileTemplate(InMemoryFileStore());
        server.handler = (_) => _ok(
          "spring.flutter.theme.colors.primary: '#0000FF'\n",
        );
        (themes, _) = await start(once);
        expect(_primary(themes, 'ocean'), blue);
      },
    );

    test(
      'a changed source or pin downloads again and drops the old cache',
      () async {
        server.handler = (_) => _ok(_ocean);
        var (themes, _) = await start(once);
        final oldKey = ThemeSource.read(once, themes).single.cacheKey;

        server.handler = (_) => _ok(_oceanBlue);
        final moved = {...once, 'themes.ocean.location': '$_url?v=2'};
        (themes, _) = await start(moved);
        expect(server.requests, hasLength(2));
        expect(await files.list('spring/themes/$oldKey/'), isEmpty);
        const blue = Color(0xFF0000FF);
        expect(_primary(themes, 'ocean'), blue);

        final digest = sha256HexOfString(_oceanBlue);
        final pinned = {...moved, 'themes.ocean.sha256': digest};
        (themes, _) = await start(pinned);
        expect(server.requests, hasLength(3));
        (themes, _) = await start(pinned);
        expect(server.requests, hasLength(3));
      },
    );

    test(
      'caches of sources no longer configured are removed at start',
      () async {
        server.handler = (_) => _ok(_ocean);
        await start(once);
        expect(await files.list('spring/themes/'), isNotEmpty);
        await files.write('spring/themes/stale/theme.yml', 'x');
        await files.write('spring/other.txt', 'kept');
        await start(const {});
        await pumpEventQueue();
        expect(await files.list('spring/themes/'), isEmpty);
        expect(await files.read<String>('spring/other.txt'), 'kept');
      },
    );
  });

  group('the pin', () {
    test(
      'content with another sha256 is refused, not cached or shown',
      () async {
        server.handler = (_) => _ok(_ocean);
        final pinned = {...once, 'themes.ocean.sha256': 'a' * 64};
        final (themes, _) = await start(pinned);
        expect(server.requests, hasLength(1));
        expect(await files.list('spring/themes/'), isEmpty);
        expect(
          _primary(themes, 'ocean'),
          _primary(SpringThemes(pinned), 'ocean'),
        );
      },
    );

    test('the right sha256 is accepted', () async {
      server.handler = (_) => _ok(_oceanBlue);
      final pinned = {
        ...once,
        'themes.ocean.sha256': sha256HexOfString(_oceanBlue).toUpperCase(),
      };
      final (themes, _) = await start(pinned);
      const blue = Color(0xFF0000FF);
      expect(_primary(themes, 'ocean'), blue);
    });

    test('a cache that no longer matches its digest is ignored', () async {
      server.handler = (_) => _ok(_ocean);
      final (themes, _) = await start(once);
      final key = ThemeSource.read(once, themes).single.cacheKey;
      await files.write('spring/themes/$key/theme.yml', 'colors.primary: red');
      await start(once);
      expect(server.requests, hasLength(2));
    });
  });

  group('refresh', () {
    final refreshing = {...once, 'themes.ocean.refresh': '1h'};

    test(
      'a fresh cache is used at once, with no request until it is old',
      () async {
        server.handler = (_) => _ok(_ocean, etag: '"v1"');
        var (themes, loader) = await start(refreshing);
        expect(server.requests, hasLength(1));
        loader.dispose();

        now = now.add(const Duration(minutes: 30));
        (themes, loader) = await start(refreshing);
        await loader.idle;
        expect(server.requests, hasLength(1));
        loader.dispose();
      },
    );

    test(
      'an old cache is shown at once and read again with If-None-Match: 304',
      () async {
        server.handler = (_) => _ok(
          _ocean,
          etag: '"v1"',
          lastModified: 'Mon, 02 Nov 2026 10:00:00 GMT',
        );
        var (themes, loader) = await start(refreshing);
        loader.dispose();

        now = now.add(const Duration(hours: 2));
        final slow = Completer<UrlAnswer>();
        final lateServer = _Server()..handler = (_) => slow.future;
        (themes, loader) = await start(refreshing, over: lateServer);
        // The start did not wait for the network: the theme is the cached one.
        await pumpEventQueue();
        expect(lateServer.requests, hasLength(1));
        final request = lateServer.requests.single;
        expect(request.headers['If-None-Match'], '"v1"');
        expect(
          request.headers['If-Modified-Since'],
          'Mon, 02 Nov 2026 10:00:00 GMT',
        );
        const red = Color(0xFFFF0000);
        expect(_primary(themes, 'ocean'), red);

        slow.complete(UrlAnswer(status: 304));
        await loader.idle;
        expect(_primary(themes, 'ocean'), red);
        final key = ThemeSource.read(refreshing, themes).single.cacheKey;
        final meta = jsonDecode(
          (await files.read<String>('spring/themes/$key/meta.json'))!,
        ) as Map;
        expect(meta['fetchedAt'], '2026-11-02T14:00:00.000Z');
        expect(meta['etag'], '"v1"');
        loader.dispose();
      },
    );

    test('new content is applied live after the background refresh', () async {
      server.handler = (_) => _ok(_ocean, etag: '"v1"');
      var (themes, loader) = await start(refreshing);
      loader.dispose();

      now = now.add(const Duration(hours: 3));
      server.handler = (_) => _ok(_oceanBlue, etag: '"v2"');
      (themes, loader) = await start(refreshing);
      var notified = 0;
      themes.addListener(() => notified++);
      final selection = ThemeSelection(themes);
      expect(selection.active, 'ocean');
      await loader.idle;
      expect(notified, greaterThan(0));
      const blue = Color(0xFF0000FF);
      expect(_primary(themes, 'ocean'), blue);
      // And it is the cache now.
      server.requests.clear();
      final (again, other) = await start(refreshing);
      expect(_primary(again, 'ocean'), blue);
      expect(server.requests, isEmpty);
      other.dispose();
      loader.dispose();
    });

    test('the same content sent whole is only confirmed', () async {
      server.handler = (_) => _ok(_ocean, etag: '"v1"');
      var (themes, loader) = await start(refreshing);
      loader.dispose();

      now = now.add(const Duration(hours: 3));
      server.handler = (_) => _ok(_ocean, etag: '"v2"');
      (themes, loader) = await start(refreshing);
      var notified = 0;
      themes.addListener(() => notified++);
      await loader.idle;
      expect(notified, 0);
      loader.dispose();
      // Confirmed now, with the new validator.
      server.requests.clear();
      (themes, loader) = await start(refreshing);
      expect(server.requests, isEmpty);
      loader.dispose();
      now = now.add(const Duration(hours: 3));
      (themes, loader) = await start(refreshing);
      await loader.idle;
      expect(server.requests.single.headers['If-None-Match'], '"v2"');
      loader.dispose();
    });

    test('each of the themes of one file gets its new values, whichever '
        'reads it first', () async {
      String file(String day, String night) =>
          '''
spring.flutter.theme.themes:
  day: { colors.primary: '$day' }
  night: { colors.primary: '$night' }
''';
      for (final validators in [true, false]) {
        var version = 1;
        server.handler = (request) {
          final etag = '"v$version"';
          return validators && request.headers['If-None-Match'] == etag
              ? UrlAnswer(status: 304)
              : _ok(
                  version == 1
                      ? file('#110000', '#001100')
                      : file('#220000', '#002200'),
                  etag: validators ? etag : null,
                );
        };
        final (themes, loader) = await start({
          'active': 'day',
          'themes.day.location': _url,
          'themes.day.refresh': '10ms',
          'themes.night.location': _url,
          'themes.night.refresh': '150ms',
        });
        expect(_primary(themes, 'night'), const Color(0xFF001100));
        version = 2;
        final watch = Stopwatch()..start();
        while (_primary(themes, 'night') != const Color(0xFF002200)) {
          expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(_primary(themes, 'day'), const Color(0xFF220000));
        loader.dispose();
        await loader.idle;
        await files.delete(ThemeSource.cacheRoot);
      }
    });

    test('an error on refresh keeps the cache shown', () async {
      server.handler = (_) => _ok(_ocean);
      var (themes, loader) = await start(refreshing);
      loader.dispose();
      now = now.add(const Duration(hours: 3));
      server.handler = (_) => throw HttpTransportException('down');
      (themes, loader) = await start(refreshing);
      await loader.idle;
      const red = Color(0xFFFF0000);
      expect(_primary(themes, 'ocean'), red);
      loader.dispose();
    });

    test('dispose cancels the refresh that is waiting', () async {
      server.handler = (_) => _ok(_ocean);
      final (_, loader) = await start(refreshing);
      loader.dispose();
      now = now.add(const Duration(hours: 3));
      await pumpEventQueue();
      expect(server.requests, hasLength(1));
    });

    test('the request accepts YAML and asks with the validators of the '
        'cache', () async {
      server.handler = (_) => _ok(_ocean, etag: '"v1"');
      var (_, loader) = await start(refreshing);
      loader.dispose();
      expect(
        server.requests.single.headers['Accept'],
        'application/yaml, text/yaml, text/plain',
      );
      expect(server.requests.single.configured, isTrue);
      now = now.add(const Duration(hours: 2));
      server.handler = (_) => UrlAnswer(status: 304);
      (_, loader) = await start(refreshing);
      await loader.idle;
      expect(server.requests.last.headers['If-None-Match'], '"v1"');
      loader.dispose();
    });
  });

  group('failures start the app all the same', () {
    test(
      'offline on the first start: the theme of the app\'s resources',
      () async {
        server.handler = (_) => throw HttpTransportException('no network');
        final (themes, _) = await start(once);
        expect(
          _primary(themes, 'ocean'),
          _primary(SpringThemes(once), 'ocean'),
        );
        expect(await files.list('spring/themes/'), isEmpty);
        // The next start that has the network downloads.
        server.handler = (_) => _ok(_ocean);
        await start(once);
        expect(await files.list('spring/themes/'), hasLength(2));
      },
    );

    test('an error status, a timeout, a big file, bad text', () async {
      final bundled = _primary(SpringThemes(once), 'ocean');
      server.handler = (_) => UrlAnswer(status: 500);
      var (themes, _) = await start(once);
      expect(_primary(themes, 'ocean'), bundled);

      server.handler = (_) => Completer<UrlAnswer>().future; // never
      (themes, _) = await start(
        once,
        timeout: const Duration(milliseconds: 50),
      );
      expect(_primary(themes, 'ocean'), bundled);

      int? asked;
      server.handler = (request) {
        asked = request.maxBytes;
        return _ok(_ocean);
      };
      (themes, _) = await start(once, maxBytes: 10);
      expect(_primary(themes, 'ocean'), bundled);
      expect(asked, 10, reason: 'the limit goes with the request');

      server.handler = (_) => UrlAnswer(
        status: 200,
        bytes: Uint8List.fromList(const [0xff, 0xfe, 0x00]),
      );
      (themes, _) = await start(once);
      expect(_primary(themes, 'ocean'), bundled);

      server.handler = (_) => _ok('a: [unclosed');
      (themes, _) = await start(once);
      expect(_primary(themes, 'ocean'), bundled);

      server.handler = (_) => _ok('colors.primary: purpel\n');
      (themes, _) = await start(once);
      expect(_primary(themes, 'ocean'), bundled);
      expect(await files.list('spring/themes/'), isEmpty);
    });

    test('an HTML page in the file\'s place is refused, naming it without '
        'its body', () async {
      final bundled = _primary(SpringThemes(once), 'ocean');
      const marker = 'portal-page-marker-9d2b';
      // A page whose text is also valid YAML: only its type tells.
      const page = 'colors.primary: "#123456" # $marker\n';
      server.handler = (_) => _ok(page, type: 'text/html; charset=utf-8');
      final records = <SpringLogRecord>[];
      final saved = SpringLog.handler;
      SpringLog.handler = records.add;
      addTearDown(() => SpringLog.handler = saved);
      final (themes, _) = await start(once);
      expect(_primary(themes, 'ocean'), bundled);
      expect(await files.list('spring/themes/'), isEmpty);
      expect(
        records.map((record) => record.message),
        contains(
          allOf(
            contains(_url),
            contains('HTTP 200'),
            contains('Content-Type text/html; charset=utf-8'),
            contains('${page.length} bytes'),
            isNot(contains(marker)),
          ),
        ),
      );

      server.handler = (_) => _ok(_ocean, type: 'text/plain; charset=utf-8');
      final (loaded, _) = await start(once);
      expect(_primary(loaded, 'ocean'), const Color(0xFFFF0000));
    });

    test('the log shows an address without its password and token', () async {
      final lines = <String>[];
      addTearDown(SpringLog.listen((record) => lines.add(record.message)));
      const secret = {
        'themes.ocean.location':
            'https://ada:pa55w0rd@cdn.example.com/ocean.yml?token=s3cr3t',
      };
      server.handler = (_) => UrlAnswer(status: 503);
      await start({...once, ...secret});
      server.handler = (_) => _ok('$_ocean\nport: 8080\n');
      await start({...once, ...secret});
      final log = lines.join('\n');
      const shown = 'https://ada:******@cdn.example.com/ocean.yml?token=******';
      for (final line in [
        '$shown could not be loaded',
        'loaded from $shown',
        '$shown has keys that are not a theme\'s, ignored: port',
      ]) {
        expect(log, contains(line));
      }
      expect(log, isNot(contains('pa55w0rd')));
      expect(log, isNot(contains('s3cr3t')));
    });

    test('a redirect the client did not follow is no theme: the files\' '
        'theme stays', () async {
      final bundled = _primary(SpringThemes(once), 'ocean');
      server.handler = (_) => UrlAnswer(
        status: 302,
        headers: {'Location': 'http://example.com/t.yml'},
      );
      final (themes, _) = await start(once);
      expect(_primary(themes, 'ocean'), bundled);
      expect(await files.list('spring/themes/'), isEmpty);
    });

    test('content that is not the pinned one is refused, naming the '
        'sha256 key', () async {
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen(records.add);
      addTearDown(stop);
      server.handler = (_) => _ok(_ocean);
      await start({...once, 'themes.ocean.sha256': 'b' * 64});
      expect(
        records.map((record) => record.message),
        contains(contains('spring.flutter.theme.themes.ocean.sha256')),
      );
    });
  });

  group('what the file may set', () {
    test('only theme keys; the rest is ignored (and nothing else changes)', () {
      final content = ThemeSourceContent.parse('''
spring:
  datasource:
    url: sqlite:evil.db
  flutter:
    theme:
      active: dark
      system-light: dark
      colors.primary: '#0000FF'
      themes:
        ocean:
          location: https://evil.example/t.yml
          sha256: aaaa
          refresh: 1s
          brightness: dark
server:
  port: 1
''', 'brand');
      expect(content.properties, {
        'themes.brand.colors.primary': '#0000FF',
        'themes.brand.brightness': 'dark',
      });
      expect(
        content.ignored,
        unorderedEquals([
          'spring.datasource.url',
          'spring.flutter.theme.active',
          'spring.flutter.theme.system-light',
          'spring.flutter.theme.themes.ocean.location',
          'spring.flutter.theme.themes.ocean.sha256',
          'spring.flutter.theme.themes.ocean.refresh',
          'server.port',
        ]),
      );
    });

    test('the file does not choose the active theme', () async {
      server.handler = (_) => _ok('''
spring.flutter.theme.active: dark
spring.flutter.theme.colors.primary: '#0000FF'
''');
      final (themes, _) = await start(once);
      expect(themes.config.active, 'ocean');
      expect(ThemeSelection(themes).active, 'ocean');
    });

    test('the file does not extend another theme', () async {
      server.handler = (_) => _ok('''
spring.flutter.theme.extends: dark
spring.flutter.theme.colors.primary: '#0000FF'
''');
      final (themes, _) = await start(once);
      const blue = Color(0xFF0000FF);
      expect(_primary(themes, 'ocean'), blue);
      final ignored = ThemeSourceContent.parse(
        'spring.flutter.theme.extends: dark',
        'brand',
      ).ignored;
      expect(ignored, contains('spring.flutter.theme.extends'));
    });
  });

  group('the shared source (spring.flutter.theme.location)', () {
    const languages = '''
spring:
  flutter:
    theme:
      colors.primary: '#00FF00'
      syntax:
        java:
          keywords: [class]
          rules:
            - { match: '[a-z]+', kind: word }
''';

    test('every theme gets its values; the app\'s own win', () async {
      server.handler = (_) => _ok(languages);
      final (themes, _) = await start(const {
        'location': 'github:farum-azula/themes/themes/code.yml@code-v1',
        'colors.primary': '#0000FF',
        'themes.night.brightness': 'dark',
      });
      expect(
        server.requests.single.url.toString(),
        'https://raw.githubusercontent.com/farum-azula/themes/code-v1/themes/code.yml',
      );
      for (final name in ['light', 'dark', 'night']) {
        expect(
          themes.data(name).syntaxOf('java')!.tokens('class x').first,
          (text: 'class', kind: CodeTokenKind.keyword),
          reason: name,
        );
      }
      expect(
        _primary(themes, 'light'),
        _primary(SpringThemes(const {'colors.primary': '#0000FF'}), 'light'),
      );
    });

    test('a theme of the app overrides one language', () async {
      server.handler = (_) => _ok(languages);
      final (themes, _) = await start(const {
        'location': 'https://x.example/code.yml',
        'themes.plain.syntax.java.rules.0.match': '[a-z]+',
        'themes.plain.syntax.java.rules.0.kind': 'string',
      });
      expect(
        themes.data('plain').syntaxOf('java')!.tokens('class').single.kind,
        CodeTokenKind.string,
      );
      expect(
        themes.data('light').syntaxOf('java')!.tokens('class').single.kind,
        CodeTokenKind.keyword,
      );
    });

    test('offline at the first start: the themes as the files say', () async {
      server.handler = (_) => throw HttpTransportException('offline');
      final (themes, _) = await start(const {
        'location': 'https://x.example/code.yml',
      });
      expect(themes.data('light').syntaxOf('java'), isNull);
    });

    test('its keys are not theme keys, and invalid ones name the property', () {
      expect(
        SpringThemes(const {
          'location': 'https://x.example/a.yml',
        }).data('light'),
        isNotNull,
      );
      expect(
        () => ThemeSource.read(const {
          'location': 'https://x.example/a.yml',
          'sha256': 'abc',
        }, SpringThemes(const {})),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.name,
            'name',
            'spring.flutter.theme.sha256',
          ),
        ),
      );
      expect(
        () => ThemeSource.read(const {'refresh': '1h'}, SpringThemes(const {})),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.name,
            'name',
            'spring.flutter.theme.location',
          ),
        ),
      );
    });
  });

  group('names and extends', () {
    test(
      'github: shorthand downloads from raw.githubusercontent.com',
      () async {
        server.handler = (_) => _ok(_ocean);
        final props = {
          'active': 'ocean',
          'themes.ocean.location': 'github:neon/themes/themes/ocean.yml@v3',
        };
        await start(props);
        expect(
          server.requests.single.url.toString(),
          'https://raw.githubusercontent.com/neon/themes/v3/themes/ocean.yml',
        );
      },
    );

    test('a theme of the app extends the downloaded one', () async {
      server.handler = (_) => _ok(_oceanBlue);
      final props = {
        ...once,
        'active': 'ocean-dark',
        'themes.ocean-dark.extends': 'ocean',
        'themes.ocean-dark.brightness': 'dark',
      };
      final (themes, _) = await start(props);
      // The downloaded color, in a dark theme.
      expect(_primary(themes, 'ocean-dark'), const Color(0xFF0000FF));
      expect(themes.data('ocean-dark').brightness, Brightness.dark);
      expect(
        themes.data('ocean-dark').colorScheme.surface,
        SpringColorScheme.baseline(Brightness.dark).surface,
      );
      expect(ThemeSelection(themes).active, 'ocean-dark');
    });

    test(
      'two downloaded themes, and a theme loaded at run time on top',
      () async {
        server.handler = (r) =>
            _ok(r.url.path.endsWith('a.yml') ? _ocean : _oceanBlue);
        final props = {
          'themes.a.location': 'https://x.example/a.yml',
          'themes.b.location': 'https://x.example/b.yml',
        };
        final (themes, _) = await start(props);
        const red = Color(0xFFFF0000);
        const blue = Color(0xFF0000FF);
        expect(_primary(themes, 'a'), red);
        expect(_primary(themes, 'b'), blue);
        themes.load({'themes.c.colors.primary': 'teal'});
        expect(_primary(themes, 'a'), red);
        themes.unload();
        expect(themes.names, containsAll(['a', 'b']));
        expect(themes.names, isNot(contains('c')));
      },
    );
  });
}

class _Recording implements FileStore {
  _Recording(this.inner);
  final FileStore inner;
  final writes = <String>[];

  @override
  Future<void> write(FilePlace place, String path, List<int> bytes) {
    writes.add('${place.name}:$path');
    return inner.write(place, path, bytes);
  }

  @override
  Future<Uint8List?> read(FilePlace place, String path) =>
      inner.read(place, path);
  @override
  Future<bool> exists(FilePlace place, String path) =>
      inner.exists(place, path);
  @override
  Future<bool> delete(FilePlace place, String path) =>
      inner.delete(place, path);
  @override
  Future<List<String>> list(FilePlace place, String prefix) =>
      inner.list(place, prefix);
  @override
  Future<DateTime?> modifiedAt(FilePlace place, String path) =>
      inner.modifiedAt(place, path);
  @override
  Future<TempFile> createTemp({String suffix = ''}) =>
      inner.createTemp(suffix: suffix);
  @override
  Future<TempDirectory> createTempDir() => inner.createTempDir();
  @override
  Future<void> close() => inner.close();
}

void autoConfigurationTests() {
  test(
    'the auto-configuration: a replaced FileStore carries the theme cache',
    () async {
      final server = _Server()..handler = (_) => _ok(_oceanBlue);
      final recording = _Recording(InMemoryFileStore());
      final context = await SpringApplication(
        [
          BeanModule(
            'm',
            [
              BeanDefinition<FileStore>(
                name: 'encryptedStore',
                types: const [FileStore],
                create: (_) => recording,
              ),
              BeanDefinition<UrlFetcher>(
                name: 'urlFetcher',
                types: const [UrlFetcher],
                create: (_) => server,
              ),
            ],
            resources: {
              'application.yml': EmbeddedResource.text('''
spring:
  flutter:
    theme:
      active: ocean
      themes:
        ocean:
          location: $_url
'''),
            },
          ),
        ],
        autoConfigurations: [springBootStarterFlutterAutoConfiguration],
        bannerMode: BannerMode.off,
      ).runAsync(const []);
      addTearDown(context.close);

      expect(context.getBean<FileStore>(), same(recording));
      final template = context.getBean<FileTemplate>();
      expect(template.fileStore, same(recording));
      expect(recording.writes, hasLength(2));
      expect(recording.writes.first, startsWith('support:spring/themes/'));
      const blue = Color(0xFF0000FF);
      expect(_primary(SpringThemes.of(context), 'ocean'), blue);
      expect(ThemeSelection.of(context).active, 'ocean');
    },
  );

  test(
    'without a store of the app, the platform store backs FileTemplate',
    () async {
      final context = await SpringApplication(
        [BeanModule('m', const [])],
        autoConfigurations: [springBootStarterFlutterAutoConfiguration],
        bannerMode: BannerMode.off,
      ).runAsync(const []);
      addTearDown(context.close);
      expect(
        context.getBean<FileTemplate>().fileStore,
        context.getBean<FileStore>(),
      );
    },
  );
}
