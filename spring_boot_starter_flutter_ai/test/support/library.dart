// The test application's catalog as the starter makes it, and the steps
// the tests share: a reply of the model, a turn run to its end, a surface
// drawn.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

import '../app/library_app.dart';
import '../spring_gen/app/library_app.spring.dart';

/// The test application's components, without the modules its build
/// imports.
final libraryModule = BeanModule(
  'library',
  [
    for (final definition in $application.definitions)
      if (definition.name != 'application') definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

/// The catalog and the reservations of the test application, started
/// with [properties]; outside a widget test's fake time.
Future<(A2uiCatalog, Reservations)> startLibrary({
  List<String> properties = const [],
}) async {
  late A2uiCatalog catalog;
  late Reservations reservations;
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
      .withUserConfiguration(libraryModule)
      .withPropertyValues(['spring.application.name=library', ...properties])
      .runAsync((context) async {
        expect(context.startupFailure, isNull);
        catalog = context.getBean<A2uiCatalog>();
        reservations = context.getBean<Reservations>();
      });
  return (catalog, reservations);
}

/// [startLibrary] in a widget test.
Future<(A2uiCatalog, Reservations)> startLibraryIn(
  WidgetTester tester, {
  List<String> properties = const [],
}) async =>
    (await tester.runAsync(() => startLibrary(properties: properties)))!;

/// A reply of [text] and one block of [messages], in A2UI's JSON format.
String block(String text, List<Map<String, Object?>> messages) =>
    '$text\n<a2ui-json>\n${jsonEncode(messages)}\n</a2ui-json>\n';

/// Lets [conversation]'s turns run to their end.
Future<void> drain(WidgetTester tester, A2uiConversation conversation) async {
  for (var i = 0; i < 400 && (conversation.busy || i < 5); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
}

/// The kinds of [conversation]'s entries.
List<A2uiEntryKind> kindsOf(A2uiConversation conversation) => [
  for (final entry in conversation.entries) entry.kind,
];

/// The texts of [conversation]'s entries of [kind].
List<String> textsOf(A2uiConversation conversation, A2uiEntryKind kind) => [
  for (final entry in conversation.entries)
    if (entry.kind == kind) entry.text,
];

/// The surfaces of [conversation].
List<SurfaceModel<ComponentImplementation>> surfacesOf(
  A2uiConversation conversation,
) => [for (final entry in conversation.entries) ?entry.surface];

/// Draws [surface].
Future<void> showSurface(
  WidgetTester tester,
  SurfaceModel<ComponentImplementation> surface,
) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: A2uiSurface(key: UniqueKey(), surface: surface),
    ),
  );
  await tester.pump();
}

/// A processor of [catalog] whose surfaces' errors go to [errors] (`CODE
/// path`), the surface it creates to [created].
MessageProcessor<ComponentImplementation> processorOf(
  A2uiCatalog catalog, {
  List<String>? errors,
  List<String>? unhandled,
  void Function(SurfaceModel<ComponentImplementation> surface)? created,
}) {
  final processor = catalog.processor(
    unhandled: unhandled == null
        ? null
        : (action) => unhandled.add('${action.name} ${action.context}'),
  );
  processor.model.onSurfaceCreated.subscribe((surface) {
    created?.call(surface);
    surface.onError.subscribe(
      (error) => errors?.add('${error.code} ${error.path}'),
    );
  });
  return processor;
}

/// The messages of a surface [surfaceId] of [catalogId] with [components]
/// and [dataModel], whole in a createSurface.
Map<String, Object?> createSurface(
  String catalogId,
  List<Map<String, Object?>> components, {
  String surfaceId = 'library',
  Map<String, Object?>? dataModel,
  bool sendDataModel = false,
}) => {
  'version': '1.0',
  'createSurface': {
    'surfaceId': surfaceId,
    'catalogId': catalogId,
    'dataModel': ?dataModel,
    if (sendDataModel) 'sendDataModel': true,
    'components': components,
  },
};
