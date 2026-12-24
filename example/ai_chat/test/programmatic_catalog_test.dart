// The weather card the programmatic way: no application, no beans. The
// catalog is built in code from the component and an ObjectMapper of the
// app's introspected classes, with the basic widgets and the reply format
// the starter's bean has, the client from the model, and the conversation
// from both (the app declares its components as beans
// instead: lib/src/generative_ui/components/component_beans.dart).
import 'package:ai_chat/spring_gen/main.spring.introspection.dart';
import 'package:ai_chat/src/generative_ui/components/weather_card.dart';
import 'package:ai_chat/src/generative_ui/components/weather_card_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'support/app.dart';

void main() {
  testWidgets('a catalog of its own, built in code, draws the weather card', (
    tester,
  ) async {
    final catalog = A2uiCatalog(
      [A2uiComponent<WeatherCard>((card, ui) => WeatherCardView(card))],
      ObjectMapper(
        introspector: Introspector(introspections: $applicationIntrospections),
      ),
      id: 'weather:a2ui/v1',
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final model = MockChatModel()
      ..respondStream([
        surfaceReply(
          'Rain in Oslo.',
          catalogId: catalog.id,
          surfaceId: 'oslo',
          components: [
            {
              'id': 'root',
              'component': 'WeatherCard',
              'city': 'Oslo',
              'condition': 'rainy',
              'temperature': 7,
            },
          ],
        ),
      ]);
    final conversation = A2uiConversation(ChatClient.create(model), catalog);
    addTearDown(conversation.dispose);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: A2uiConversationView(conversation))),
    );
    await tester.runAsync(() => conversation.send('The weather in Oslo?'));
    await tester.pump();

    expect(find.text('Oslo'), findsOneWidget);
    expect(find.text('7 °C, rainy'), findsOneWidget);
    expect(find.byIcon(Icons.umbrella_outlined), findsOneWidget);
  });
}
