// The generative UI mode on a scripted model (MockChatModel, no
// network): chosen in the settings sheet, the model's surfaces drawn
// with the app's components, the settings in each request through the
// SettingsAdvisor, a reservation handled by the app's bean (no new turn),
// a rating sent to the model as the next turn.
import 'package:ai_chat/spring_gen/main.spring.dart';
import 'package:ai_chat/src/generative_ui/reservations.dart';
import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:ai_chat/src/settings/settings_drawer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  testWidgets('the settings sheet switches the mode', (tester) async {
    await showApp(tester, app.context);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generative UI'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(SettingsDrawer))).pop();
    await tester.pumpAndSettle();

    expect(app.getBean<ChatSettings>().mode, ChatMode.generativeUi);
    expect(find.text('What is the weather in Paris?'), findsOneWidget);
  });

  testWidgets('a weather card from the model, the settings in its request', (
    tester,
  ) async {
    final reply = surfaceReply(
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
          'summary': 'A mild spring day.',
        },
      ],
    );
    model.respondStream([reply.substring(0, 40), reply.substring(40)]);
    await showGenerativeUi(tester);
    app.getBean<ChatSettings>().temperature = 0.3;

    await tester.tap(find.text('What is the weather in Paris?'));
    await settle(tester);

    expect(find.text('Here is the weather.'), findsOneWidget);
    expect(find.text('Paris'), findsOneWidget);
    expect(find.text('21 °C, sunny'), findsOneWidget);
    final prompt = model.prompts.single;
    final system = prompt.systemMessage!.text;
    expect(system, startsWith(app.getBean<ChatSettings>().systemPrompt));
    expect(system, contains('WeatherCard'));
    // Only the app's components are offered, none of the basic catalog's.
    expect(system, isNot(contains('"TextField"')));
    expect((prompt.options! as OllamaChatOptions).temperature, 0.3);
  });

  testWidgets('a reservation is handled by the app: no new turn; then a new '
      'conversation', (
    tester,
  ) async {
    model.respondStream([
      surfaceReply(
        'Here is a book for you.',
        catalogId: catalogId(),
        surfaceId: 'book-sea',
        components: [
          {
            'id': 'root',
            'component': 'BookCard',
            'title': 'The Old Man and the Sea',
            'author': 'Ernest Hemingway',
            'editions': ['e1', 'e2'],
          },
          for (final (id, format, available) in [
            ('e1', 'Hardcover', false),
            ('e2', 'Paperback', true),
          ])
            {
              'id': id,
              'component': 'BookEdition',
              'format': format,
              'available': available,
              'onReserve': {
                'event': {'name': 'ReserveEdition'},
              },
            },
        ],
      ),
    ]);
    await showGenerativeUi(tester);
    await tester.tap(find.text('Recommend a book about the sea.'));
    await settle(tester);

    expect(find.text('Ernest Hemingway'), findsOneWidget);
    expect(find.text('Hardcover'), findsOneWidget);
    await tester.tap(find.text('Paperback, on the shelf'));
    await settle(tester);

    expect(find.text('Reserved: Paperback.'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_added_outlined), findsOneWidget);
    expect(app.getBean<Reservations>().reserved, {
      'The Old Man and the Sea': 'Paperback',
    });
    expect(model.prompts, hasLength(1));

    // One reservation per title: the other edition is no longer tappable.
    await tester.tap(find.text('Hardcover'), warnIfMissed: false);
    await settle(tester);
    expect(app.getBean<Reservations>().reserved, {
      'The Old Man and the Sea': 'Paperback',
    });

    // A new conversation: no surfaces, no reservations.
    await tester.tap(find.byTooltip('New conversation'));
    await settle(tester);
    expect(find.text('The Old Man and the Sea'), findsNothing);
    expect(find.text('Recommend a book about the sea.'), findsOne);
    expect(app.getBean<Reservations>().reserved, isEmpty);
  });

  testWidgets('a rating: the stars bound to the surface, sent to the model', (
    tester,
  ) async {
    model
      ..respondStream([
        surfaceReply(
          'How do you like it?',
          catalogId: catalogId(),
          surfaceId: 'rating',
          dataModel: {'stars': 0},
          components: [
            {
              'id': 'root',
              'component': 'Rating',
              'label': 'This app',
              'stars': {'@path': '/stars'},
              'onSend': {
                'event': {'name': 'SendRating'},
              },
            },
          ],
        ),
      ])
      ..respondStream(['Thank you for the four stars!']);
    await showGenerativeUi(tester);
    await tester.tap(find.text('Ask me to rate this app.'));
    await settle(tester);

    await tester.tap(find.byTooltip('4 of 5'));
    await settle(tester);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    await tester.tap(find.text('Send'));
    await settle(tester);

    // No handler of SendRating in the app: the next turn, with the data.
    expect(model.prompts, hasLength(2));
    final turn = model.prompts.last.messages.last.text;
    expect(turn, contains('"SendRating"'));
    expect(turn, contains('"stars":4'));
    expect(find.text('Thank you for the four stars!'), findsOneWidget);
  });
}
