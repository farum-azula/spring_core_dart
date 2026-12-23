// ThemeImage: parsing, the cache, refresh with conditional requests, the
// pin, http refused, a prefix of the app's own, the fallback, offline. A
// fake UrlFetcher plays the server behind the resource loader; "a restart"
// is new themes and a new loader over the same files.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/files/sha256.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_image.dart';

const _url = 'https://cdn.example.com/neon/background.jpg';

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

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

UrlAnswer _ok(String body, {String? etag}) =>
    UrlAnswer(status: 200, bytes: _bytes(body), headers: {'ETag': ?etag});

Map<String, String> _props([Map<String, String> image = const {}]) => {
  'background.image.location': _url,
  for (final MapEntry(:key, :value) in image.entries)
    'background.image.$key': value,
};

Uint8List _shown(ThemeImage image) => (image.provider! as MemoryImage).bytes;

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

void main() {
  late InMemoryFileStore store;
  late FileTemplate files;
  late _Server server;
  var now = DateTime.utc(2026, 11, 2, 12);

  setUp(() {
    now = DateTime.utc(2026, 11, 2, 12);
    store = InMemoryFileStore(clock: () => now);
    files = FileTemplate(store);
    server = _Server();
  });

  Future<(SpringThemes, ThemeImageLoader, ThemeImage)> start(
    Map<String, String> properties, {
    _Server? over,
    bool allowInsecure = false,
    List<ProtocolResolver> resolvers = const [],
  }) async {
    final themes = SpringThemes(properties);
    final loader = ThemeImageLoader(
      themes: themes,
      files: files,
      locations: _locations(
        over ?? server,
        resolvers: resolvers,
        allowInsecure: allowInsecure,
      ),
      clock: () => now,
    );
    await loader.run(ApplicationArguments(const []));
    return (themes, loader, themes.data('light').background!.image!.image!);
  }

  group('the properties', () {
    ThemeImage parse(Map<String, String> image) =>
        SpringThemes(_props(image)).data('light').background!.image!.image!;

    test('an asset path is its own provider at once', () {
      for (final location in [
        'packages/neon_ui/assets/bg.jpg',
        'asset:packages/neon_ui/assets/bg.jpg',
      ]) {
        final themes = SpringThemes({'background.image.location': location});
        final image = themes.data('light').background!.image!.image!;
        expect(image.isNetwork, isFalse);
        expect(
          (image.provider! as AssetImage).assetName,
          'packages/neon_ui/assets/bg.jpg',
        );
        expect(themes.downloads, isEmpty);
      }
    });

    test('a leading / of an asset is dropped, as `asset:` resources drop '
        'it', () {
      for (final image in [
        ThemeImage(location: '/assets/bg.jpg'),
        ThemeImage(location: 'asset:/assets/bg.jpg'),
        ThemeImage(location: _url, fallback: '/assets/bg.jpg'),
      ]) {
        expect((image.provider! as AssetImage).assetName, 'assets/bg.jpg');
      }
    });

    test('the keys of an image read from a location', () {
      final image = parse({
        'refresh': '1d',
        'sha256': 'A' * 64,
        'fallback': 'assets/bg.jpg',
      });
      expect(image.isNetwork, isTrue);
      expect(image.location, _url);
      expect(image.refresh, const Duration(days: 1));
      expect(image.sha256, 'a' * 64);
      expect((image.provider! as AssetImage).assetName, 'assets/bg.jpg');
    });

    test('a location names its block; the start checks it with the others, '
        'all at once', () {
      final themes = SpringThemes({
        'background.image.location': 'http://x.test/a.png',
        'tokens.brand.logo.location': 'nowhere:logo.png',
      });
      final image = themes.data('light').background!.image!.image!;
      expect(image.property, 'spring.flutter.theme.background.image');
      expect(themes.downloads, {
        'spring.flutter.theme.background.image': isA<ThemeImage>().having(
          (i) => i.location,
          'location',
          image.location,
        ),
        'spring.flutter.theme.tokens.brand.logo': isA<ThemeImage>(),
      });
      expect(
        () => _locations(server).check(themes.downloads),
        throwsA(
          isA<ResourceLocationException>().having(
            (e) => e.problems,
            'problems',
            [
              contains('nothing reads spring.flutter.theme.tokens.brand.logo'),
              allOf(
                contains('http://x.test/a.png'),
                contains('spring.flutter.theme.background.image'),
                contains('spring.remote.allow-insecure'),
              ),
            ],
          ),
        ),
      );
    });

    test('github: reads raw.githubusercontent.com', () {
      final github = SpringThemes({
        'background.image.location': 'github:neon/assets/bg.jpg@v1',
      }).data('light').background!.image!.image!;
      final resource = _locations(
        server,
      ).resource(github, property: github.property);
      expect(
        (resource as UrlResource).url.toString(),
        'https://raw.githubusercontent.com/neon/assets/v1/bg.jpg',
      );
    });

    test('headers and timeouts are not an image\'s: an HTTP service group '
        'gives them', () {
      for (final key in ['headers.authorization', 'timeout']) {
        expect(
          () => parse({key: 'x'}),
          throwsA(isA<ThemePropertyException>()),
        );
      }
    });

    test('wrong values and keys fail the start', () {
      for (final bad in [
        {'sha256': 'abc'},
        {'refresh': 'soon'},
        {'fallbak': 'assets/bg.jpg'},
      ]) {
        expect(() => parse(bad), throwsA(isA<ThemePropertyException>()));
      }
      expect(
        () => parse({'fallbak': 'assets/bg.jpg'}),
        throwsA(
          isA<ThemePropertyException>().having(
            (e) => e.expected,
            'expected',
            contains("did you mean 'fallback'"),
          ),
        ),
      );
      expect(
        () => parse({'sha256': 'abc'}),
        throwsA(
          isA<ThemePropertyException>().having(
            (e) => e.key,
            'key',
            'spring.flutter.theme.background.image.sha256 (theme light)',
          ),
        ),
      );
    });

    test('an image token is a map with location', () {
      final themes = SpringThemes({
        'tokens.brand.logo.location': _url,
        'tokens.brand.logo.fallback': 'assets/logo.png',
        'tokens.brand.name': 'Neon',
      });
      final reader = ThemeKeyReader(themes.data('light'));
      expect(reader.tokenImage('brand.logo').location, _url);
      expect(reader.token('brand.name'), 'Neon');
      expect(() => reader.tokenImage('brand.name'), throwsStateError);
    });
  });

  group('the cache', () {
    test(
      'the start does not wait; download once, then only the cache',
      () async {
        final gate = Completer<void>();
        server.handler = (r) async {
          await gate.future;
          return _ok('one', etag: '"1"');
        };
        var (themes, loader, image) = await start(_props());
        // The start came back with the server still silent.
        expect(image.provider, isNull);
        gate.complete();
        await loader.idle;
        expect(_shown(image), _bytes('one'));
        expect(server.requests, hasLength(1));
        loader.dispose();
        themes.dispose();

        now = now.add(const Duration(days: 30));
        server.requests.clear();
        (themes, loader, image) = await start(_props());
        expect(_shown(image), _bytes('one'));
        await loader.idle;
        expect(server.requests, isEmpty);
        loader.dispose();
      },
    );

    test(
      'the request accepts images and is one of the configuration',
      () async {
        server.handler = (r) => _ok('x');
        final (_, loader, _) = await start(_props());
        await loader.idle;
        final request = server.requests.single;
        expect(request.url.toString(), _url);
        expect(request.headers['Accept'], 'image/*');
        expect(request.configured, isTrue);
        loader.dispose();
      },
    );

    test(
      'offline: the fallback, no crash; the next start tries again',
      () async {
        server.handler = (r) => throw StateError('offline');
        var (_, loader, image) = await start(
          _props({'fallback': 'assets/bg.jpg'}),
        );
        await loader.idle;
        expect((image.provider! as AssetImage).assetName, 'assets/bg.jpg');
        loader.dispose();

        server.handler = (r) => _ok('late');
        (_, loader, image) = await start(_props({'fallback': 'assets/bg.jpg'}));
        await loader.idle;
        expect(_shown(image), _bytes('late'));
        loader.dispose();
      },
    );

    test("a web page in the image's place: the fallback, and it is not "
        'kept', () async {
      final props = _props({'fallback': 'assets/bg.jpg'});
      server.handler = (r) => UrlAnswer(
        status: 200,
        headers: const {'content-type': 'text/html; charset=utf-8'},
        bytes: _bytes('<p>Not here yet</p>'),
      );
      var (_, loader, image) = await start(props);
      await loader.idle;
      expect((image.provider! as AssetImage).assetName, 'assets/bg.jpg');
      loader.dispose();

      // A script that sends a picture with its default type.
      server.handler = (r) => UrlAnswer(
        status: 200,
        headers: const {'content-type': 'text/html; charset=utf-8'},
        bytes: _bytes('the picture'),
      );
      (_, loader, image) = await start(props);
      await loader.idle;
      expect(_shown(image), _bytes('the picture'));
      loader.dispose();
    });

    test('a web page that an earlier version kept is downloaded '
        'anew', () async {
      server.handler = (r) => _ok('the picture', etag: 'v1');
      var (_, loader, image) = await start(_props());
      await loader.idle;
      loader.dispose();
      final page = _bytes('<!DOCTYPE html><p>Sign in</p>');
      final metaPath = '${image.cacheFolder}/meta.json';
      final metaText = await files.read<String>(metaPath);
      final meta = jsonDecode(metaText!) as Map<String, Object?>;
      await files.write('${image.cacheFolder}/image', page);
      await files.write(
        metaPath,
        jsonEncode({...meta, 'sha256': sha256Hex(page)}),
      );

      (_, loader, image) = await start(_props());
      await loader.idle;
      expect(_shown(image), _bytes('the picture'));
      expect(server.requests, hasLength(2));
      expect(server.requests.last.headers, isNot(contains('If-None-Match')));
      loader.dispose();
    });

    test('without a cache or a fallback the provider is null', () async {
      server.handler = (r) => UrlAnswer(status: 500);
      final (_, loader, image) = await start(_props());
      await loader.idle;
      expect(image.provider, isNull);
      loader.dispose();
    });

    test('the log shows an address without its password and token', () async {
      final lines = <String>[];
      addTearDown(SpringLog.listen((record) => lines.add(record.message)));
      final secret = _props({
        'location': 'https://ada:pa55w0rd@cdn.example.com/bg.jpg?token=s3cr3t',
      });
      for (final status in [503, 200]) {
        server.handler = (r) => UrlAnswer(status: status, bytes: _bytes('a'));
        final (_, loader, _) = await start(secret);
        await loader.idle;
        loader.dispose();
      }
      final log = lines.join('\n');
      const shown = 'https://ada:******@cdn.example.com/bg.jpg?token=******';
      expect(log, contains('image $shown could not be loaded'));
      expect(log, contains('image $shown loaded'));
      expect(log, isNot(contains('pa55w0rd')));
      expect(log, isNot(contains('s3cr3t')));
    });

    test('a redirect the client did not follow shows nothing', () async {
      server.handler = (r) => UrlAnswer(
        status: 302,
        headers: {'Location': 'http://evil.test/a.png'},
      );
      final (_, loader, image) = await start(_props());
      await loader.idle;
      expect(image.provider, isNull);
      expect(server.requests, hasLength(1));
      loader.dispose();
    });

    test(
      'an http address is read only with spring.remote.allow-insecure',
      () async {
        server.handler = (r) => _ok('plain');
        final plain = {'background.image.location': 'http://x.test/a.png'};
        var (_, loader, image) = await start(plain);
        await loader.idle;
        expect(image.provider, isNull);
        expect(server.requests, isEmpty);
        loader.dispose();

        (_, loader, image) = await start(plain, allowInsecure: true);
        await loader.idle;
        expect(_shown(image), _bytes('plain'));
        expect(server.requests.single.allowInsecure, isTrue);
        loader.dispose();
      },
    );

    test('a prefix of the app\'s own is read through its ProtocolResolver, '
        'and cached as any other', () async {
      final cdn = FunctionProtocolResolver(
        (location, _) => location.startsWith('cdn:')
            ? ByteArrayResource(_bytes('from cdn'), description: location)
            : null,
      );
      final props = {'background.image.location': 'cdn:neon/bg.jpg'};
      final (_, loader, image) = await start(props, resolvers: [cdn]);
      expect(image.isNetwork, isTrue);
      await loader.idle;
      expect(_shown(image), _bytes('from cdn'));
      expect(server.requests, isEmpty);
      expect(await files.exists('${image.cacheFolder}/image'), isTrue);
      loader.dispose();
    });
  });

  group('timers', () {
    test(
      'a download that ends after its image went away sets no timer',
      () async {
        final timers = <Timer>[];
        await runZoned(
          () async {
            final gate = Completer<void>();
            server.handler = (r) async {
              await gate.future;
              return _ok('late');
            };
            final themes = SpringThemes({});
            final loader = ThemeImageLoader(
              themes: themes,
              files: files,
              locations: _locations(server),
              clock: () => now,
            );
            await loader.run(ApplicationArguments(const []));
            themes.load({
              'themes.extra.background.image.location': _url,
              'themes.extra.background.image.refresh': '1h',
            });
            await Future<void>.delayed(const Duration(milliseconds: 20));
            // The theme goes away while the download runs.
            themes.unload();
            gate.complete();
            await loader.idle;
            expect(timers.where((t) => t.isActive), isEmpty);
            loader.dispose();
            themes.dispose();
          },
          zoneSpecification: ZoneSpecification(
            createTimer: (self, parent, zone, duration, callback) {
              final timer = parent.createTimer(zone, duration, callback);
              if (duration >= const Duration(minutes: 1)) {
                timers.add(timer);
              }
              return timer;
            },
          ),
        );
      },
    );
  });

  group('refresh', () {
    test(
      'an old cache is read again with a conditional request and swapped',
      () async {
        server.handler = (r) => _ok('v1', etag: '"1"');
        var (_, loader, image) = await start(_props({'refresh': '1h'}));
        await loader.idle;
        expect(_shown(image), _bytes('v1'));
        loader.dispose();

        // A restart two hours later: the cache shows, the background asks.
        now = now.add(const Duration(hours: 2));
        server.requests.clear();
        server.handler = (r) => _ok('v2', etag: '"2"');
        (_, loader, image) = await start(_props({'refresh': '1h'}));
        expect(_shown(image), _bytes('v1'));
        final swaps = <ImageProvider?>[];
        image.listenable.addListener(() => swaps.add(image.provider));
        await loader.idle;
        expect(server.requests.single.headers['If-None-Match'], '"1"');
        expect(swaps, hasLength(1));
        expect(_shown(image), _bytes('v2'));
        loader.dispose();
      },
    );

    test('a 304 keeps the image and renews the cache', () async {
      server.handler = (r) => _ok('v1', etag: '"1"');
      var (_, loader, image) = await start(_props({'refresh': '1h'}));
      await loader.idle;
      loader.dispose();

      now = now.add(const Duration(hours: 2));
      server.handler = (r) => UrlAnswer(status: 304);
      (_, loader, image) = await start(_props({'refresh': '1h'}));
      final before = image.provider;
      await loader.idle;
      expect(image.provider, same(before));
      final text = await files.read<String>('${image.cacheFolder}/meta.json');
      final meta = jsonDecode(text!) as Map<String, Object?>;
      expect(meta['location'], _url);
      expect(meta['fetchedAt'], now.toIso8601String());
      loader.dispose();
    });

    test('a fresh cache is not asked; the timer asks when it is old', () async {
      server.handler = (r) => _ok('v1');
      var (_, loader, _) = await start(_props({'refresh': '1h'}));
      await loader.idle;
      loader.dispose();

      now = now.add(const Duration(minutes: 10));
      server.requests.clear();
      (_, loader, _) = await start(_props({'refresh': '1h'}));
      await loader.idle;
      expect(server.requests, isEmpty);
      loader.dispose();
    });
  });

  group('sha256', () {
    final good = _bytes('good');
    final pin = sha256Hex(good);

    test('the matching file is kept', () async {
      server.handler = (r) => _ok('good');
      final (_, loader, image) = await start(_props({'sha256': pin}));
      await loader.idle;
      expect(_shown(image), good);
      loader.dispose();
    });

    test('another file is refused and not cached', () async {
      server.handler = (r) => _ok('evil');
      final (_, loader, image) = await start(
        _props({'sha256': pin, 'fallback': 'assets/bg.jpg'}),
      );
      await loader.idle;
      expect(image.provider, isA<AssetImage>());
      expect(await files.list('spring/images/'), isEmpty);
      loader.dispose();
    });

    test('a cached file that is not the pinned one is dropped', () async {
      final image = ThemeImage(location: _url, sha256: pin);
      final bad = _bytes('bad');
      await files.write('${image.cacheFolder}/image', bad);
      await files.write(
        '${image.cacheFolder}/meta.json',
        jsonEncode({
          'location': _url,
          'sha256': sha256Hex(bad),
          'fetchedAt': now.toIso8601String(),
        }),
      );
      server.handler = (r) => UrlAnswer(status: 500);
      final (_, loader, shown) = await start(_props({'sha256': pin}));
      await loader.idle;
      expect(shown.provider, isNull);
      expect(await files.exists('${image.cacheFolder}/image'), isFalse);
      loader.dispose();
    });

    test('a changed pin or location downloads again; old folders go', () async {
      server.handler = (r) => _ok('good');
      var (_, loader, _) = await start(_props());
      await loader.idle;
      loader.dispose();
      final first = await files.list('spring/images/');
      expect(first, isNotEmpty);

      (_, loader, _) = await start(_props({'sha256': pin}));
      await loader.idle;
      final second = await files.list('spring/images/');
      expect(second, isNotEmpty);
      expect(second.toSet().intersection(first.toSet()), isEmpty);
      loader.dispose();
    });
  });
}
