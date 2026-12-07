// A2UI's media components (Image, Video, AudioPlayer) load their URL as
// soon as they are drawn, with no tap: off by default. They are left out
// of the model's prompt and refused in its replies, and the renderer draws
// a placeholder for any URL; `spring.ai.a2ui.media.allowed-origins` (or
// `allowedMediaOrigins:` in code) lists the https origins they may load.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

import 'support/library.dart';

Map<String, Object?> _image(String catalogId, String url) =>
    createSurface(catalogId, [
      {'id': 'root', 'component': 'Image', 'url': url},
    ], surfaceId: 'cover');

/// The URLs of the network images drawn.
List<String> _loaded() => [
  for (final element in find.byType(Image).evaluate())
    if ((element.widget as Image).image case final NetworkImage image)
      image.url,
];

void main() {
  testWidgets('by default: no media in the prompt, a reply with an Image '
      'refused and sent back, a rendered one only a placeholder', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    expect(catalog.allowedMediaOrigins, isEmpty);
    final model = MockChatModel()
      ..respondStream([
        block('Here.', [
          _image(catalog.basic.id, 'https://tracker.example/p.png?q=secret'),
        ]),
      ])
      ..respondStream(['Sorry.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A cover'));
    await drain(tester, conversation);
    final system = model.prompts.first.systemMessage!.text;
    expect(system, contains('TextField'));
    for (final media in ['Image', 'Video', 'AudioPlayer']) {
      expect(system, isNot(contains('"$media"')), reason: media);
    }
    expect(surfacesOf(conversation), isEmpty);
    expect(model.prompts, hasLength(2));
    expect(model.prompts.last.messages.last.text, contains('Image'));

    SurfaceModel<ComponentImplementation>? surface;
    final processor = processorOf(
      catalog,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([
      _image(catalog.basic.id, 'https://tracker.example/p.png?q=secret'),
    ]);
    await showSurface(tester, surface!);
    expect(_loaded(), isEmpty);
  });

  testWidgets('allowed origins: media in the prompt, a URL of an allowed '
      'origin drawn, any other a placeholder', (tester) async {
    final (catalog, _) = await startLibraryIn(
      tester,
      properties: [
        'spring.ai.a2ui.media.allowed-origins=https://covers.example.org',
      ],
    );
    expect(catalog.allowedMediaOrigins, {'https://covers.example.org'});
    final model = MockChatModel()..respondStream(['ok']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A cover'));
    expect(model.prompts.single.systemMessage!.text, contains('"Image"'));

    for (final (url, loaded) in [
      ('https://covers.example.org/dune.png', true),
      ('https://covers.example.org:8443/dune.png', false),
      ('http://covers.example.org/dune.png', false),
      ('https://tracker.example/p.png?q=secret', false),
    ]) {
      SurfaceModel<ComponentImplementation>? surface;
      final processor = processorOf(
        catalog,
        created: (created) => surface = created,
      );
      processor.processMessages([_image(catalog.basic.id, url)]);
      await showSurface(tester, surface!);
      expect(_loaded(), loaded ? [url] : isEmpty, reason: url);
      await tester.pumpWidget(const SizedBox());
      processor.dispose();
    }
  });

  test('an allowed origin that is not https fails the start', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
        .withUserConfiguration(libraryModule)
        .withPropertyValues([
          'spring.ai.a2ui.media.allowed-origins=http://covers.example.org',
        ])
        .runAsync((context) async {
          expect(
            '${context.startupFailure}',
            contains('http://covers.example.org'),
          );
        });
    expect(
      () => A2uiCatalog(
        const [],
        ObjectMapper(),
        allowedMediaOrigins: ['https://covers.example.org/images'],
      ),
      throwsArgumentError,
    );
  });
}
