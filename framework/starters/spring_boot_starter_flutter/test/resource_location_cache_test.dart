// A location read through the `resourceLocations` bean (a 3D model, a
// WebAssembly module, an A2UI catalog, a property of the application) comes
// from the download cache, as every address of the resource loader does
// (spring.flutter.resources.cache): downloaded once, read offline later.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

class _Server implements UrlFetcher {
  Uint8List file = Uint8List(5);
  bool offline = false;
  int requests = 0;

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests++;
    if (offline) {
      throw Exception('no network');
    }
    final bytes = await request.readBody(Stream.value(file));
    return UrlAnswer(status: 200, bytes: bytes);
  }
}

const _address = 'https://cdn.example.com/models/shop.glb';

void main() {
  late InMemoryCacheStore store;
  late _Server server;

  setUp(() {
    store = InMemoryCacheStore();
    server = _Server();
  });

  // A start of the application on the same device.
  Future<void> start(
    Future<void> Function(ResourceLocations locations) body, {
    List<String> properties = const [],
  }) => const ApplicationContextRunner()
      .withAutoConfiguration(springBootStarterFlutterAutoConfiguration)
      .withBean<FileStore>(InMemoryFileStore.new)
      .withBean<CacheStore>(() => store)
      .withBean<UrlFetcher>(() => server)
      .withPropertyValues(properties)
      .runAsync((context) async {
        expect(context.startupFailure, isNull);
        await body(context.getBean<ResourceLocations>());
      });

  Future<Uint8List> read(
    ResourceLocations locations, {
    String? sha256,
    int? maxBytes,
  }) => locations.readAsBytes(
    ResourceLocation(location: _address, sha256: sha256),
    property: 'app.shop',
    maxBytes: maxBytes,
    maxSizeProperty: 'app.shop.max-size',
  );

  test('a location is downloaded once, then read from the kept copy at the '
      'next starts, offline too', () async {
    for (final offline in [false, false, true]) {
      server.offline = offline;
      await start((locations) async {
        final bytes = await read(locations);
        expect(bytes, hasLength(5));
      });
    }
    expect(server.requests, 1);
  });

  test('a new pin downloads the new file: the kept copy is of the version '
      'before', () async {
    await start((locations) async {
      await read(locations, sha256: ResourceLocations.digest(server.file));
    });
    server.file = Uint8List.fromList([1, 2, 3]);
    final pin = ResourceLocations.digest(server.file);
    for (final offline in [false, true]) {
      server.offline = offline;
      await start((locations) async {
        final bytes = await read(locations, sha256: pin.toUpperCase());
        expect(bytes, [1, 2, 3]);
      });
    }
    expect(server.requests, 2);
  });

  test('a copy that turns out to be another file is asked for again once it '
      'is forgotten; a pinned one stays', () async {
    server.file = Uint8List.fromList('{"error": "moved"}'.codeUnits);
    final pin = ResourceLocations.digest(server.file);
    await start((locations) async {
      await read(locations);
      await locations.evict(ResourceLocation(location: _address, sha256: pin));
      await read(locations);
      expect(server.requests, 1);
      await locations.evict(const ResourceLocation(location: _address));
    });
    server.file = Uint8List.fromList([1, 2, 3]);
    await start((locations) async {
      final bytes = await read(locations);
      expect(bytes, [1, 2, 3]);
    });
    expect(server.requests, 2);
  });

  test('two readers at once, each up to its own limit', () async {
    server.file = Uint8List(3000);
    final tooLarge = throwsA(
      isA<ResourceLocationException>().having(
        (e) => e.problems.single,
        'problem',
        'app.shop ($_address) is larger than 1000 bytes, the most '
            'app.shop.max-size allows',
      ),
    );
    await start((locations) async {
      final small = expectLater(read(locations, maxBytes: 1000), tooLarge);
      final large = await read(locations);
      expect(large, hasLength(3000));
      await small;
    });
    // Kept now, and no copy for the reader with the smaller limit: the
    // server may have a smaller file.
    await start((locations) async {
      await expectLater(read(locations, maxBytes: 1000), tooLarge);
    });
    expect(server.requests, 3);
    server.file = Uint8List(900);
    await start((locations) async {
      final smaller = await read(locations, maxBytes: 1000);
      expect(smaller, hasLength(900));
    });
    expect(server.requests, 4);
  });

  test('an application of tests without files reads every time', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterFlutterAutoConfiguration)
        .withBean<UrlFetcher>(() => server)
        .runAsync((context) async {
          final locations = context.getBean<ResourceLocations>();
          final bytes = await read(locations);
          expect(bytes, hasLength(5));
        });
    expect(server.requests, 1);
  });
}
