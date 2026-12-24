// The resources downloaded and kept (spring.flutter.resources.cache): read
// from the app's files once kept, across starts too, asked again in the
// background past their age; their limit over their own folder
// (spring.flutter.resources.cache.max-size); ResourceImage and ResourceView.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/files/local_file_store.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

// A 1x1 PNG.
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  ),
);

// A server of one file, its ETag the version of its content.
class _Server implements UrlFetcher {
  _Server(this.body);

  List<int> body;
  String type = 'image/png';
  var version = 1;
  final requests = <UrlRequest>[];

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests.add(request);
    final etag = '"v$version"';
    if (request.headers['If-None-Match'] == etag) {
      return UrlAnswer(status: 304, headers: {'ETag': etag});
    }
    return UrlAnswer(
      status: 200,
      headers: {'ETag': etag, 'Content-Type': type},
      bytes: Uint8List.fromList(body),
    );
  }
}

// A server of a file for one user, unchanged when asked again.
class _PrivateServer implements UrlFetcher {
  _PrivateServer(this.body);

  final List<int> body;
  int requests = 0;

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests++;
    return request.headers.containsKey('If-None-Match')
        ? UrlAnswer(status: 304)
        : UrlAnswer(
            status: 200,
            headers: const {'ETag': '"v1"', 'Cache-Control': 'private'},
            bytes: Uint8List.fromList(body),
          );
  }
}

// A server that answers after a turn of the event loop, read up to the limit
// of the request and to one of the fetcher's own ([most]).
class _SlowServer implements UrlFetcher {
  _SlowServer(this.body, {this.most});

  final List<int> body;
  final int? most;
  final requests = <UrlRequest>[];

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests.add(request);
    if (requests.length > 5) {
      throw StateError('asked again and again');
    }
    await Future<void>.delayed(Duration.zero);
    final own = UrlRequest(request.url, maxBytes: most);
    final bytes = await own.readBody(Stream.value(body));
    request.checkSize(bytes.length);
    return UrlAnswer(status: 200, bytes: bytes);
  }
}

// A server whose next answer, decided when it is asked, waits for a gate.
class _GatedServer extends _Server {
  _GatedServer(super.body);

  Completer<void>? gate;

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    final waited = gate;
    gate = null;
    final answer = await super.fetch(request);
    await waited?.future;
    return answer;
  }
}

// A store whose disk is full, or whose files cannot be read or are slow.
class _FailingStore implements CacheStore {
  _FailingStore(this.inner);

  final CacheStore inner;
  bool writes = true;
  bool reads = true;

  // What the next read of a resource's bytes (or of the index) waits for,
  // once it has them, and the next writing of them.
  Completer<void>? readGate;
  Completer<void>? writeGate;

  // What the next deletion waits for, before it deletes and once it has,
  // the next look into a folder, and the next measuring of a file, once it
  // has its size.
  Completer<void>? deleteGate;
  Completer<void>? deletedGate;
  Completer<void>? listGate;
  Completer<void>? sizeGate;

  // The files that can be neither measured nor deleted.
  final Set<String> stuck = {};

  // The files it was asked to delete.
  final List<String> deleted = [];

  // How often it was asked what is in a folder.
  int lists = 0;

  Never _fails() => throw StateError('No space left on device');

  @override
  Future<Uint8List?> read(String path) async {
    final bytes = reads ? await inner.read(path) : _fails();
    if (readGate case final gate? when !path.endsWith('/meta.json')) {
      readGate = null;
      await gate.future;
    }
    return bytes;
  }

  @override
  Future<void> write(String path, List<int> bytes) async {
    if (writeGate case final gate? when path.endsWith('/data')) {
      writeGate = null;
      await gate.future;
    }
    writes ? await inner.write(path, bytes) : _fails();
  }

  @override
  Future<void> delete(String path) async {
    deleted.add(path);
    final gate = deleteGate;
    deleteGate = null;
    await gate?.future;
    writes && !stuck.contains(path) ? await inner.delete(path) : _fails();
    final after = deletedGate;
    deletedGate = null;
    await after?.future;
  }

  @override
  Future<List<String>> list(String path) async {
    lists++;
    final gate = listGate;
    listGate = null;
    await gate?.future;
    return reads ? await inner.list(path) : _fails();
  }

  @override
  Future<int?> size(String path) async {
    final size = reads && !stuck.contains(path)
        ? await inner.size(path)
        : _fails();
    final gate = sizeGate;
    sizeGate = null;
    await gate?.future;
    return size;
  }
}

