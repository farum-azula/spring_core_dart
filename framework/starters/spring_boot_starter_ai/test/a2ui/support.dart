// The weather application's beans, a context of them with the A2UI
// module, and the steps the A2UI tests share: a reply of the model in
// A2UI's JSON, the events of an agent's reply.
import 'dart:convert';

import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/a2ui/app/a2ui_app.spring.dart';

/// The weather application's beans, without the modules its build imports
/// and without its controller (the web test adds it).
BeanModule weatherBeans({bool controller = false}) => BeanModule(
  'weather',
  [
    for (final definition in $application.definitions)
      if (definition.name != 'application' &&
          (controller || definition.name != 'assistantController'))
        definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

/// A mapper that knows the weather application's classes.
ObjectMapper weatherMapper() => ObjectMapper(
  introspector: Introspector(introspections: $application.introspections),
);

/// A runner of the weather application with the A2UI module on, and
/// [properties]; its controller too with [controller].
ApplicationContextRunner weatherRunner(
  List<String> properties, {
  bool controller = false,
}) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiA2uiAutoConfiguration)
    .withUserConfiguration(weatherBeans(controller: controller))
    .withPropertyValues([
      'spring.application.name=weather',
      'logging.level.root=off',
      ...properties,
    ]);

/// The catalog schema of the weather application, started with
/// [properties].
Future<A2uiCatalogSchema> startWeather([
  List<String> properties = const [],
]) async {
  late A2uiCatalogSchema catalog;
  await weatherRunner(properties).runAsync((context) async {
    expect(context.startupFailure, isNull);
    catalog = context.getBean<A2uiCatalogSchema>();
  });
  return catalog;
}

/// A reply of [text] and one block of [messages], in A2UI's JSON format.
String block(String text, List<Map<String, Object?>> messages) =>
    '$text\n<a2ui-json>\n${jsonEncode(messages)}\n</a2ui-json>\n';

/// The `createSurface` of [surfaceId] in [catalogId] with [components].
Map<String, Object?> createSurface(
  String catalogId,
  List<Map<String, Object?>> components, {
  String surfaceId = 'weather',
  bool sendDataModel = false,
  Map<String, Object?>? dataModel,
}) => {
  'version': '1.0',
  'createSurface': {
    'surfaceId': surfaceId,
    'catalogId': catalogId,
    if (sendDataModel) 'sendDataModel': true,
    'dataModel': ?dataModel,
    'components': components,
  },
};

/// A weather card of [city] at [temperature] as the surface's root.
Map<String, Object?> weatherCard(
  String catalogId, {
  String city = 'Oslo',
  int temperature = 4,
  String surfaceId = 'weather',
}) => createSurface(catalogId, [
  {
    'id': 'root',
    'component': 'WeatherCard',
    'city': city,
    'temperature': temperature,
  },
], surfaceId: surfaceId);

/// The events of [events], as `kind: text` lines.
Future<List<String>> describe(Stream<A2uiAgentEvent> events) async => [
  await for (final event in events)
    switch (event.kind) {
      A2uiAgentEventKind.message => 'message: ${_messageKind(event.message!)}',
      A2uiAgentEventKind.conversation =>
        'conversation: ${event.conversationId}',
      final kind => '${kind.name}: ${event.text}',
    },
];

/// The id of the conversation the agent issued in [events] (as
/// [describe] gives them).
String conversationIn(List<String> events) => events
    .firstWhere((event) => event.startsWith('conversation: '))
    .substring('conversation: '.length);

/// [events] (as [describe] gives them) without the event that issued the
/// conversation's id.
List<String> withoutConversation(List<String> events) => [
  for (final event in events)
    if (!event.startsWith('conversation: ')) event,
];

String _messageKind(Map<String, Object?> message) => [
  for (final key in message.keys)
    if (key != 'version') key,
].join();
