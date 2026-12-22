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

const _module = 'module bytes';

final String _moduleDigest = ResourceLocations.digest(utf8.encode(_module));

ResourceLocations _locations({
  bool allowInsecure = false,
  int maxBytes = RemoteAddressPolicy.defaultMaxBytes,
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