// Has [read] done, and the memory collected that nothing holds after it.
Future<void> _collectAfter(Future<void> Function() read) async {
  final before = WeakReference(Uint8List(1024));
  await read();
  final after = WeakReference(Uint8List(1024));
  for (var i = 0; before.target != null || after.target != null; i++) {
    expect(i, lessThan(1000));
    Uint8List(16 * 1024 * 1024)[i] = 1;
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  final uri = Uri.parse('https://cdn.test/covers/dune.png');
  late InMemoryCacheStore store;
  late _Server server;
  var now = DateTime.utc(2026, 11, 16, 12);

  ResourceCache cache({
    FlutterResourcesCacheProperties properties =
        const FlutterResourcesCacheProperties(),
    CacheStore? over,
  }) => ResourceCache(
    store: over ?? store,
    properties: properties,
    clock: () => now,
    fetcher: server,
  );

  setUp(() {
    store = InMemoryCacheStore();
    server = _Server(_png);
    now = DateTime.utc(2026, 11, 16, 12);
  });

  group('ResourceCache', () {
    test('downloaded once, then read from the store, across starts', () async {
      final resource = cache().resource(uri);
      expect(resource.version, isNull, reason: 'not read yet');
      expect(await resource.readAsBytes(), _png);
      expect(resource.contentType, 'image/png');
      expect(resource.version, isNotNull);
      expect(server.requests, hasLength(1));
      // Another start: nothing in memory, all from the store.
      final again = cache().resource(uri);
      expect(await again.readAsBytes(), _png);
      expect(again.version, resource.version);
      expect(server.requests, hasLength(1), reason: 'no network');
    });

    test('past its age: read as kept, asked again in the background', () async {
      await cache().resource(uri).readAsBytes();
      now = now.add(const Duration(days: 8));
      final later = cache();
      final resource = later.resource(uri);
      expect(await resource.readAsBytes(), _png, reason: 'at once, as kept');
      await pumpEventQueue();
      expect(server.requests, hasLength(2));
      expect(server.requests.last.headers['If-None-Match'], '"v1"');
      expect(resource.fetchedAt, now, reason: 'a 304 renews it');
    });

    test('a changed file replaces the kept one when asked again', () async {
      final resource = cache().resource(uri);
      await resource.readAsBytes();
      final before = resource.version;
      server
        ..body = utf8.encode('another picture')
        ..version = 2;
      await resource.refresh();
      expect(await resource.readAsBytes(), utf8.encode('another picture'));
      expect(resource.version, isNot(before));
      expect(
        await cache().resource(uri).readAsBytes(),
        utf8.encode('another picture'),
      );
    });

    test('a pinned file is not asked again while it is the kept one', () async {
      CachedResource pinned() {
        final resource = cache().resource(uri) as UrlResource;
        final pin = ResourceLocations.digest(_png);
        return resource.asConfigured(sha256: pin) as CachedResource;
      }

      await pinned().readAsBytes();
      // The file of the application's next version, at the same address.
      server
        ..body = utf8.encode('another picture')
        ..version = 2;
      now = now.add(const Duration(days: 8));
      for (var start = 0; start < 2; start++) {
        final bytes = await pinned().readAsBytes();
        expect(bytes, _png);
        await pumpEventQueue();
      }
      expect(server.requests, hasLength(1));
    });

    test('a download the fetcher itself stops fails, asked once', () async {
      final slow = _SlowServer(Uint8List(5000), most: 1000);
      final kept = ResourceCache(store: store, fetcher: slow);
      final resource = kept.resource(uri);
      for (final read in [resource.readAsBytes, resource.refresh]) {
        slow.requests.clear();
        await expectLater(read(), throwsA(isA<DataBufferLimitException>()));
        expect(slow.requests, hasLength(1));
      }
    });

    test('readers at once each get what their own limit allows', () async {
      final slow = _SlowServer(Uint8List(5000));
      final kept = ResourceCache(store: store, fetcher: slow);
      final resource = kept.resource(uri);
      final limited = (resource as UrlResource).asConfigured(maxBytes: 1000);
      final tooLarge = expectLater(
        limited.readAsBytes(),
        throwsA(isA<DataBufferLimitException>()),
      );
      final refreshed = resource.refresh();
      final read = resource.readAsBytes();
      await refreshed;
      final bytes = await read;
      expect(bytes, hasLength(5000));
      await tooLarge;
      expect(slow.requests, hasLength(2), reason: 'the unlimited share one');
      expect(await kept.size(), greaterThanOrEqualTo(5000));
    });

    test('a file beside a kept one has the address it has without the '
        'cache', () async {
      final kept = cache(
        properties: const FlutterResourcesCacheProperties(
          locations: [
            ResourceCacheLocation(pattern: '**/live/**', enabled: false),
          ],
        ),
      ).resource(uri);
      for (final path in ['/ocean.jpg', 'ocean.jpg', '../ocean.jpg']) {
        final beside = kept.createRelative(path);
        expect(beside.uri, UrlResource(uri).createRelative(path).uri);
        expect(beside, isA<CachedResource>());
      }
      final live = kept.createRelative('live/ocean.jpg');
      expect(
        live,
        isNot(isA<CachedResource>()),
        reason: 'a rule leaves it out',
      );
    });

    test('bytes that do not match their digest are downloaded again', () async {
      await cache().resource(uri).readAsBytes();
      final data = (await store.list(ResourceCache.root)).firstWhere(
        (path) => path.endsWith('/data'),
      );
      await store.write(data, utf8.encode('broken'));
      expect(await cache().resource(uri).readAsBytes(), _png);
      expect(server.requests, hasLength(2));
    });

    test('rules by address: not kept, or an age of their own', () async {
      final ruled = cache(
        properties: const FlutterResourcesCacheProperties(
          locations: [
            ResourceCacheLocation(
              pattern: 'https://api.test/**',
              enabled: false,
            ),
            ResourceCacheLocation(
              pattern: 'https://cdn.test/covers/*',
              maxAge: Duration(days: 30),
            ),
          ],
        ),
      );
      expect(ruled.keeps(Uri.parse('https://api.test/v1/match/1')), isFalse);
      expect(ruled.keeps(uri), isTrue);
      expect(ruled.maxAgeOf(uri), const Duration(days: 30));
      expect(
        ruled.maxAgeOf(Uri.parse('https://cdn.test/items/blink.png')),
        const Duration(days: 7),
      );
      expect(ruled.keeps(Uri.parse('asset:assets/a.png')), isFalse);
      expect(
        cache(
          properties: const FlutterResourcesCacheProperties(enabled: false),
        ).keeps(uri),
        isFalse,
      );
    });

    test('evict, clear, size', () async {
      final kept = cache();
      final resource = kept.resource(uri);
      await resource.readAsBytes();
      expect(await kept.size(), greaterThan(_png.length));
      await resource.evict();
      expect(await store.list(ResourceCache.root), isEmpty);
      await resource.readAsBytes();
      await kept.clear();
      expect(await kept.size(), 0);
    });

    group('what was asked for before evict or clear is not kept after it:', () {
      late _GatedServer gated;

      // The cache with a kept file of the first version, past its age, and
      // the server with the second.
      Future<(ResourceCache, CachedResource)> kept({
        bool changed = true,
      }) async {
        server = gated = _GatedServer(utf8.encode('one'));
        final files = cache();
        final resource = files.resource(uri);
        await resource.readAsBytes();
        now = now.add(const Duration(days: 8));
        if (changed) {
          gated
            ..body = utf8.encode('two')
            ..version = 2;
        }
        return (files, resource);
      }

      Future<void> forget(ResourceCache files, {required bool all}) =>
          all ? files.clear() : files.evict(uri);

      for (final all in [false, true]) {
        for (final changed in [false, true]) {
          test(
            'an answer that ${changed ? 'brings a file' : 'says "unchanged"'}'
            '${all ? ', clear' : ''}',
            () async {
              final (files, resource) = await kept(changed: changed);
              final gate = gated.gate = Completer<void>();
              expect(await resource.readAsString(), 'one');
              await pumpEventQueue();
              expect(gated.requests, hasLength(2), reason: 'asked again');
              await forget(files, all: all);
              expect(await store.list(''), isEmpty);
              gate.complete();
              await pumpEventQueue();
              expect(await store.list(''), isEmpty);

              gated
                ..body = utf8.encode('three')
                ..version = 3;
              expect(await resource.readAsString(), 'three');
              expect(
                gated.requests.last.headers,
                isNot(contains('If-None-Match')),
              );
            },
          );
        }
      }

      test('a reader waiting for it has it, the next one a new one', () async {
        final (files, resource) = await kept();
        final gate = gated.gate = Completer<void>();
        final refreshed = resource.refresh();
        await pumpEventQueue();
        await files.evict(uri);
        gated
          ..body = utf8.encode('three')
          ..version = 3;
        final next = files.resource(uri);
        expect(await next.readAsString(), 'three');
        gate.complete();
        await refreshed;
        expect(
          await next.readAsString(),
          'three',
          reason: 'the late one is old',
        );
        expect(await cache().resource(uri).readAsString(), 'three');
        expect(gated.requests, hasLength(3));
      });

      for (final all in [false, true]) {
        test('a file that is being written${all ? ', clear' : ''}', () async {
          await kept();
          final slow = _FailingStore(store);
          final files = cache(over: slow);
          final resource = files.resource(uri);
          final gate = slow.writeGate = Completer<void>();
          final refreshed = resource.refresh();
          await pumpEventQueue();
          final forgotten = forget(files, all: all);
          await pumpEventQueue();
          gate.complete();
          await (refreshed, forgotten).wait;
          expect(await store.list(''), isEmpty);
          gated
            ..body = utf8.encode('three')
            ..version = 3;
          expect(await resource.readAsString(), 'three');
        });
      }

      test('a file read while it is being deleted', () async {
        await kept();
        final slow = _FailingStore(store);
        final files = cache(over: slow);
        final gate = slow.deleteGate = Completer<void>();
        final forgotten = files.evict(uri);
        final reading = files.resource(uri).readAsString();
        await pumpEventQueue();
        gate.complete();
        await forgotten;
        expect(await reading, 'two');
        expect(await cache().resource(uri).readAsString(), 'two');
        expect(gated.requests, hasLength(2));
      });

      test('a file read while all are being deleted, which no reader waits '
          'for', () async {
        await kept();
        final slow = _FailingStore(store);
        final files = cache(over: slow);
        final gate = slow.deleteGate = Completer<void>();
        final forgotten = files.clear();
        final resource = files.resource(uri);
        expect(await resource.readAsString(), 'two');
        gate.complete();
        await forgotten;
        expect(await store.list(''), isEmpty);
        expect(await resource.readAsString(), 'two');
        expect(gated.requests, hasLength(2), reason: 'kept for the run');
        final cover = files.resource(Uri.parse('https://cdn.test/a.png'));
        await cover.readAsBytes();
        expect(await store.list(''), hasLength(2), reason: 'as before');
      });

      test('a file that a reader was reading', () async {
        await kept();
        final slow = _FailingStore(store);
        final files = cache(over: slow);
        final resource = files.resource(uri);
        final gate = slow.readGate = Completer<void>();
        final reading = resource.readAsString();
        await pumpEventQueue();
        await files.evict(uri);
        gate.complete();
        await reading;
        expect(await resource.readAsString(), 'two');
      });
    });

    test(
      'evict says when the store fails, and the file is read anew',
      () async {
        final failing = _FailingStore(store);
        final files = cache(over: failing);
        final resource = files.resource(uri);
        await resource.readAsBytes();
        failing.writes = false;
        await expectLater(resource.evict(), throwsStateError);
        failing.writes = true;
        await resource.evict();
        expect(await store.list(''), isEmpty);
        await resource.readAsBytes();
        expect(server.requests, hasLength(2));
      },
    );

    test('past max-size the least recently used go; what another cache '
        'keeps in the store does not count', () async {
      final solaris = Uri.parse('https://cdn.test/covers/solaris.png');
      await cache().resource(uri).readAsBytes();
      final one = await cache().size();
      await store.delete(ResourceCache.root);
      const profiles = 'spring/caches/profiles/p.json';
      await store.write(profiles, List.filled(one * 4, 1));
      final limited = cache(
        properties: FlutterResourcesCacheProperties(
          maxSize: DataSize.ofBytes(one * 3 ~/ 2),
        ),
      );
      await limited.resource(uri).readAsBytes();
      await limited.resource(solaris).readAsBytes();
      await limited.close();
      expect(await store.read(profiles), hasLength(one * 4));
      server.requests.clear();
      await cache().resource(solaris).readAsBytes();
      expect(server.requests, isEmpty, reason: 'the last one is kept');
      await cache().resource(uri).readAsBytes();
      expect(server.requests, hasLength(1), reason: 'the first one went');
    });

    test('no read or download asks the store what it has, which takes a '
        'browser the longer the more is kept', () async {
      final counted = _FailingStore(store);
      await cache(over: counted).resource(uri).readAsBytes();
      final resource = cache(over: counted).resource(uri);
      await resource.readAsBytes();
      server.version = 2;
      await resource.refresh();
      expect(server.requests, hasLength(2));
      expect(counted.lists, 0);
    });

    test('a copy whose meta is damaged is kept anew', () async {
      await cache().resource(uri).readAsBytes();
      final path = (await store.list('')).firstWhere(
        (path) => path.endsWith('/meta.json'),
      );
      await store.write(path, utf8.encode('{"source'));
      for (var i = 0; i < 2; i++) {
        expect(await cache().resource(uri).readAsBytes(), _png);
        expect(server.requests, hasLength(2));
      }
    });

    test('a file beside the kept one is one of the folder only', () async {
      await cache().resource(uri).readAsBytes();
      await store.write('spring/other', [1]);
      final path = (await store.list('')).firstWhere(
        (path) => path.endsWith('/meta.json'),
      );
      final meta = jsonDecode(utf8.decode((await store.read(path))!)) as Map;
      meta['older'] = ['../../other'];
      await store.write(path, utf8.encode(jsonEncode(meta)));
      expect(await cache().resource(uri).readAsBytes(), _png);
      expect(server.requests, hasLength(2), reason: 'no meta of ours');
      expect(await store.read('spring/other'), [1]);
    });

    group('a file that cannot go to the disk is downloaded once in a run:', () {
      final model = Uri.parse('https://cdn.test/hero.glb');

      Future<void> readTwice(ResourceCache files) async {
        for (var i = 0; i < 2; i++) {
          await _collectAfter(() async {
            final bytes = await files.resource(model).readAsBytes();
            expect(bytes, hasLength(5000));
          });
        }
      }

      test('one larger than max-size, which leaves the others there', () async {
        final files = cache(
          properties: FlutterResourcesCacheProperties(
            maxSize: DataSize.ofBytes(5000),
          ),
        );
        await files.resource(uri).readAsBytes();
        final before = await store.list('');
        expect(before, isNotEmpty);
        server.body = List.filled(5000, 1);
        await readTwice(files);
        expect(server.requests, hasLength(2));
        expect(await store.list(''), before);
        await files.resource(uri).readAsBytes();
        expect(server.requests, hasLength(2));
      });

      test(
        'one that has grown past max-size, which is not there any more',
        () async {
          final files = cache(
            properties: FlutterResourcesCacheProperties(
              maxSize: DataSize.ofBytes(5000),
            ),
          );
          final resource = files.resource(model);
          await resource.readAsBytes();
          server
            ..body = List.filled(5000, 1)
            ..version = 2;
          await resource.refresh();
          expect(await store.list(''), isEmpty);
          await readTwice(files);
          expect(server.requests, hasLength(2));
        },
      );

      test('one that a full disk refuses', () async {
        server.body = List.filled(5000, 1);
        await readTwice(cache(over: _FailingStore(store)..writes = false));
        expect(server.requests, hasLength(1));
      });
    });

    test('a player gets the network address the first time, the kept file '
        'after', () async {
      final kept = cache();
      final clip = kept.resource(Uri.parse('https://cdn.test/clip.mp4'));
      expect(await clip.playableUri(), Uri.parse('https://cdn.test/clip.mp4'));
      await pumpEventQueue();
      expect(server.requests, hasLength(1), reason: 'kept in the background');
      // An InMemoryCacheStore has no files: the address stays.
      expect(await clip.filePath(), isNull);
    });

    test('a web page that answers for a file of another kind is given, not '
        'kept', () async {
      const page = '<html><body>Not here yet</body></html>';
      final model = Uri.parse('https://cdn.test/models/shop.glb');
      server
        ..body = utf8.encode(page)
        ..type = 'text/html; charset=utf-8';
      final before = await cache().resource(model).readAsString();
      expect(before, page);
      expect(await store.list(ResourceCache.root), isEmpty);
      server
        ..body = [1, 2, 3]
        ..type = 'model/gltf-binary'
        ..version = 2;
      expect(await cache().resource(model).readAsBytes(), [1, 2, 3]);
      // The page of a sign-in portal does not take the kept file's place.
      server
        ..body = utf8.encode(page)
        ..type = 'text/html'
        ..version = 3;
      now = now.add(const Duration(days: 8));
      expect(await cache().resource(model).readAsBytes(), [1, 2, 3]);
      await pumpEventQueue();
      expect(await cache().resource(model).readAsBytes(), [1, 2, 3]);
    });

    test('a page that an earlier version kept for a file is downloaded '
        'anew', () async {
      await cache().resource(uri).readAsBytes();
      final page = utf8.encode('<p>Sign in</p>');
      for (final path in await store.list(ResourceCache.root)) {
        if (path.endsWith('/meta.json')) {
          final text = await store.read(path);
          final meta = jsonDecode(utf8.decode(text!)) as Map<String, Object?>;
          final kept = {
            ...meta,
            'sha256': ResourceLocations.digest(page),
            'size': page.length,
            'contentType': 'text/html',
          };
          await store.write(path, utf8.encode(jsonEncode(kept)));
        } else {
          await store.write(path, page);
        }
      }
      expect(await cache().resource(uri).readAsBytes(), _png);
      expect(server.requests, hasLength(2));
    });

    test('a file is kept though its server calls it a web page', () async {
      server.type = 'text/html';
      for (final (index, (name, body)) in [
        ('cover.png', _png),
        ('items.json', utf8.encode('[1, 2]')),
        ('chart.svg', utf8.encode(' <svg viewBox="0 0 1 1"/>')),
        ('feed.xml', utf8.encode('\ufeff<?xml version="1.0"?><feed/>')),
      ].indexed) {
        server.body = body;
        final file = Uri.parse('https://cdn.test/$name');
        await cache().resource(file).readAsBytes();
        expect(await cache().resource(file).readAsBytes(), body, reason: name);
        expect(server.requests, hasLength(index + 1), reason: name);
      }
    });

    test('a resource says the media type of the answer it gave, kept or '
        'not', () async {
      final page = utf8.encode('\ufeff\n<!DOCTYPE html><p>Not here yet</p>');
      server
        ..body = page
        ..type = 'text/html';
      final cover = cache().resource(uri);
      await cover.readAsBytes();
      expect(await store.list(ResourceCache.root), isEmpty);
      expect(cover.contentType, 'text/html');
      expect(cover.version, isNotNull);
      expect(cover.fetchedAt, now);
      // The file is there again.
      server
        ..body = _png
        ..type = 'image/png'
        ..version = 2;
      await cover.readAsBytes();
      expect(cover.contentType, 'image/png');
      // A page that answers when it is asked again says nothing of it.
      server
        ..body = page
        ..type = 'text/html'
        ..version = 3;
      await cover.refresh();
      expect(cover.contentType, 'image/png');
      await cover.evict();
      expect(cover.contentType, isNull);
      await cover.refresh();
      expect(cover.contentType, 'text/html');
      await cover.evict();
      expect(cover.contentType, isNull);
    });

    test('a web page is kept as the file it is', () async {
      server
        ..body = utf8.encode('<p>Help</p>')
        ..type = 'text/html';
      for (final path in [
        'help.html',
        'help',
        'help/',
        'help.php?page=2',
        'terms/v2.1',
        'terms.do',
        'articles/Node.js',
        'guides/README.md',
        'bin',
        '%E9t%E9.html',
      ]) {
        final help = Uri.parse('https://docs.test/$path');
        await cache().resource(help).readAsBytes();
        final asked = server.requests.length;
        await cache().resource(help).readAsBytes();
        expect(server.requests, hasLength(asked), reason: path);
      }
    });

    test('a page is no file at an address whose name is not UTF-8', () async {
      final page = utf8.encode('<p>Not here yet</p>');
      server
        ..body = page
        ..type = 'text/html';
      final cover = Uri.parse('https://cdn.test/caf%E9.png');
      expect(await cache().resource(cover).readAsBytes(), page);
      expect(await store.list(ResourceCache.root), isEmpty);
    });

    test('a store that cannot be written costs the copy, not the '
        'read', () async {
      final full = _FailingStore(store)..writes = false;
      final kept = cache(over: full);
      expect(await kept.resource(uri).readAsBytes(), _png);
      expect(kept.resource(uri).version, isNotNull);
      expect(await cache(over: full).resource(uri).readAsBytes(), _png);
      expect(server.requests, hasLength(2), reason: 'nothing is kept');
      // Space again: kept from the next download on.
      full.writes = true;
      await cache(over: full).resource(uri).readAsBytes();
      await cache(over: full).resource(uri).readAsBytes();
      expect(server.requests, hasLength(3));
    });

    test('a store that cannot be read is no copy, a limit or not', () async {
      await cache().resource(uri).readAsBytes();
      for (final maxSize in [null, DataSize.ofMegabytes(1)]) {
        final broken = _FailingStore(store)..reads = false;
        final kept = cache(
          over: broken,
          properties: FlutterResourcesCacheProperties(maxSize: maxSize),
        );
        final asked = server.requests.length;
        expect(await kept.resource(uri).readAsBytes(), _png);
        expect(server.requests, hasLength(asked + 1));
        broken.reads = true;
        final next = cache(
          over: broken,
          properties: FlutterResourcesCacheProperties(maxSize: maxSize),
        );
        expect(await next.resource(uri).readAsBytes(), _png);
        expect(server.requests, hasLength(asked + 1), reason: 'kept');
      }
    });

    test('a damaged copy read by several at once', () async {
      await cache().resource(uri).readAsBytes();
      final data = [
        for (final path in await store.list(ResourceCache.root))
          if (path.endsWith('/data')) path,
      ];
      await store.write(data.single, [1, 2, 3]);
      final kept = cache();
      final read = await Future.wait([
        for (var i = 0; i < 3; i++) kept.resource(uri).readAsBytes(),
      ]);
      expect(read, everyElement(_png));
      expect(server.requests, hasLength(2), reason: 'one download for all');
      expect(await cache().resource(uri).readAsBytes(), _png);
      expect(server.requests, hasLength(2));
    });

    test('a private answer stays for the run, a 304 too', () async {
      final private = _PrivateServer(_png);
      final kept = ResourceCache(
        store: store,
        fetcher: private,
        clock: () => now,
      );
      final resource = kept.resource(uri);
      await resource.readAsBytes();
      await resource.refresh();
      expect(await resource.readAsBytes(), _png);
      expect(private.requests, 2);
      expect(await store.list(ResourceCache.root), isEmpty);
    });

    test('a file over max-entry-size is given, not kept', () async {
      final small = cache(
        properties: FlutterResourcesCacheProperties(
          maxEntrySize: DataSize.ofBytes(_png.length - 1),
        ),
      );
      expect(await small.resource(uri).readAsBytes(), _png);
      expect(await store.list(ResourceCache.root), isEmpty);
      await small.resource(uri).readAsBytes();
      expect(server.requests, hasLength(2), reason: 'read every time');
    });
  });

  group('LimitedCacheStore', () {
    var time = DateTime.utc(2026);

    // A run over the folder; its clock goes on a second each time it is
    // asked.
    LimitedCacheStore run(CacheStore over, {int maxBytes = 100}) =>
        LimitedCacheStore(
          over,
          root: 'spring/r',
          maxBytes: maxBytes,
          clock: () => time = time.add(const Duration(seconds: 1)),
        );

    // A run that ended in time: its index names the [files] it wrote, by
    // their sizes.
    Future<void> ended(Map<String, int> files) async {
      final first = run(store);
      for (final MapEntry(key: name, value: size) in files.entries) {
        await first.write('spring/r/$name', List.filled(size, 1));
      }
      await first.flush();
    }

    // A file that the index does not name.
    Future<void> left(String name, int size) =>
        store.write('spring/r/$name', List.filled(size, 2));

    // What the index names, once it names [path].
    Future<Set<String>> namedWith(String path) async {
      final watch = Stopwatch()..start();
      while (true) {
        final bytes = await store.read('spring/r/index.json');
        final index = jsonDecode(utf8.decode(bytes!)) as Map<String, Object?>;
        if (index.containsKey(path) ||
            watch.elapsed > const Duration(seconds: 5)) {
          return {...index.keys};
        }
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
    }

    test('past its limit the least recently used go first', () async {
      var clock = DateTime.utc(2026);
      final limited = LimitedCacheStore(
        store,
        root: 'spring/r',
        maxBytes: 30,
        clock: () => clock = clock.add(const Duration(seconds: 1)),
      );
      await limited.write('spring/r/a', List.filled(10, 1));
      await limited.write('spring/r/b', List.filled(10, 2));
      await limited.write('spring/r/c', List.filled(10, 3));
      await limited.read('spring/r/a'); // used again: b is the oldest now
      await limited.write('spring/r/d', List.filled(10, 4));
      expect(await store.read('spring/r/b'), isNull);
      expect(await store.read('spring/r/a'), isNotNull);
      expect(await limited.used, 30);
    });

    test('the file just written stays, though it is past the limit by '
        'itself', () async {
      final limited = run(store);
      await limited.write('spring/r/a', List.filled(40, 1));
      await limited.write('spring/r/b', List.filled(150, 2));
      expect(await limited.list('spring/r'), {'spring/r/b'});
    });

    test('a spared file is neither counted nor dropped, and is counted again '
        'in the next run', () async {
      LimitedCacheStore start() =>
          LimitedCacheStore(store, root: 'spring/r', maxBytes: 30);
      final limited = start();
      await limited.write('spring/r/a', List.filled(20, 1));
      limited.spare('spring/r/a');
      await limited.write('spring/r/b', List.filled(20, 1));
      await limited.write('spring/r/c', List.filled(10, 1));
      expect(await limited.list('spring/r'), hasLength(3));
      expect(await limited.used, 50);
      await limited.write('spring/r/d', List.filled(10, 1));
      expect(await limited.list('spring/r'), {
        'spring/r/a',
        'spring/r/c',
        'spring/r/d',
      });
      await limited.flush();

      final next = start();
      await next.write('spring/r/e', List.filled(5, 1));
      expect(await next.list('spring/r'), {
        'spring/r/c',
        'spring/r/d',
        'spring/r/e',
      });
    });

    test(
      'a spared file written or deleted since counts as any other',
      () async {
        for (final delete in [false, true]) {
          final limited = LimitedCacheStore(
            store = InMemoryCacheStore(),
            root: 'spring/r',
            maxBytes: 30,
          );
          await limited.write('spring/r/a/data', List.filled(20, 1));
          limited.spare('spring/r/a/data');
          if (delete) {
            await limited.delete('spring/r/a');
          }
          await limited.write('spring/r/a/data', List.filled(20, 1));
          await limited.write('spring/r/b', List.filled(20, 1));
          expect(await limited.list('spring/r'), ['spring/r/b']);
        }
      },
    );

    test('what is outside its folder is neither counted nor dropped', () async {
      await store.write('spring/caches/x', List.filled(100, 1));
      final limited = LimitedCacheStore(store, root: 'spring/r', maxBytes: 30);
      await limited.write('spring/caches/y', List.filled(100, 2));
      await limited.write('spring/r/a', List.filled(20, 3));
      expect(await limited.used, 20);
      expect(await store.read('spring/caches/x'), isNotNull);
      expect(await limited.read('spring/caches/y'), hasLength(100));
    });

    test('what it knows is kept in the store for the next start', () async {
      final limited = LimitedCacheStore(
        store,
        root: 'spring/r',
        maxBytes: 100,
      );
      await limited.write('spring/r/a', List.filled(40, 1));
      await limited.write('spring/r/b', List.filled(40, 2));
      await limited.flush();
      expect(await store.read(limited.indexPath), isNotNull);
      final next = LimitedCacheStore(store, root: 'spring/r', maxBytes: 100);
      expect(await next.used, 80);
      await next.write('spring/r/c', List.filled(40, 3));
      expect(await next.used, lessThanOrEqualTo(100));
      expect(await next.list('spring/r'), isNot(contains(next.indexPath)));
    });

    test('a file that a run left before it wrote its index counts in the '
        'next one, as newer than all that the index names', () async {
      await ended({'a': 40});
      // As a run that is killed leaves one, a tab that is closed, or another
      // that is still open.
      await left('b', 40);

      final next = run(store);
      expect(await next.used, 80);
      await next.write('spring/r/c', List.filled(40, 3));
      expect(await next.list('spring/r'), {'spring/r/b', 'spring/r/c'});
    });

    test('such a file counts as older than all that the next run '
        'reads', () async {
      await ended({'a': 40});
      await left('b', 40);

      final next = run(store);
      await next.read('spring/r/a');
      await next.write('spring/r/c', List.filled(40, 3));
      expect(await next.used, 80);
      expect(await next.list('spring/r'), {'spring/r/a', 'spring/r/c'});
    });

    test('past the limit with such files, the least recently used go when '
        'they are found, before anything is written', () async {
      await ended({'a': 40});
      await left('b', 40);
      await left('c', 40);

      final next = LimitedCacheStore(
        store,
        root: 'spring/r',
        maxBytes: 100,
        saveAfter: const Duration(milliseconds: 1),
      );
      expect(await next.used, 80);
      expect(await next.list('spring/r'), {'spring/r/b', 'spring/r/c'});
      // The index names them, with no other change.
      expect(await namedWith('spring/r/b'), {'spring/r/b', 'spring/r/c'});
    });

    test('a file that the index names and that is gone counts no '
        'more', () async {
      await ended({'a': 40, 'b': 40});
      // As a run that is killed leaves it, after it dropped the file.
      await store.delete('spring/r/b');

      final next = run(store);
      expect(await next.used, 40);
      await next.write('spring/r/c', List.filled(40, 3));
      expect(await next.list('spring/r'), {'spring/r/a', 'spring/r/c'});
    });

    test('a file written anew while the folder is compared counts', () async {
      await ended({'a': 30, 'b': 30});
      await store.delete('spring/r/b');
      await left('c', 30);

      final measuring = Completer<void>();
      final slow = _FailingStore(store)..sizeGate = measuring;
      final next = run(slow);
      await next.read('spring/r/a');
      // The folder is listed, without b, and c is being measured.
      await pumpEventQueue();
      await next.write('spring/r/b', List.filled(30, 3));
      measuring.complete();
      expect(await next.used, 90);
    });

    test('a file that the run deletes while it is measured is not '
        'counted', () async {
      await ended({'a': 40});
      await left('b', 40);

      final measuring = Completer<void>();
      final slow = _FailingStore(store)..sizeGate = measuring;
      final next = run(slow);
      await next.read('spring/r/a');
      await pumpEventQueue();
      await next.delete('spring/r/b');
      measuring.complete();
      expect(await next.used, 40);
    });

    test('nor is one that another tab deletes meanwhile, and the run then '
        'reads', () async {
      await ended({'a': 40});
      await left('b', 40);

      final measuring = Completer<void>();
      final slow = _FailingStore(store)..sizeGate = measuring;
      final next = run(slow);
      await next.read('spring/r/a');
      await pumpEventQueue();
      await store.delete('spring/r/b');
      expect(await next.read('spring/r/b'), isNull);
      measuring.complete();
      expect(await next.used, 40);
    });

    test('a file that cannot be measured is left out of the count, the '
        'others are in it', () async {
      await ended({'a': 20});
      for (final name in ['b', 'c', 'd']) {
        await left(name, 20);
      }

      final next = run(_FailingStore(store)..stuck.add('spring/r/c'));
      expect(await next.used, 60);
    });

    test('a file written while a found one is dropped stays, and none is '
        'dropped twice', () async {
      await ended({'a': 40});
      await left('l', 40);
      await left('x', 40);

      final dropping = Completer<void>();
      final slow = _FailingStore(store)..deleteGate = dropping;
      final next = run(slow, maxBytes: 60);
      await next.read('spring/r/a');
      // The found files are past the limit: l goes, slowly.
      await pumpEventQueue();
      await next.write('spring/r/x', List.filled(40, 4));
      dropping.complete();
      expect(await next.used, 40);
      expect(await next.list('spring/r'), {'spring/r/x'});
      expect(slow.deleted, ['spring/r/l', 'spring/r/a']);
    });

    test('a file that is being read is not dropped, the next least recently '
        'used is', () async {
      await ended({'a': 40, 'b': 40});
      await left('c', 40);

      final listing = Completer<void>();
      final reading = Completer<void>();
      final slow = _FailingStore(store)..listGate = listing;
      final next = run(slow);
      await next.size('spring/r/a');
      slow.readGate = reading;
      final read = next.read('spring/r/a');
      await pumpEventQueue();
      listing.complete();
      expect(await next.used, 80);
      expect(await next.list('spring/r'), {'spring/r/a', 'spring/r/c'});
      reading.complete();
      expect(await read, hasLength(40));
    });

    test('a file written anew while it is dropped counts', () async {
      await ended({'a': 40});

      final dropped = Completer<void>();
      final slow = _FailingStore(store)..deletedGate = dropped;
      final next = run(slow, maxBytes: 60);
      final write = next.write('spring/r/b', List.filled(40, 2));
      await pumpEventQueue();
      await next.write('spring/r/a', List.filled(10, 3));
      dropped.complete();
      await write;
      expect(await next.used, 50);
      expect(await next.list('spring/r'), {'spring/r/a', 'spring/r/b'});
    });

    test('the files found reach the index though what is past the limit '
        'cannot be dropped', () async {
      await ended({'a': 40});
      await left('b', 40);
      await left('c', 40);

      final next = LimitedCacheStore(
        _FailingStore(store)..stuck.add('spring/r/a'),
        root: 'spring/r',
        maxBytes: 100,
        saveAfter: const Duration(milliseconds: 1),
      );
      expect(await next.used, 120);
      expect(await namedWith('spring/r/b'), {
        'spring/r/a',
        'spring/r/b',
        'spring/r/c',
      });
    });

    test('a file written reaches the index though the one it replaces cannot '
        'be dropped, which the next write tries again', () async {
      await ended({'a': 70});

      final failing = _FailingStore(store)..stuck.add('spring/r/a');
      final next = LimitedCacheStore(
        failing,
        root: 'spring/r',
        maxBytes: 100,
        saveAfter: const Duration(milliseconds: 1),
      );
      await expectLater(
        next.write('spring/r/b', List.filled(70, 2)),
        throwsStateError,
      );
      expect(await namedWith('spring/r/b'), {'spring/r/a', 'spring/r/b'});

      failing.stuck.clear();
      await next.write('spring/r/c', List.filled(10, 3));
      expect(await next.list('spring/r'), {'spring/r/b', 'spring/r/c'});
    });

    test('on a disk, the next run takes the files as the index left '
        'them', () async {
      final folder = Directory.systemTemp.createTempSync('limited_cache_');
      addTearDown(() => folder.deleteSync(recursive: true));
      final files = LocalFileStore(
        directory: (place) async => '${folder.path}/${place.name}',
        runsDirectory: Directory('${folder.path}/runs'),
      );
      addTearDown(files.close);
      final disk = FileCacheStore(files);
      final first = run(disk);
      await first.write('spring/r/b/data', List.filled(40, 1));
      await first.write('spring/r/a/data', List.filled(40, 2));
      await first.flush();

      final next = run(disk);
      expect(await next.used, 80);
      await next.write('spring/r/c/data', List.filled(40, 3));
      expect(await next.list('spring/r'), {
        'spring/r/a/data',
        'spring/r/c/data',
      });
    });

    test('no read waits for the count of such files, and a store that cannot '
        'list them is no error', () async {
      final first = LimitedCacheStore(store, root: 'spring/r', maxBytes: 100);
      await first.write('spring/r/a', List.filled(40, 1));
      await first.flush();

      final listing = Completer<void>();
      final slow = _FailingStore(store)..listGate = listing;
      final next = LimitedCacheStore(slow, root: 'spring/r', maxBytes: 100);
      expect(await next.read('spring/r/a'), hasLength(40));
      listing.completeError(StateError('no listing'));
      expect(await next.used, 40);
    });

    test('the index is written while the files are in use all the '
        'time', () async {
      final limited = LimitedCacheStore(
        store,
        root: 'spring/r',
        maxBytes: 100,
        saveAfter: const Duration(milliseconds: 20),
      );
      await limited.write('spring/r/a', List.filled(40, 1));
      final watch = Stopwatch()..start();
      var written = false;
      while (!written && watch.elapsed < const Duration(seconds: 5)) {
        // Never as long as [saveAfter] without a read.
        await limited.read('spring/r/a');
        await Future<void>.delayed(const Duration(milliseconds: 2));
        written = await store.read(limited.indexPath) != null;
      }
      expect(written, isTrue);
    });

    test('a run that used no file leaves what the one before knew', () async {
      LimitedCacheStore start() =>
          LimitedCacheStore(store, root: 'spring/r', maxBytes: 100);
      final first = start();
      await first.write('spring/r/a', List.filled(70, 1));
      await first.flush();
      await start().flush();
      final third = start();
      await third.write('spring/r/b', List.filled(70, 2));
      expect(await store.read('spring/r/a'), isNull);
      expect(await third.used, 70);
    });

    test('an index that cannot be written is no error of the '
        'application', () async {
      final full = _FailingStore(store);
      final errors = <Object>[];
      await runZonedGuarded(() async {
        final limited = LimitedCacheStore(
          full,
          root: 'spring/r',
          maxBytes: 100,
          saveAfter: const Duration(milliseconds: 1),
        );
        await limited.write('spring/r/a', List.filled(40, 1));
        full.writes = false;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }, (error, _) => errors.add(error));
      expect(errors, isEmpty);
      expect(await store.read('spring/r/index.json'), isNull);
    });

    test('its end does not wait for an index that is still being read', () {
      final slow = _FailingStore(store)..readGate = Completer<void>();
      final limited = LimitedCacheStore(slow, root: 'spring', maxBytes: 100);
      // A read that never ends, as one a widget test has left behind.
      unawaited(limited.read('spring/r/data'));
      return expectLater(
        limited.flush().timeout(const Duration(seconds: 5)),
        completes,
      );
    });

    test('without an index, what is there is measured once', () async {
      await store.write('spring/r/old', List.filled(70, 1));
      await store.write('spring/other', List.filled(70, 1));
      final limited = LimitedCacheStore(
        store,
        root: 'spring/r',
        maxBytes: 100,
      );
      expect(await limited.used, 70);
      await limited.write('spring/r/new', List.filled(50, 2));
      expect(await store.read('spring/r/old'), isNull);
      expect(await store.read('spring/other'), isNotNull);
    });
  });

  group('the beans', () {
    final runner = const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterFlutterAutoConfiguration)
        .withBean<FileStore>(InMemoryFileStore.new);

    test('an https resource of the ResourceLoader is kept', () {
      runner.run((context) {
        expect(context.startupFailure, isNull);
        expect(context.getBean<CacheStore>(), isA<FileCacheStore>());
        expect(
          context.context.getResource('https://cdn.test/a.png'),
          isA<CachedResource>(),
        );
        expect(ResourceImage.application, same(context.context));
      });
    });

    test('a kept resource is downloaded by the application\'s UrlFetcher, '
        'and one read as a location of the configuration says so', () async {
      await runner
          .withBean<UrlFetcher>(() => server)
          .withBean<CacheStore>(() => store)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final resource = context.context.getResource(
              'https://cdn.test/a.png',
            );
            final bytes = await resource.readAsBytes();
            expect(bytes, _png);
            expect(server.requests.single.configured, isFalse);

            final located = ResourceLocations(context.context).resource(
              const ResourceLocation(location: 'https://cdn.test/b.png'),
              property: 'app.cover',
            );
            expect(located, isA<CachedResource>());
            final again = await located.readAsBytes();
            expect(again, _png);
            expect(server.requests.last.url.path, '/b.png');
            expect(server.requests.last.configured, isTrue);
          });
    });

    test('the limit is the resources\' own, the store stays the place; off, '
        'an https resource is a plain one', () {
      runner
          .withPropertyValues([
            'spring.flutter.resources.cache.max-size=10MB',
            'spring.flutter.resources.cache.enabled=false',
          ])
          .run((context) {
            expect(context.startupFailure, isNull);
            expect(context.getBean<CacheStore>(), isA<FileCacheStore>());
            expect(
              context.getBean<ResourceCache>().properties.maxSize?.toBytes(),
              10 * 1024 * 1024,
            );
            expect(
              context.context.getResource('https://cdn.test/a.png'),
              isNot(isA<CachedResource>()),
            );
          });
    });
  });

  group('ResourceImage and ResourceView', () {
    final loader = _Loader({
      'https://cdn.test/a.png': ByteArrayResource(_png, description: 'a.png'),
      'https://cdn.test/notes.pdf': ByteArrayResource(
        utf8.encode('%PDF'),
        description: 'notes.pdf',
      ),
    });

    setUp(() => ResourceImage.application = loader);
    tearDown(() => ResourceImage.application = null);

    test('one image per location and scale', () {
      expect(
        const ResourceImage('https://cdn.test/a.png'),
        const ResourceImage('https://cdn.test/a.png'),
      );
      expect(
        const ResourceImage('https://cdn.test/a.png'),
        isNot(const ResourceImage('https://cdn.test/a.png', scale: 2)),
      );
    });

    testWidgets('the placeholder, then the image, faded in', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: ResourceView(
            'https://cdn.test/a.png',
            width: 20,
            height: 20,
            placeholder: Text('loading'),
            semanticLabel: 'Dune cover',
          ),
        ),
      );
      expect(find.text('loading'), findsOneWidget);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('loading'), findsNothing);
      expect(
        tester.widget<Image>(find.byType(Image)).semanticLabel,
        'Dune cover',
      );
    });

    testWidgets('a type no renderer shows: the error', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ResourceView(
            'https://cdn.test/notes.pdf',
            error: (context, error) => Text('cannot: $error'),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.textContaining('application/pdf'), findsOneWidget);
    });

    testWidgets('a page that answers for a picture: the error', (tester) async {
      final server = _Server(utf8.encode('<p>Not here yet</p>'))
        ..type = 'text/html; charset=utf-8';
      final cache = ResourceCache(store: InMemoryCacheStore(), fetcher: server);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ResourceView.resource(
            cache.resource(Uri.parse('https://cdn.test/covers/dune.png')),
            error: (context, error) => Text('cannot: $error'),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.textContaining('text/html'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    test('media types by extension', () {
      expect(ResourceView.mediaTypeOf('dune.PNG'), 'image/png');
      expect(ResourceView.mediaTypeOf('clip.mp4'), 'video/mp4');
      expect(ResourceView.mediaTypeOf('noext'), isNull);
    });
  });
}

final class _Loader implements ResourceLoader {
  _Loader(this.resources);

  final Map<String, Resource> resources;

  @override
  Resource getResource(String location) =>
      resources[location] ?? (throw StateError('no $location'));
}
