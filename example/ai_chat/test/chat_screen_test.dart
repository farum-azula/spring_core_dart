// The plain chat on a scripted model (MockChatModel, no network): the
// answer streamed into its bubble, the settings sent as the request's
// options, the earlier turns remembered by the session, a new
// conversation that forgets them.
//
// Flutter widget tests have no declarative form (a @SpringBootTest
// class): the application starts with springBootTest(...).
import 'package:ai_chat/spring_gen/main.spring.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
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
    app.markDirty(); // fresh settings and conversations for every test
    model.reset();
  });

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('message')), text);
    await tester.tap(find.byTooltip('Send'));
    await settle(tester);
  }

  testWidgets('an answer streams into its bubble, sent with the settings', (
    tester,
  ) async {
    model.respondStream(['Hel', 'lo, ', 'Ann!']);
    await showApp(tester, app.context);
    expect(find.text('Ask anything.'), findsOneWidget);

    app.getBean<ChatSettings>()
      ..temperature = 0.2
      ..systemPrompt = 'You are terse.';
    await send(tester, 'Hi, I am Ann.');

    expect(find.text('Hi, I am Ann.'), findsOneWidget);
    expect(find.text('Hello, Ann!'), findsOneWidget);
    final prompt = model.prompts.single;
    expect(prompt.systemMessage!.text, 'You are terse.');
    final options = prompt.options! as OllamaChatOptions;
    expect(options.temperature, 0.2);
    expect(options.think, OllamaThinkOption.disabled);
  });

  testWidgets('the session remembers the turns; a new conversation does not', (
    tester,
  ) async {
    model
      ..respondStream(['Hello, Ann!'])
      ..respondStream(['You are Ann.'])
      ..respondStream(['I do not know.']);
    await showApp(tester, app.context);
    await send(tester, 'Hi, I am Ann.');
    await send(tester, 'Who am I?');

    // The system prompt, then the session's turns, then the question.
    expect(
      [for (final message in model.prompts.last.messages.skip(1)) message.text],
      ['Hi, I am Ann.', 'Hello, Ann!', 'Who am I?'],
    );

    await tester.tap(find.byTooltip('New conversation'));
    await settle(tester);
    expect(find.text('Ask anything.'), findsOneWidget);
    await send(tester, 'Who am I?');
    expect(
      [for (final message in model.prompts.last.messages.skip(1)) message.text],
      ['Who am I?'],
    );
  });

  testWidgets('streaming off: the answer comes whole', (tester) async {
    model.respond('All at once.');
    await showApp(tester, app.context);
    app.getBean<ChatSettings>().streaming = false;
    await send(tester, 'Hello');
    expect(find.text('All at once.'), findsOneWidget);
  });
}
