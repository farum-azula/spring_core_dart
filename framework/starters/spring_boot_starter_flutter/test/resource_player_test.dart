// What a player gets of a kept resource (`playableUri`, `filePath`): the
// file on the disk, asked for again past its age like any other read, and
// never another file than the one its location is pinned to.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/files/local_file_store.dart';

final class _Server implements UrlFetcher {
  String video = 'video v1';
  bool isUnchanged = false;
  int requests = 0;

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests++;
    return isUnchanged
        ? UrlAnswer(status: 304)
        : UrlAnswer(status: 200, bytes: utf8.encode(video));
  }
}

// The device's files, whose next answer waits for a gate, or whose disk is
// full.
class _SlowFiles extends LocalFileStore {
  _SlowFiles({required super.directory, super.runsDirectory});

  Completer<void>? existsGate;
  Completer<void>? listGate;
  bool isFull = false;

  @override
  Future<void> write(FilePlace place, String path, List<int> bytes) async {
    if (isFull) {
      throw const FileSystemException('No space left on device');
    }
    await super.write(place, path, bytes);
  }

  @override
  Future<bool> exists(FilePlace place, String path) async {
    final gate = existsGate;
    existsGate = null;
    final found = await super.exists(place, path);
    await gate?.future;
    return found;
  }

  @override
  Future<List<String>> list(FilePlace place, String prefix) async {
    final gate = listGate;
    listGate = null;
    await gate?.future;
    return super.list(place, prefix);
  }
}

