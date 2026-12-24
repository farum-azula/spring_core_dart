// The two parts of a catalog that are in libraries apart, the widgets of
// the basic catalog and the reply format: the starter's bean has them, a
// catalog built in code is given them, and one asked for a part it has not
// says which and where it is.
import 'package:a2ui_agent/a2ui_agent.dart' show InferenceFormat;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, MaterialApp;
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

import 'support/library.dart';

/// The Material widgets, those of [changed] in their place: another builder,
/// or none for `null`.
class _Widgets implements A2uiBasicWidgets {
  const _Widgets(this.changed);

  final Map<String, ComponentWidgetBuilder?> changed;

  @override
  Map<String, ComponentWidgetBuilder> get builders => {
    for (final MapEntry(key: name, value: builder) in {
      ...const A2uiMaterialWidgets().builders,
      ...changed,
    }.entries)
      name: ?builder,
  };
}

Widget _empty(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) => const SizedBox.shrink();

/// A notation of the application's own: Express, noting the catalogs it is
/// opened with.
class _OwnNotation extends InferenceFormatFactory {
  final opened = <String>[];

  @override
  InferenceFormat createFormat(
    List<CatalogApi> catalogs, {
    List<List<AgentToRendererMessage>> examples = const [],
  }) {
    opened.addAll([for (final catalog in catalogs) catalog.id]);
    return const ExpressFormatFactory().createFormat(
      catalogs,
      examples: examples,
    );
  }
}

/// A format that is never opened.
class _OwnFormat implements A2uiReplyFormat {
  const _OwnFormat();

  @override
  A2uiReplySession open(
    A2uiCatalogSchema catalog, {
    ModelCapabilities? capabilities,
    Set<String>? components,
  }) => throw UnimplementedError();
}

Matcher _stateError(List<String> parts) => throwsA(
  isA<StateError>().having(
    (error) => error.message,
    'message',
    stringContainsInOrder(parts),
  ),
);

ChatClient _client() => ChatClient.create(MockChatModel());

void main() {
  test("the starter's catalog has both parts, without configuration", () async {
    final (catalog, _) = await startLibrary();
    expect(catalog.replyFormat, isA<A2uiAgentReplyFormat>());
    expect(
      catalog.basic.components.keys,
      unorderedEquals(catalog.schema.basic.components.keys),
    );
    A2uiConversation(_client(), catalog).dispose();
  });

  test("the application's beans of the two parts replace the starter's", () {
    return const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
        .withBean<A2uiBasicWidgets>(() => const _Widgets({'Divider': null}))
        .withBean<A2uiReplyFormat>(() => const _OwnFormat())
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final catalog = context.getBean<A2uiCatalog>();
          expect(catalog.replyFormat, isA<_OwnFormat>());
          expect(() => catalog.basic, _stateError(['_Widgets', 'Divider']));
        });
  });

  test('the basic catalog is the one the model is told of, whatever draws '
      'it', () {
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      basicWidgets: const _Widgets({'Divider': _empty}),
    );
    final told = catalog.schema.basic;
    expect(catalog.basic.toJson(), told.toJson());
    expect(catalog.basic.functions, told.functions);
  });

  testWidgets("the application's own widget is drawn, the others beside it, "
      'their functions running', (tester) async {
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      basicWidgets: _Widgets({
        'Divider': (context, node, props, buildChild) => const Text('* * *'),
      }),
    );
    late SurfaceModel<ComponentImplementation> surface;
    final errors = <String>[];
    final processor = processorOf(
      catalog,
      errors: errors,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([
      createSurface(catalog.basic.id, [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['total', 'line'],
        },
        {
          'id': 'total',
          'component': 'Text',
          'text': {
            '@call': 'formatNumber',
            'args': {'value': 1200},
          },
        },
        {'id': 'line', 'component': 'Divider'},
      ]),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: A2uiSurface(surface: surface)),
      ),
    );
    await tester.pumpAndSettle();
    expect(errors, isEmpty);
    expect(find.text('* * *'), findsOneWidget);
    expect(find.textContaining('1,200', findRichText: true), findsOneWidget);
  });

  test('widgets that are not those of the basic catalog are refused, each '
      'name in one error', () {
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      basicWidgets: const _Widgets({
        'Divider': null,
        'Slider': null,
        'Dividor': _empty,
      }),
    );
    expect(
      () => catalog.basic,
      _stateError(['_Widgets', 'Divider, Slider', 'Dividor']),
    );
  });

  test('a conversation names every part its catalog lacks, in one error', () {
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      id: 'library:a2ui/v1',
    );
    expect(
      () => A2uiConversation(_client(), catalog),
      _stateError([
        'library:a2ui/v1',
        "import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart'",
        "import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart'",
        'basicWidgets: const A2uiMaterialWidgets()',
        'replyFormat: const A2uiAgentReplyFormat()',
        'A2uiBasicWidgets basicWidgets, A2uiReplyFormat replyFormat',
      ]),
    );
    // One that needs no reply format is told of the widgets alone.
    expect(
      () => A2uiConversation.remote((_) => const Stream.empty(), catalog),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          allOf(contains('basicWidgets'), isNot(contains('replyFormat'))),
        ),
      ),
    );
  });

  test("a notation of the application's own is a format factory", () {
    final notation = _OwnNotation();
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: A2uiAgentReplyFormat(notation),
    );
    A2uiConversation(_client(), catalog).dispose();
    expect(notation.opened, contains(catalog.basic.id));
  });

  test('a catalog built without the widgets names them and their import, '
      'before anything is drawn', () {
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final named = _stateError([
      'basicWidgets',
      "import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart'",
      'const A2uiMaterialWidgets()',
    ]);
    expect(() => catalog.basic, named);
    expect(catalog.processor, named);
    expect(() => A2uiConversation(_client(), catalog), named);
    // What describes the catalog needs no widget.
    expect(catalog.document(), containsPair('catalogId', catalog.id));
  });

  test('a catalog built without the reply format names it and its import; a '
      "conversation's own format, or an agent on a server, needs none", () {
    final catalog = A2uiCatalog(
      const [],
      ObjectMapper(),
      basicWidgets: const A2uiMaterialWidgets(),
    );
    expect(
      () => A2uiConversation(_client(), catalog),
      _stateError([
        'replyFormat',
        "import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart'",
        'const A2uiAgentReplyFormat()',
      ]),
    );
    A2uiConversation(
      _client(),
      catalog,
      format: const A2uiAgentReplyFormat(ExpressFormatFactory()),
    ).dispose();
    A2uiConversation.remote((_) => const Stream.empty(), catalog).dispose();
  });

  // No implementation of the video_player plugin is registered here, as on
  // Windows and Linux: its default one throws at the first call.
  for (final name in ['Video', 'AudioPlayer']) {
    testWidgets('$name on a platform without a player draws its fallback', (
      tester,
    ) async {
      final catalog = A2uiCatalog(
        const [],
        ObjectMapper(),
        basicWidgets: const A2uiMaterialWidgets(),
        allowedMediaOrigins: const ['https://media.example.org'],
      );
      late SurfaceModel<ComponentImplementation> surface;
      final errors = <String>[];
      final processor = processorOf(
        catalog,
        errors: errors,
        created: (created) => surface = created,
      );
      addTearDown(processor.dispose);
      processor.processMessages([
        createSurface(catalog.basic.id, [
          {
            'id': 'root',
            'component': name,
            'url': 'https://media.example.org/reading',
          },
        ]),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(child: A2uiSurface(surface: surface)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(errors, isEmpty);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      expect(
        find.byIcon(Icons.videocam_off),
        name == 'Video' ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  }
}
