// The models of the properties: by name, loaded once, eager ones in a
// row with their events, a failure that the others survive.
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_scene/spring_boot_starter_flutter_scene.dart';

import 'support/fakes.dart';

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
    resources: FakeResources(
      files ??
          {
            for (final model in declared.values) ?model.source: [1, 2, 3],
          },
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
      'crate': const SceneModelProperties(source: 'resources:crate.glb'),
      'shop': const SceneModelProperties(source: 'resources:shop.glb'),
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

  test('a model without a source names its key', () {
    expect(
      () => models({'crate': const SceneModelProperties()}),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('spring.flutter.scene.models.crate.source'),
        ),
      ),
    );
  });

  test('loads once and starts the engine for it', () async {
    final crate = models({
      'crate': const SceneModelProperties(source: 'resources:crate.glb'),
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
        source: 'a',
        preload: SceneLoad.eager,
      ),
      'shop': const SceneModelProperties(source: 'b'),
    });
    expect(scene.eager.map((model) => model.name), ['crate']);

    final all = models({
      'crate': const SceneModelProperties(source: 'a'),
      'shop': const SceneModelProperties(source: 'b', preload: SceneLoad.lazy),
    }, preload: SceneLoad.eager);
    expect(all.eager.map((model) => model.name), ['crate']);
  });

  test(
    'preload: the eager ones in a row, with their place and progress',
    () async {
      final scene = models({
        'crate': const SceneModelProperties(
          source: 'a',
          preload: SceneLoad.eager,
        ),
        'lazy': const SceneModelProperties(source: 'b'),
        'shop': const SceneModelProperties(
          source: 'c',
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
          source: 'missing',
          preload: SceneLoad.eager,
        ),
        'shop': const SceneModelProperties(
          source: 'c',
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
      'crate': const SceneModelProperties(source: 'a'),
    })['crate'];

    await expectLater(crate.load(), throwsStateError);
    expect(importer.imported, isEmpty);
    expect(crate.state, SceneModelState.failed);
  });

  group('a model at an address', () {
    SceneModels remote(
      String source, {
      FakeTransport? transport,
      bool allowInsecure = false,
    }) => SceneModels(
      properties: SceneProperties(
        models: {'crate': SceneModelProperties(source: source)},
      ),
      resources: FakeResources(const {}),
      engine: SceneEngine(backend: backend, events: events),
      importer: importer,
      events: events,
      transport: transport,
      allowInsecure: allowInsecure,
    );

    test('is read with one GET through the app\'s transport', () async {
      final transport = FakeTransport();
      final crate = remote(
        'https://cdn.example.com/crate.glb',
        transport: transport,
      )['crate'];

      await crate.load();

      expect(crate.resource, isA<RemoteModelResource>());
      expect(transport.requests.single.method, HttpMethod.get);
      expect(
        transport.requests.single.url,
        Uri.parse('https://cdn.example.com/crate.glb'),
      );
      expect(crate.bytes, 2);
      // The app's transport is the app's to close.
      expect(transport.closed, isFalse);
    });

    test('http is refused unless allowed', () async {
      final transport = FakeTransport();
      final refused = remote(
        'http://cdn.example.com/crate.glb',
        transport: transport,
      )['crate'];
      await expectLater(
        refused.load(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('spring.remote.allow-insecure'),
          ),
        ),
      );
      expect(transport.requests, isEmpty);

      final allowed = remote(
        'http://cdn.example.com/crate.glb',
        transport: transport,
        allowInsecure: true,
      )['crate'];
      await allowed.load();
      expect(transport.requests, hasLength(1));
    });

    test('a status that is not a success fails the load', () async {
      final crate = remote(
        'https://cdn.example.com/crate.glb',
        transport: FakeTransport(status: 404),
      )['crate'];
      await expectLater(
        crate.load(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('404'),
          ),
        ),
      );
      expect(crate.state, SceneModelState.failed);
    });
  });

  test('hidden: the debug switch notifies', () {
    final crate = models({
      'crate': const SceneModelProperties(source: 'a'),
    })['crate'];
    var notified = 0;
    crate.addListener(() => notified++);

    crate.hidden = true;
    crate.hidden = true;

    expect(crate.hidden, isTrue);
    expect(notified, 1);
  });
}