void main() {
  final address = Uri.parse('https://cdn.test/intro.mp4');
  late Directory folder;
  late _SlowFiles files;
  late _Server server;
  var now = DateTime.utc(2026, 12, 1);

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('player');
    addTearDown(() => folder.delete(recursive: true));
    server = _Server();
    now = DateTime.utc(2026, 12, 1);
  });

  // A start of the application on the same device.
  CachedResource start({String? sha256, DataSize? maxSize}) {
    files = _SlowFiles(
      directory: (place) async => '${folder.path}/${place.name}',
      runsDirectory: Directory('${folder.path}/runs'),
    );
    final cache = ResourceCache(
      store: FileCacheStore(files),
      properties: FlutterResourcesCacheProperties(maxSize: maxSize),
      fetcher: server,
      clock: () => now,
    );
    final resource = cache.resource(address);
    return sha256 == null
        ? resource
        : (resource as UrlResource).asConfigured(sha256: sha256)
              as CachedResource;
  }

  Future<String> played(CachedResource video) async {
    final uri = await video.playableUri();
    return uri.isScheme('file')
        ? File.fromUri(uri).readAsStringSync()
        : 'from the network';
  }

  test('past its age the file is asked for again', () async {
    await start().readAsBytes();
    server.video = 'video v2';
    now = now.add(const Duration(days: 6));
    final fresh = start();
    expect(await played(fresh), 'video v1');
    await pumpEventQueue();
    expect(server.requests, 1);
    now = now.add(const Duration(days: 2));
    final old = start();
    expect(await played(old), 'video v1', reason: 'at once, as kept');
    await _until(() async => await played(old) == 'video v2');
    expect(server.requests, 2);
  });

  test('the file a player has stays while the app runs, whatever comes '
      'after it, and is gone after the next start', () async {
    // The names of the data files on the disk.
    Set<String> kept() => {
      for (final entry in folder.listSync(recursive: true))
        if (entry is File && entry.path.contains('spring/resources/'))
          if (entry.uri.pathSegments.last case final name
              when name.startsWith('data'))
            name,
    };

    await start().readAsBytes();
    final video = start();
    final playing = [await video.playableUri()];
    for (final version in ['video v2', 'video v3']) {
      server.video = version;
      await video.refresh();
      expect(await video.readAsString(), version);
      playing.add(await video.playableUri());
    }
    // Opened again, as for a seek.
    expect(
      [for (final uri in playing) File.fromUri(uri).readAsStringSync()],
      ['video v1', 'video v2', 'video v3'],
    );
    expect(await video.filePath(), File.fromUri(playing.last).path);
    expect(kept(), hasLength(3));

    final next = start();
    expect(await next.readAsString(), 'video v3');
    expect(kept(), hasLength(1));
    server.video = 'video v4';
    await next.refresh();
    expect(await played(next), 'video v4');
    expect(kept(), {'data'});
    expect(server.requests, 4);
  });

  test('max-size counts the newer file alone, so that a player has its own '
      'one and the others stay', () async {
    final cover = Uri.parse('https://cdn.test/cover.png');
    // Both files with their metas, and not another video.
    final maxSize = DataSize.ofBytes(1500);
    server.video = '1' * 500;
    final before = start(maxSize: maxSize);
    await before.createRelative('cover.png').readAsBytes();
    await before.readAsBytes();

    final video = start(maxSize: maxSize);
    final playing = [await video.playableUri()];
    for (final version in ['2', '3']) {
      server.video = version * 500;
      await video.refresh();
      playing.add(await video.playableUri());
    }
    expect(
      [
        for (final uri in playing) File.fromUri(uri).readAsStringSync()[0],
      ],
      ['1', '2', '3'],
    );
    final requests = server.requests;
    final kept = video.createRelative('cover.png');
    expect(kept.uri, cover);
    await kept.readAsBytes();
    expect(server.requests, requests, reason: 'still on the disk');
  });

  test('a file evicted while a player asks for it is played from the '
      'network', () async {
    await start().readAsBytes();
    final video = start();
    final gate = files.existsGate = Completer<void>();
    final asked = video.playableUri();
    await pumpEventQueue();
    await video.evict();
    gate.complete();
    expect(await asked, address);
    await video.readAsBytes();
  });

  test('a newer file that a full disk refuses is not played from the older '
      "one's file", () async {
    await start().readAsBytes();
    server.video = 'video v2';
    final video = start();
    files.isFull = true;
    await video.refresh();
    expect(await video.readAsString(), 'video v2');
    expect(await video.filePath(), isNull);
    expect(await played(video), 'from the network');
  });

  test('a file that is replaced twice leaves none behind', () async {
    Map<String, File> kept() => {
      for (final entry in folder.listSync(recursive: true))
        if (entry is File && entry.path.contains('spring/resources/'))
          entry.uri.pathSegments.last: entry,
    };
    await start().readAsBytes();
    for (final version in ['video v2', 'video v3']) {
      final video = start();
      await video.playableUri();
      server.video = version;
      await video.refresh();
      server.isUnchanged = true;
      await video.refresh();
      server.isUnchanged = false;
    }
    expect(kept(), hasLength(3), reason: 'one of them is played');
    expect(await played(start()), 'video v3');
    expect(kept().keys, {'data', 'meta.json'});
    final meta = kept()['meta.json']!.readAsStringSync();
    expect(meta, isNot(contains('data')), reason: 'none to look for again');
  });

  test(
    'a player that asks while a newer file comes does not ask again',
    () async {
      await start().readAsBytes();
      server.video = 'video v2';
      now = now.add(const Duration(days: 8));
      final video = start();
      final gate = files.existsGate = Completer<void>();
      final asked = video.playableUri();
      await pumpEventQueue();
      await video.refresh();
      gate.complete();
      await asked;
      await pumpEventQueue();
      expect(server.requests, 2);
    },
  );

  group('a file written beside the one a player had,', () {
    // A run that ends with `video v2` beside the `video v1` of its player.
    setUp(() async {
      await start().readAsBytes();
      final video = start();
      await video.playableUri();
      server.video = 'video v2';
      await video.refresh();
      server.video = 'video v3';
    });

    test('is cleared of the old one without taking a newer one', () async {
      final video = start();
      final gate = files.listGate = Completer<void>();
      final reading = video.readAsString();
      await pumpEventQueue();
      final refreshed = video.refresh();
      await Future.any<void>([
        refreshed,
        Future<void>.delayed(const Duration(milliseconds: 300)),
      ]);
      gate.complete();
      await (reading, refreshed).wait;

      final next = start();
      final requests = server.requests;
      expect(await next.readAsString(), 'video v3');
      expect(server.requests, requests, reason: 'from the disk');
    });

    test('stays for a player that asks while a newer one comes', () async {
      final video = start();
      final gate = files.existsGate = Completer<void>();
      final asked = video.playableUri();
      await pumpEventQueue();
      await video.refresh();
      gate.complete();
      final uri = await asked;
      expect(File.fromUri(uri).readAsStringSync(), 'video v2');
    });
  });

  test('a refresh that begins with the player leaves its file', () async {
    await start().readAsBytes();
    server.video = 'video v2';
    now = now.add(const Duration(days: 8));
    final video = start();
    final uri = await video.playableUri();
    await _until(() async => await video.readAsString() == 'video v2');
    expect(File.fromUri(uri).readAsStringSync(), 'video v1');
  });

  test('a location pinned to a new file does not play the old one', () async {
    await start().readAsBytes();
    server.video = 'video v2';
    final pin = ResourceLocations.digest(utf8.encode('video v2'));
    final pinned = start(sha256: pin);
    expect(await pinned.filePath(), isNull);
    expect(await played(pinned), 'from the network');
    await _until(() async => await played(pinned) == 'video v2');
  });
}

Future<void> _until(Future<bool> Function() reached) async {
  final watch = Stopwatch()..start();
  while (!await reached()) {
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
