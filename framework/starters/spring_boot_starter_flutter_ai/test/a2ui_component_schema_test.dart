// A component the catalog has a schema of but no widget for (an
// A2uiComponentSchema the server and the app share, no A2uiComponent in
// the app): the model may use it, the app draws nothing in its place and
// logs it once.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show captureLogs;

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';
import 'support/library.dart';

A2uiCatalog _catalog() => A2uiCatalog(
  [A2uiComponent<BookCard>((card, ui) => Text(card.title))],
  ObjectMapper(
    introspector: Introspector(introspections: $application.introspections),
  ),
  schemas: const [A2uiComponentSchema<ShelfNotice>()],
  id: 'shelf:a2ui/v1',
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);

void main() {
  final logs = captureLogs();

  test('a schema without a widget is in the catalog the model is told of', () {
    final catalog = _catalog();
    final components =
        catalog.document()['components']! as Map<String, Object?>;
    expect(components.keys, containsAll(['BookCard', 'ShelfNotice']));
  });

  testWidgets('a component without a widget draws nothing and is logged '
      'once', (tester) async {
    final catalog = _catalog();
    final drawn = <SurfaceModel<ComponentImplementation>>[];
    final processor = processorOf(catalog, created: drawn.add);
    processor.processMessages([
      createSurface(catalog.id, [
        {
          'id': 'root',
          'component': 'ShelfNotice',
          'display_label': 'Closed on Sunday',
        },
      ]),
    ]);
    await showSurface(tester, drawn.single);
    await showSurface(tester, drawn.single);
    expect(find.text('Closed on Sunday'), findsNothing);
    expect(tester.takeException(), isNull);
    final warnings = [
      for (final message in logs.messages)
        if (message.contains('ShelfNotice')) message,
    ];
    expect(warnings, hasLength(1));
    expect(warnings.single, contains('A2uiComponent<ShelfNotice>'));
  });
}
