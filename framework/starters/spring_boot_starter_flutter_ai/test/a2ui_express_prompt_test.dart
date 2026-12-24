// The Express prompt of the app's components: a binding or a template is
// not ruled out for a property that takes one (a list of children, a
// child and the data are no "(static)" properties), a child is a
// "(component ID)", and the default instructions teach how Express asks
// for the data model of a surface.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';
import 'support/library.dart';

A2uiCatalog _shelves() => A2uiCatalog(
  [
    A2uiComponent<Shelf>((shelf, ui) => const SizedBox()),
    A2uiComponent<BookCard>((card, ui) => const SizedBox()),
    A2uiComponent<BookEdition>((edition, ui) => const SizedBox()),
  ],
  ObjectMapper(
    introspector: Introspector(introspections: $application.introspections),
  ),
  id: 'shelf:a2ui/v1',
  basicWidgets: const A2uiMaterialWidgets(),
  replyFormat: const A2uiAgentReplyFormat(),
);

Future<String> _system(
  WidgetTester tester,
  A2uiCatalog catalog, {
  required int window,
}) async {
  final model = MockChatModel()..respondStream(['ok']);
  final conversation = A2uiConversation(
    ChatClient.builder(model).build(),
    catalog,
    capabilities: ModelCapabilities(contextWindow: window),
    components: {
      for (final component in catalog.components) catalog.nameOf(component),
    },
  );
  addTearDown(conversation.dispose);
  await tester.runAsync(() => conversation.send('x'));
  return model.prompts.last.messages.first.text;
}

// The component signatures of the prompt, rule 13's own "(static)" left
// out.
String _signatures(String system) {
  final start = system.indexOf('Positional Component Signatures');
  return system.substring(
    start,
    system.indexOf('Positional Function Signatures', start),
  );
}

void main() {
  testWidgets('Express: the signatures of the app\'s components mark a list '
      'of children and a child as such, nothing as static', (tester) async {
    final system = await _system(tester, _shelves(), window: 8192);
    expect(system, contains('<a2ui>'));
    final signatures = _signatures(system);
    expect(signatures, contains('• BookCard(title, author, year, editions)'));
    expect(signatures, contains('• Shelf(label, featured (component ID))'));
    expect(signatures, isNot(contains('(static)')));
  });

  testWidgets('Express: the signatures of the application\'s beans are no '
      'static ones either', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final system = await _system(tester, catalog, window: 8192);
    final signatures = _signatures(system);
    expect(signatures, contains('• BookCard(title, author, year, editions)'));
    expect(signatures, contains('• Rating(stars)'));
    expect(signatures, isNot(contains('(static)')));
  });

  testWidgets('the default instructions teach both notations of '
      'sendDataModel, in either format', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    for (final window in [8192, 128000]) {
      final system = await _system(tester, catalog, window: window);
      expect(system, contains('"sendDataModel": true'));
      expect(system, contains('surface("id", sendDataModel=true)'));
    }
  });

  testWidgets('Express: sendDataModel as the instructions teach it is taken '
      'by the renderer: the surface sends its data model', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondStream([
        'Rate it.\n<a2ui>\nsurface("rate", sendDataModel=true)\n'
            r'$/stars = 3'
            '\nroot = Rating(\$/stars)\n</a2ui>\n',
      ])
      ..respondStream(['Not asked.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
      capabilities: const ModelCapabilities(contextWindow: 8192),
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Rate'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.error), isEmpty);
    final surface = surfacesOf(conversation).single;
    expect(surface.sendDataModel, isTrue);
  });
}
