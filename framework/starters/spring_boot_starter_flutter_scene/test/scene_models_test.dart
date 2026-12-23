// The models of the properties: by name, loaded once, eager ones in a
// row with their events, a failure that the others survive; their
// locations read through ResourceLocations (checked at once, pinned,
// http refused, the app's UrlFetcher).
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_scene/spring_boot_starter_flutter_scene.dart';

import 'support/fakes.dart';

// A host whose file may be another one tomorrow.
final class _Host implements UrlFetcher {
  List<int> file = const [];
  int requests = 0;

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests++;
    return UrlAnswer(status: 200, bytes: Uint8List.fromList(file));
  }
}

// Reads the file `[7, 7]` only.
final class _GlbImporter implements SceneModelImporter {
  @override
  Future<Node> import(Uint8List bytes, {required String name}) async =>
      bytes.first == 7
      ? Node(name: name)
      : throw const FormatException('not a model');
}

void main() {
  late RecordingEvents events;
  late FakeImporter importer;
  late FakeBackend backend;

  SceneModels models(
    Map<String, SceneModelProperties> declared, {
    SceneLoad preload = SceneLoad.lazy,
    Map<String, List<int>>? files,
  }) => SceneModels(
    properties: SceneProperties(models: declared, preload: preload),
    locations: ResourceLocations(
      FakeResources(
        files ??
            {
              for (final model in declared.values) model.location: [1, 2, 3],
            },
      ),
    ),
    engine: SceneEngine(backend: backend, events: events),
    importer: importer,
    events: events,
  );

  setUp(() {
    events = RecordingEvents();
    importer = FakeImporter();
    backend = FakeBackend();
  });

  test('by name; an unknown name lists the known', () {
    final scene = models({
      'crate': const SceneModelProperties(location: 'resources:crate.glb'),
      'shop': const SceneModelProperties(location: 'resources:shop.glb'),
    });

    expect(scene.names, ['crate', 'shop']);
    expect(scene['crate'].location, 'resources:crate.glb');
    expect(scene.contains('boss'), isFalse);
    expect(
      () => scene['boss'],
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf(contains('"boss"'), contains('crate, shop')),
        ),
      ),
    );
  });

  test('a model without a location names its key', () {
    expect(
      () => models({'crate': const SceneModelProperties()}),
      throwsA(
        isA<ResourceLocationException>().having(
          (e) => e.problems,
          'problems',
          [contains('spring.flutter.scene.models.crate.location')],
        ),
      ),
    );
  });

  test('loads once and starts the engine for it', () async {
    final crate = models({
      'crate': const SceneModelProperties(location: 'resources:crate.glb'),
    })['crate'];
    final states = <SceneModelState>[];
    crate.addListener(() => states.add(crate.state));

    final loads = await Future.wait([crate.load(), crate.load()]);

    expect(identical(loads[0], loads[1]), isTrue);
    expect(crate.template, same(loads[0]));
    expect(crate.bytes, 3);
    expect(importer.imported, ['crate']);
    expect(backend.starts, 1);
    expect(states, [SceneModelState.loading, SceneModelState.ready]);
    expect(events.names, [
      'SceneModelLoading',
      'SceneEngineStarting',
      'SceneEngineReady',
      'SceneModelLoaded',
    ]);
  });

  test('eager by its own key, else by the common one', () {
    final scene = models({
      'crate': const SceneModelProperties(
        location: 'a',
        preload: SceneLoad.eager,
      ),
      'shop': const SceneModelProperties(location: 'b'),
    });
    expect(scene.eager.map((model) => model.name), ['crate']);

    final all = models({
      'crate': const SceneModelProperties(location: 'a'),
      'shop': const SceneModelProperties(
        location: 'b',
        preload: SceneLoad.lazy,
      ),
    }, preload: SceneLoad.eager);
    expect(all.eager.map((model) => model.name), ['crate']);
  });

  test(
    'preload: the eager ones in a row, with their place and progress',
    () async {
      final scene = models({
        'crate': const SceneModelProperties(
          location: 'a',
          preload: SceneLoad.eager,
        ),
        'lazy': const SceneModelProperties(location: 'b'),
        'shop': const SceneModelProperties(
          location: 'c',
          preload: SceneLoad.eager,
        ),
      });
      final progress = <double>[];

      await scene.preload(progress: progress.add);

      expect(importer.imported, ['crate', 'shop']);
      expect(progress, [0.5, 1.0]);
      expect(scene['lazy'].state, SceneModelState.idle);
      final loading = events.events
          .whereType<SceneModelLoadingEvent>()
          .toList();
      expect(
        [for (final event in loading) event.arguments],
        [
          ['crate', 1, 2],
          ['shop', 2, 2],
        ],
      );
    },
  );

  test('a model that fails is published and the rest load', () async {
    final scene = models(
      {
        'crate': const SceneModelProperties(
          location: 'missing',
          preload: SceneLoad.eager,
        ),
        'shop': const SceneModelProperties(
          location: 'c',
          preload: SceneLoad.eager,
        ),
      },
      files: {
        'c': [1],
      },
    );

    await scene.preload();

    expect(scene['crate'].state, SceneModelState.failed);
    expect(scene['crate'].failure, isStateError);
    expect(scene['shop'].state, SceneModelState.ready);
    final failed = events.events.whereType<SceneFailedEvent>().single;
    expect(failed.step, SceneStep.model);
    expect(failed.name, 'crate');
    await expectLater(scene['crate'].load(), throwsStateError);
  });

  test('no model without an engine', () async {
    backend = FakeBackend(fails: true);
    final crate = models({
      'crate': const SceneModelProperties(location: 'a'),
    })['crate'];

    await expectLater(crate.load(), throwsStateError);
    expect(importer.imported, isEmpty);
    expect(crate.state, SceneModelState.failed);
  });

  group('a model at a location', () {
    SceneModels located(
      Map<String, String> declared, {
      required FakeFetcher fetcher,
      String? sha256,
      bool allowInsecure = false,
    }) => SceneModels(
      properties: SceneProperties(
        models: {
          for (final MapEntry(key: name, value: location) in declared.entries)
            name: SceneModelProperties(location: location, sha256: sha256),
        },
      ),
      locations: ResourceLocations(
        DefaultResourceLoader(urlFetcher: fetcher),
        policy: RemoteAddressPolicy(allowInsecure: allowInsecure),
      ),
      engine: SceneEngine(backend: backend, events: events),
      importer: importer,
      events: events,
    );

    test('an address is read with one GET through the app\'s UrlFetcher, '
        'as one of the configuration', () async {
      final fetcher = FakeFetcher();
      final crate = located({
        'crate': 'https://cdn.example.com/crate.glb',
      }, fetcher: fetcher)['crate'];

      await crate.load();

      final request = fetcher.requests.single;
      expect(request.method, 'GET');
      expect(request.url, Uri.parse('https://cdn.example.com/crate.glb'));
      expect(request.configured, isTrue);
      expect(crate.bytes, 2);
    });

    test('github: reads raw.githubusercontent.com', () async {
      final fetcher = FakeFetcher();
      final crate = located({
        'crate': 'github:neon/models/crate.glb@v1',
      }, fetcher: fetcher)['crate'];

      await crate.load();

      expect(
        fetcher.requests.single.url,
        Uri.parse('https://raw.githubusercontent.com/neon/models/v1/crate.glb'),
      );
    });

    test('the start fails for every location it cannot read, at once; '
        'http only with spring.remote.allow-insecure', () async {
      final fetcher = FakeFetcher();
      expect(
        () => located({
          'crate': 'http://cdn.example.com/crate.glb',
          'shop': 'nowhere:shop.glb',
        }, fetcher: fetcher),
        throwsA(
          isA<ResourceLocationException>().having(
            (e) => e.problems,
            'problems',
            [
              contains('nothing reads spring.flutter.scene.models.shop'),
              allOf(
                contains('spring.flutter.scene.models.crate'),
                contains('spring.remote.allow-insecure'),
              ),
            ],
          ),
        ),
      );
      expect(fetcher.requests, isEmpty);

      final allowed = located(
        {'crate': 'http://cdn.example.com/crate.glb'},
        fetcher: fetcher,
        allowInsecure: true,
      )['crate'];
      await allowed.load();
      expect(fetcher.requests.single.allowInsecure, isTrue);
    });

    test('a pinned model loads only the file of its sha256', () async {
      final wrong = located(
        {'crate': 'https://cdn.example.com/crate.glb'},
        fetcher: FakeFetcher(),
        sha256: 'a' * 64,
      )['crate'];
      await expectLater(
        wrong.load(),
        throwsA(
          isA<ResourceLocationException>().having(
            (e) => e.problems.single,
            'problem',
            contains('spring.flutter.scene.models.crate.sha256'),
          ),
        ),
      );
      expect(wrong.state, SceneModelState.failed);

      final right = located(
        {'crate': 'https://cdn.example.com/crate.glb'},
        fetcher: FakeFetcher(),
        sha256: ResourceLocations.digest(const [7, 7]),
      )['crate'];
      await right.load();
      expect(right.state, SceneModelState.ready);
    });

    test('a file that is no model is not kept: loaded again it is '
        'downloaded', () async {
      final host = _Host()..file = [0, 0];
      final cache = ResourceCache(store: InMemoryCacheStore(), fetcher: host);
      SceneModelHandle crate({String? sha256}) => SceneModels(
        properties: SceneProperties(
          models: {
            'crate': SceneModelProperties(
              location: 'https://cdn.example.com/crate.glb',
              sha256: sha256,
            ),
          },
        ),
        locations: ResourceLocations(
          DefaultResourceLoader(
            protocolResolvers: [
              FunctionProtocolResolver(
                (location, _) => cache.resource(Uri.parse(location)),
              ),
            ],
          ),
        ),
        engine: SceneEngine(backend: backend, events: events),
        importer: _GlbImporter(),
        events: events,
      )['crate'];

      final model = crate();
      await expectLater(model.load(), throwsFormatException);
      host.file = [7, 7];
      await model.reload();
      expect(model.state, SceneModelState.ready);
      expect(host.requests, 2);
      // A model is kept, and so is a file its pin has proved right.
      await crate().load();
      expect(host.requests, 2);
      host.file = [0, 0];
      final pinned = crate(sha256: ResourceLocations.digest(host.file));
      await expectLater(pinned.load(), throwsFormatException);
      await expectLater(pinned.reload(), throwsFormatException);
      expect(host.requests, 3);
    });

    test('a status that is not a success fails the load', () async {
      final crate = located({
        'crate': 'https://cdn.example.com/crate.glb',
      }, fetcher: FakeFetcher(status: 404))['crate'];
      await expectLater(
        crate.load(),
        throwsA(predicate((e) => '$e'.contains('404'))),
      );
      expect(crate.state, SceneModelState.failed);
    });
  });

  test('hidden: the debug switch notifies', () {
    final crate = models({
      'crate': const SceneModelProperties(location: 'a'),
    })['crate'];
    var notified = 0;
    crate.addListener(() => notified++);

    crate.hidden = true;
    crate.hidden = true;

    expect(crate.hidden, isTrue);
    expect(notified, 1);
  });
}
