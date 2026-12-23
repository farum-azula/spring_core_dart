import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

final class _Answers implements UrlFetcher {
  _Answers(this.body, {this.limited = false});

  final String body;

  // Whether the body is read as a fetcher should, up to the request's
  // limit; one that ignores it is caught once the body is read.
  final bool limited;

  final requests = <UrlRequest>[];

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests.add(request);
    final bytes = utf8.encode(body);
    if (!limited) {
      return UrlAnswer(status: 200, bytes: Uint8List.fromList(bytes));
    }
    final read = await request.readBody(
      Stream.value(bytes),
      contentLength: bytes.length,
    );
    return UrlAnswer(status: 200, bytes: read);
  }
}

// A fetcher that reads at most 100 bytes of any file.
final class _Capped implements UrlFetcher {
  const _Capped();

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    final capped = UrlRequest(request.url, maxBytes: 100);
    final bytes = await capped.readBody(Stream.value(Uint8List(5000)));
    return UrlAnswer(status: 200, bytes: bytes);
  }
}

// An address a cache keeps a copy of, which tells [_onEvict] when it is to
// forget it.
final class _Kept extends UrlResource {
  const _Kept(super.url, this._onEvict);

  final void Function(Uri url) _onEvict;

  @override
  Future<void> evict() async => _onEvict(url);
}

const _module = 'module bytes';

final String _moduleDigest = ResourceLocations.digest(utf8.encode(_module));

ResourceLocations _locations({
  bool allowInsecure = false,
  int? maxBytes = RemoteAddressPolicy.defaultMaxBytes,
  UrlFetcher fetcher = const PlatformUrlFetcher(),
}) => ResourceLocations(
  DefaultResourceLoader(
    protocolResolvers: [
      InMemoryProtocolResolver('memory:', {'effects.wasm': _module}),
    ],
    urlFetcher: fetcher,
  ),
  policy: RemoteAddressPolicy(
    allowInsecure: allowInsecure,
    maxBytes: maxBytes,
  ),
);

Matcher _problems(List<Matcher> each) => isA<ResourceLocationException>()
    .having((e) => e.problems, 'problems', each);

