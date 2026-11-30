// The app against a real Ollama (`ollama serve`, with qwen3:1.7b pulled),
// through its screens as a user works them: the app itself, started by
// its SpringApplicationWidget, whose context (and the HTTP client's idle
// connection to Ollama) closes with the widget when the test ends.
// Skipped unless OLLAMA_LIVE is set; OLLAMA_RUNS repeats the book
// scenarios (once by default), at the app's own temperature, each run
// printing a `LIVE ...` line of what it got:
//
//   OLLAMA_LIVE=1 flutter test test/live/
//   OLLAMA_LIVE=1 OLLAMA_RUNS=5 flutter test test/live/
@Tags(['live'])
library;

import 'dart:io';

import 'package:ai_chat/spring_gen/main.spring.dart';
import 'package:ai_chat/src/chat/chat_conversation.dart';
import 'package:ai_chat/src/generative_ui/components/rating_view.dart';
import 'package:ai_chat/src/generative_ui/components/weather_card_view.dart';
import 'package:ai_chat/src/generative_ui/generative_ui.dart';
import 'package:ai_chat/src/home/home_page.dart';
import 'package:ai_chat/src/messages/message_author.dart';
import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import '../support/app.dart';

final _live = Platform.environment['OLLAMA_LIVE'] != null;
final _runs = int.tryParse(Platform.environment['OLLAMA_RUNS'] ?? '') ?? 1;

/// Lets the app work for real until [done], two minutes at most.
Future<void> _until(
  WidgetTester tester,
  bool Function() done,
  String what,
) async {
  final deadline = DateTime.now().add(const Duration(minutes: 2));
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for $what');
    }
    await settle(tester);
  }
}

/// Starts the app as `main` does; the context of its page.
Future<BuildContext> _start(WidgetTester tester) async {
  await tester.pumpWidget(
    SpringApplicationWidget(
      application: () => springApplication,
      home: const HomePage(),
    ),
  );
  await _until(
    tester,
    () => find.byType(HomePage).evaluate().isNotEmpty,
    'the app',
  );
  return tester.element(find.byType(HomePage));
}

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('message')), text);
  await tester.tap(find.byTooltip('Send'));
  await settle(tester);
}

/// The generative UI's conversation, its mode chosen.
Future<A2uiConversation> _generativeUi(
  WidgetTester tester,
  BuildContext page,
) async {
  page.bean<ChatSettings>().mode = ChatMode.generativeUi;
  await settle(tester);
  return page.bean<GenerativeUi>().conversation;
}

/// What the renderer reported, the errors sent to the model and the
/// failed turns, since [from].
List<String> _errors(A2uiConversation conversation, int from) => [
  for (final entry in conversation.entries.skip(from))
    if (entry.kind == A2uiEntryKind.error ||
        entry.kind == A2uiEntryKind.failure ||
        (entry.kind == A2uiEntryKind.sent && entry.text.startsWith('error')))
      entry.text,
];

/// The titles of the BookCard surfaces since [from].
List<String> _titles(A2uiConversation conversation, int from) => [
  for (final entry in conversation.entries.skip(from))
    if (entry.surface?.componentsModel.get('root') case final root?
        when root.type == 'BookCard')
      '${root.properties['title']}',
];

void main() {
  // flutter_test answers every HttpClient with 400: these tests call
  // Ollama.
  setUpAll(() => HttpOverrides.global = null);

  testWidgets(
    'the chat: an answer, and the next turn remembers the first',
    (tester) async {
      final page = await _start(tester);
      page.bean<ChatSettings>().temperature = 0;
      final conversation = page.bean<ChatConversation>();

      await _send(tester, 'My name is Ann. Just say hello.');
      await _until(tester, () => !conversation.busy, 'the first answer');
      await _send(tester, 'What is my name? Reply with the name only.');
      await _until(tester, () => !conversation.busy, 'the second answer');

      final answer = conversation.messages.last;
      expect(answer.author, MessageAuthor.model);
      expect(answer.text, contains('Ann'));
    },
    skip: !_live,
  );

  testWidgets(
    'generative UI: a weather card, and a rating sent back to the model',
    (tester) async {
      final page = await _start(tester);
      page.bean<ChatSettings>().temperature = 0;
      final conversation = await _generativeUi(tester, page);

      await tester.tap(find.text('What is the weather in Paris?'));
      await _until(
        tester,
        () => find.byType(WeatherCardView).evaluate().isNotEmpty,
        'the weather card',
      );
      final card = tester.widget<WeatherCardView>(find.byType(WeatherCardView));
      expect(card.card.city, contains('Paris'));
      await _until(tester, () => !conversation.busy, 'the end of the turn');

      await _send(tester, 'Ask me to rate this app.');
      await _until(
        tester,
        () => find.byType(RatingView).evaluate().isNotEmpty,
        'the rating',
      );
      await _until(tester, () => !conversation.busy, 'the end of the turn');
      await tester.ensureVisible(find.byTooltip('4 of 5'));
      await tester.tap(find.byTooltip('4 of 5'));
      await settle(tester);
      final before = conversation.entries.length;
      await tester.tap(find.text('Send'));
      await _until(
        tester,
        () => conversation.entries
            .skip(before)
            .any((entry) => entry.kind == A2uiEntryKind.model),
        "the model's answer to the rating",
      );
      expect(
        conversation.entries.skip(before).map((entry) => entry.kind),
        contains(A2uiEntryKind.sent),
      );
    },
    skip: !_live,
  );

  for (var run = 1; run <= _runs; run++) {
    testWidgets(
      'generative UI, run $run: a book about the sea, then three for a long '
      'train journey, each a BookCard surface, no error and no error turn',
      (tester) async {
        final page = await _start(tester);
        final conversation = await _generativeUi(tester, page);

        await tester.tap(find.text('Recommend a book about the sea.'));
        await settle(tester);
        await _until(tester, () => !conversation.busy, 'the book');
        final one = _titles(conversation, 0);
        final oneErrors = _errors(conversation, 0);
        debugPrint('LIVE run $run sea: $one errors: $oneErrors');

        final from = conversation.entries.length;
        await _send(tester, 'Recommend three books for a long train journey.');
        await _until(tester, () => !conversation.busy, 'the books');
        final three = _titles(conversation, from);
        final threeErrors = _errors(conversation, from);
        debugPrint('LIVE run $run train: $three errors: $threeErrors');

        expect(one, hasLength(1));
        expect(oneErrors, isEmpty);
        expect(three, hasLength(3));
        expect(threeErrors, isEmpty);
      },
      skip: !_live,
    );
  }
}
