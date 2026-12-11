// The app's A2UI functions on a scripted model (MockChatModel, no
// network): `fahrenheit`, an A2uiFunction bean, called by the renderer
// from a WeatherCard's summary; `reservationOf`, an @A2uiFunctionMapping
// method of Reservations, called by the model through
// callRendererFunction, its answer sent back as the next turn.
import 'package:ai_chat/spring_gen/main.spring.dart';
import 'package:ai_chat/src/generative_ui/components/book_card.dart';
import 'package:ai_chat/src/generative_ui/components/book_edition.dart';
import 'package:ai_chat/src/generative_ui/reservations.dart';
import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import 'support/app.dart';

void main() {
  final model = MockChatModel();
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<ChatModel>(model)],
  );

  setUp(() {
    app.markDirty();
    model.reset();
  });

  String catalogId() => app.getBean<A2uiCatalog>().id;

  Future<void> showGenerativeUi(WidgetTester tester) async {
    await showApp(tester, app.context);
    app.getBean<ChatSettings>().mode = ChatMode.generativeUi;
    await tester.pump();
  }

  test('the catalog has both functions, the model may call only '
      'reservationOf', () {
    final functions = {
      for (final function in app.getBean<A2uiCatalog>().functions)
        function.name: function.allowedCallers,
    };
    expect(functions, {
      'fahrenheit': AllowedCallers.rendererOnly,
      'reservationOf': AllowedCallers.rendererOrAgent,
    });
  });

  testWidgets('a summary calls fahrenheit: the renderer draws its value', (
    tester,
  ) async {
    model.respondStream([
      surfaceReply(
        'Here is the weather.',
        catalogId: catalogId(),
        surfaceId: 'weather',
        components: [
          {
            'id': 'root',
            'component': 'WeatherCard',
            'city': 'Paris',
            'condition': 'sunny',
            'temperature': 21,
            'summary': {
              '@call': 'fahrenheit',
              'args': {'degrees': 21},
            },
          },
        ],
      ),
    ]);
    await showGenerativeUi(tester);
    await tester.tap(find.text('What is the weather in Paris?'));
    await settle(tester);

    expect(find.text('21 °C, sunny'), findsOneWidget);
    expect(find.text('70 °F'), findsOneWidget);
    expect(model.prompts, hasLength(1));
  });

  testWidgets('the model asks reservationOf: the answer from the device goes '
      'back to it as the next turn', (tester) async {
    app.getBean<Reservations>().reserve(
      const BookCard(
        title: 'Moby-Dick',
        author: 'Herman Melville',
        editions: [BookEdition(format: 'Paperback')],
      ),
      const BookEdition(format: 'Paperback'),
    );
    model
      ..respondStream([
        'Let me check.\n<a2ui-json>\n[{"version":"1.0",'
            '"callRendererFunction":{"functionCallId":"r1",'
            '"callFunction":{"@call":"reservationOf",'
            '"catalogId":"${catalogId()}",'
            '"args":{"title":"Moby-Dick"}}}}]\n</a2ui-json>',
      ])
      ..respondStream(['You reserved the paperback.']);
    await showGenerativeUi(tester);
    await tester.tap(find.text('Recommend a book about the sea.'));
    await settle(tester);
    await settle(tester);

    expect(model.prompts, hasLength(2));
    final turn = model.prompts.last.messages.last.text;
    expect(turn, contains('"rendererFunctionResponse"'));
    expect(turn, contains('"value":"Paperback"'));
    expect(find.text('You reserved the paperback.'), findsOneWidget);
  });
}
