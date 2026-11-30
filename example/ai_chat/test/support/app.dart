import 'dart:convert';

import 'package:ai_chat/src/home/home_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Shows the app's page on [context] (the test's application), as
/// `SpringApplicationWidget` does: under a `SpringScope`, in the
/// `SpringApp` of the properties.
Future<void> showApp(
  WidgetTester tester,
  ConfigurableApplicationContext context,
) async {
  await tester.pumpWidget(
    SpringScope(
      applicationContext: context,
      child: const SpringApp(home: HomePage()),
    ),
  );
  await tester.pump();
}

/// Lets a turn run: the scripted model, the session and the A2UI parsing
/// work on real futures, each step drawn.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

/// A model's reply in A2UI's JSON format: [text], then one surface of
/// [components] in the catalog [catalogId], with [dataModel].
String surfaceReply(
  String text, {
  required String catalogId,
  required String surfaceId,
  required List<Map<String, Object?>> components,
  Map<String, Object?>? dataModel,
}) {
  final messages = [
    {
      'version': '1.0',
      'createSurface': {
        'surfaceId': surfaceId,
        'catalogId': catalogId,
        'components': components,
        if (dataModel != null) ...{
          'dataModel': dataModel,
          'sendDataModel': true,
        },
      },
    },
  ];
  return '$text\n<a2ui-json>\n${jsonEncode(messages)}\n</a2ui-json>';
}
