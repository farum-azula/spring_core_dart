// The view of a conversation: it follows the newest entry as entries come
// and the model's text grows, unless the user scrolled up; what was sent
// to the model and the errors are shown in debug builds only, unless told
// otherwise.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

import 'spring_gen/app/library_app.spring.dart';

final _library = BeanModule(
  'library',
  [
    for (final definition in $application.definitions)
      if (definition.name != 'application') definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

Future<A2uiCatalog> _catalog() async {
  A2uiCatalog? catalog;
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
      .withUserConfiguration(_library)
      .withPropertyValues(['spring.application.name=library'])
      .runAsync((context) async {
        catalog = context.getBean<A2uiCatalog>();
      });
  return catalog!;
}

/// A model whose every streamed reply the test writes ([reply]).
final class _Writer implements ChatModel {
  final _replies = <StreamController<String>>[];

  /// The reply being written: the last prompt's.
  StreamController<String> get reply => _replies.last;

  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Future<ChatResponse> call(Prompt prompt) =>
      throw UnsupportedError('The view streams');

  @override
  Stream<ChatResponse> stream(Prompt prompt) {
    final reply = StreamController<String>();
    _replies.add(reply);
    return reply.stream.map(
      (chunk) => ChatResponse([Generation(AssistantMessage.text(chunk))]),
    );
  }
}

void main() {
  testWidgets('it follows the newest entry, and the text as it grows; not '
      'once the user scrolled up, again once they are back at the end', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = _Writer();
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiConversationView(conversation),
      ),
    );
    Future<void> write(String text) async {
      model.reply.add(text);
      await tester.pump();
      await tester.pump();
    }

    for (var i = 0; i < 4; i++) {
      unawaited(conversation.send('Question $i'));
      await tester.pump();
      await write('Answer $i.\n' * 10);
      await model.reply.close();
      await tester.pump();
    }
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.maxScrollExtent, greaterThan(300));
    expect(position.pixels, position.maxScrollExtent);

    unawaited(conversation.send('Question 4'));
    await tester.pump();
    await write('Answer 4.\n');
    expect(position.pixels, position.maxScrollExtent);

    // The user scrolls up to read: the text that comes leaves the view.
    await tester.drag(find.byType(Scrollable), const Offset(0, 120));
    await tester.pump();
    final reading = position.pixels;
    expect(reading, lessThan(position.maxScrollExtent - 100));
    await write('More.\n' * 6);
    expect(position.pixels, reading);

    // Back at the end, it follows again.
    await tester.drag(find.byType(Scrollable), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(position.pixels, position.maxScrollExtent);
    final end = position.maxScrollExtent;
    await write('Even more.\n' * 6);
    expect(position.maxScrollExtent, greaterThan(end));
    expect(position.pixels, position.maxScrollExtent);
    await model.reply.close();
    await tester.pump();
  });

  testWidgets('what was sent to the model and the errors: shown in debug '
      'builds, always with showDiagnostics: true, never with false', (
    tester,
  ) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final card = {
      'version': '1.0',
      'createSurface': {
        'surfaceId': 'library',
        'catalogId': catalog.id,
        'components': [
          {
            'id': 'root',
            'component': 'BookCard',
            'title': 'Dune',
            'author': 'Frank Herbert',
            'year': 1965,
            'editions': ['a0'],
          },
          {'id': 'a0', 'component': 'BookEdition', 'format': 'Hardcover'},
        ],
      },
    };
    // One edition, two are needed: an error the model is asked to correct.
    final model = MockChatModel()
      ..respondStream([
        'A book.\n<a2ui-json>\n${jsonEncode([card])}\n</a2ui-json>',
      ])
      ..respondStream(['Sorry.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Recommend a book'));
    while (conversation.busy) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    Future<void> show(Widget view) => tester.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: view),
    );

    expect(kDebugMode, isTrue);
    await show(A2uiConversationView(conversation));
    expect(
      find.textContaining('VALIDATION_FAILED on "library"'),
      findsOneWidget,
    );
    expect(find.text('error VALIDATION_FAILED'), findsOneWidget);

    await show(A2uiConversationView(conversation, showDiagnostics: false));
    expect(find.textContaining('VALIDATION_FAILED'), findsNothing);
    expect(find.text('Recommend a book'), findsOneWidget);
    expect(find.text('Sorry.'), findsOneWidget);

    await show(A2uiConversationView(conversation, showDiagnostics: true));
    expect(find.textContaining('VALIDATION_FAILED'), findsNWidgets(2));
  });
}