void main() {
  group('check', () {
    test('every problem of every location is reported at once', () {
      expect(
        () => _locations().check(
          {
            'app.empty': const ResourceLocation(location: ' '),
            'app.unknown': const ResourceLocation(location: 'vault:x'),
            'app.pin': const ResourceLocation(
              location: 'memory:effects.wasm',
              sha256: 'abc',
            ),
            'app.code': const ResourceLocation(
              location: 'memory:effects.wasm',
            ),
            'app.plain': const ResourceLocation(
              location: 'http://themes.lan/a.yml',
            ),
          },
          pinned: {'app.code'},
        ),
        throwsA(
          _problems([
            contains('app.empty has no location'),
            contains('nothing reads app.unknown (vault:x)'),
            contains('app.pin.sha256 is not a SHA-256'),
            contains('app.code comes from outside the build'),
            allOf(
              contains('not secure'),
              contains('http://themes.lan/a.yml (app.plain)'),
            ),
          ]),
        ),
      );
    });

    test('a location in the build needs no pin', () {
      expect(ResourceLocations.isInTheBuild('resources:a.wasm'), isTrue);
      expect(ResourceLocations.isInTheBuild('package:a/a.wasm'), isTrue);
      expect(ResourceLocations.isInTheBuild('https://x/a.wasm'), isFalse);
      expect(
        () => ResourceLocations(DefaultResourceLoader()).check(
          {'app.code': const ResourceLocation(location: 'resources:a.wasm')},
          pinned: {'app.code'},
        ),
        returnsNormally,
      );
    });

    test('allowed insecure addresses pass, and a warning lists them', () {
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen(records.add);
      addTearDown(stop);
      _locations(allowInsecure: true).check({
        'app.plain': const ResourceLocation(location: 'http://themes.lan/a'),
      });
      expect(
        records.map((r) => r.message),
        contains(contains('http://themes.lan/a (app.plain)')),
      );
    });
  });

  group('reading', () {
    test('a pinned location is read when its content matches', () async {
      final bytes = await _locations().readAsBytes(
        ResourceLocation(
          location: 'memory:effects.wasm',
          sha256: _moduleDigest,
        ),
        property: 'spring.ffi.modules.effects',
        pinned: true,
      );
      expect(utf8.decode(bytes), _module);
    });

    test('other content is refused, naming both digests', () async {
      final other = 'f' * 64;
      await expectLater(
        _locations().readAsBytes(
          ResourceLocation(location: 'memory:effects.wasm', sha256: other),
          property: 'spring.ffi.modules.effects',
        ),
        throwsA(
          _problems([
            allOf(contains(_moduleDigest), contains(other)),
          ]),
        ),
      );
    });

    test('code without a pin is refused, naming the digest to pin', () {
      expect(
        () => _locations().verify(
          utf8.encode(_module),
          const ResourceLocation(location: 'memory:effects.wasm'),
          property: 'spring.ffi.modules.effects',
          pinned: true,
        ),
        throwsA(
          _problems([
            allOf(
              contains('spring.ffi.modules.effects.sha256'),
              contains(_moduleDigest),
            ),
          ]),
        ),
      );
    });

    test('data without a pin is read as it is', () async {
      final text = await _locations().readAsString(
        const ResourceLocation(location: 'memory:effects.wasm'),
        property: 'app.data',
      );
      expect(text, _module);
    });

    test('an address is read as one of the configuration', () async {
      final fetcher = _Answers('theme');
      final text = await _locations(fetcher: fetcher).readAsString(
        const ResourceLocation(location: 'https://cdn.example.com/a.yml'),
        property: 'app.theme',
      );
      expect(text, 'theme');
      expect(fetcher.requests.single.configured, isTrue);
      expect(fetcher.requests.single.allowInsecure, isFalse);
    });

    test('an address is read up to spring.remote.max-size, the limit going '
        'with the request', () async {
      final fetcher = _Answers('theme', limited: true);
      await expectLater(
        _locations(fetcher: fetcher, maxBytes: 4).readAsBytes(
          const ResourceLocation(location: 'https://cdn.example.com/a.yml'),
          property: 'app.theme',
        ),
        throwsA(
          _problems([
            allOf(
              contains('app.theme (https://cdn.example.com/a.yml)'),
              contains('larger than 4 bytes'),
              contains('spring.remote.max-size'),
            ),
          ]),
        ),
      );
      expect(fetcher.requests.single.maxBytes, 4);
    });

    test("a feature's smaller limit wins, named by its property", () async {
      final fetcher = _Answers('theme', limited: true);
      await expectLater(
        _locations(fetcher: fetcher, maxBytes: 1000).readAsBytes(
          const ResourceLocation(location: 'https://cdn.example.com/a.yml'),
          property: 'app.theme',
          maxBytes: 3,
          maxSizeProperty: 'app.theme-max-size',
        ),
        throwsA(
          _problems([
            allOf(
              contains('larger than 3 bytes'),
              contains('app.theme-max-size'),
            ),
          ]),
        ),
      );
      expect(fetcher.requests.single.maxBytes, 3);
    });

    test('without a limit a location is read whole, up to that of the '
        'feature', () async {
      final fetcher = _Answers('theme', limited: true);
      final locations = _locations(fetcher: fetcher, maxBytes: null);
      Future<Uint8List> read(int? maxBytes) => locations.readAsBytes(
        const ResourceLocation(location: 'https://cdn.example.com/a.yml'),
        property: 'app.theme',
        maxBytes: maxBytes,
        maxSizeProperty: 'app.theme-max-size',
      );
      for (final none in [null, -1]) {
        final bytes = await read(none);
        expect(bytes, hasLength(5));
        expect(fetcher.requests.last.maxBytes, isNull);
      }
      await expectLater(
        read(3),
        throwsA(_problems([contains('the most app.theme-max-size allows')])),
      );
    });

    test("a limit of the client's own is named as such", () async {
      await expectLater(
        _locations(fetcher: const _Capped()).readAsBytes(
          const ResourceLocation(location: 'https://cdn.example.com/a.yml'),
          property: 'app.theme',
        ),
        throwsA(
          _problems([
            equals(
              'app.theme (https://cdn.example.com/a.yml) is larger than 100 '
              'bytes, the most its client allows',
            ),
          ]),
        ),
      );
    });

    test(
      'a location the fetcher does not limit is checked once read',
      () async {
        await expectLater(
          _locations(fetcher: _Answers('theme'), maxBytes: 4).readAsBytes(
            const ResourceLocation(location: 'https://cdn.example.com/a.yml'),
            property: 'app.theme',
          ),
          throwsA(_problems([contains('larger than 4 bytes')])),
        );
        await expectLater(
          _locations(maxBytes: 4).readAsBytes(
            const ResourceLocation(location: 'memory:effects.wasm'),
            property: 'app.effects',
          ),
          throwsA(_problems([contains('larger than 4 bytes')])),
        );
      },
    );

    test('an insecure address is refused unless it is allowed', () {
      const plain = ResourceLocation(location: 'http://themes.lan/a.yml');
      expect(
        () => _locations().resource(plain, property: 'app.theme'),
        throwsA(_problems([contains('spring.remote.allow-insecure')])),
      );
      final resource = _locations(
        allowInsecure: true,
      ).resource(plain, property: 'app.theme');
      expect(resource, isA<UrlResource>());
      expect((resource as UrlResource).allowInsecure, isTrue);
    });
  });

  group('evict', () {
    ResourceLocations locationsOf(void Function(Uri url) onEvict) =>
        ResourceLocations(
          DefaultResourceLoader(
            protocolResolvers: [
              FunctionProtocolResolver(
                (location, loader) => location.startsWith('https:')
                    ? _Kept(Uri.parse(location), onEvict)
                    : null,
              ),
            ],
          ),
        );

    test('has the cache that keeps an address forget it, unless the location '
        'is pinned', () async {
      final evicted = <Uri>[];
      final locations = locationsOf(evicted.add);
      const address = 'https://cdn.example.com/rates.json';
      await locations.evict(const ResourceLocation(location: ' $address '));
      await locations.evict(
        ResourceLocation(location: address, sha256: _moduleDigest),
      );
      expect(evicted, [Uri.parse(address)]);
    });

    test('does nothing for a location that no cache keeps', () async {
      for (final location in [
        'memory:effects.wasm',
        'https://cdn.example.com/rates.json',
        'vault:rates.json',
        '',
      ]) {
        await _locations().evict(ResourceLocation(location: location));
      }
    });

    test('logs a copy that cannot be removed, its address masked', () async {
      final records = <SpringLogRecord>[];
      addTearDown(SpringLog.listen(records.add));
      final locations = locationsOf((_) => throw StateError('disk'));
      await locations.evict(
        const ResourceLocation(
          location: 'https://ada:pass@cdn.example.com/rates.json',
        ),
      );
      expect(
        records.single.message,
        allOf(contains('cdn.example.com/rates.json'), contains('disk')),
      );
      expect(records.single.message, isNot(contains('pass')));
    });
  });

  group('binding', () {
    Binder binder(Map<String, Object> properties) => Binder(
      StandardEnvironment(systemEnvironment: {})
        ..propertySources.addFirst(MapPropertySource('test', properties)),
      introspector: Introspector(
        introspections: bootPropertiesBeans.introspections,
      ),
    );

    test('a plain value is a location without a pin', () {
      final location = binder({
        'app.logo': 'https://cdn.example.com/logo.png',
      }).bind('app.logo', const ClassType<ResourceLocation>()).get();
      expect(
        location,
        const ResourceLocation(location: 'https://cdn.example.com/logo.png'),
      );
    });

    test('a block gives the location and its pin', () {
      final location = binder({
        'app.logo.location': 'https://cdn.example.com/logo.png',
        'app.logo.sha256': _moduleDigest,
      }).bind('app.logo', const ClassType<ResourceLocation>()).get();
      expect(
        location,
        ResourceLocation(
          location: 'https://cdn.example.com/logo.png',
          sha256: _moduleDigest,
        ),
      );
    });
  });
}
