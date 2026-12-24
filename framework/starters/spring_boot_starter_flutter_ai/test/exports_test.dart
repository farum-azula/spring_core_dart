// An app lists this package alone: the types its API takes and returns
// come with it. Imported beside Flutter's widgets and services, `Image`
// and `TextInput` are Flutter's; the AI starter's are reached with an
// import prefix.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart' as ai;
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

void main() {
  test('the types of the API are exported', () {
    const InferenceFormatFactory express = ExpressFormatFactory();
    const InferenceFormatFactory json = DirectJsonFormatFactory();
    final error = A2uiRendererError(
      code: A2uiRendererError.validationFailedCode,
      surfaceId: 'library',
      path: '/components/root/title',
      message: 'title must not be blank',
    );
    void open(Uri url) {}
    final OpenUrlCallback openUrl = open;
    final CatalogImplementation basic = A2uiCatalog(
      const [],
      ObjectMapper(),
      openUrl: openUrl,
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    ).basic;
    expect([express, json, error.code, basic.id], hasLength(4));
  });

  test("Image is Flutter's; the AI starter's is reached with a prefix", () {
    const image = Image(image: AssetImage('cover.png'));
    expect(image, isA<Widget>());
    expect(ai.Image, isNot(Image));
  });

  test("TextInput is Flutter's; the AI starter's is reached with a prefix", () {
    expect(TextInput.ensureInitialized, isA<Function>());
    expect(ai.TextInput, isNot(TextInput));
  });
}
