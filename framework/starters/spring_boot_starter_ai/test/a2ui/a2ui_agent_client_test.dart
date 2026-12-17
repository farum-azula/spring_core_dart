// The client of an agent on a server: an HTTP service of the group
// `a2ui`, its base URL the group's (spring.http.serviceclient.a2ui.*), in
// the build with spring.ai.a2ui.remote-agent.enabled. It posts the client
// message (with the id of the conversation the agent issued, after the
// first turn) to <base-url> and reads the reply's events.
import 'dart:convert';

import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/build_switch.dart';

const _baseUrl = 'https://agent.example.org/assistant';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiA2uiRemoteAgentAutoConfiguration)
    .withBeanOverride<HttpTransport>(server)
    .withPropertyValues(['logging.level.root=off', ...properties]);

void main() {
  test('the client is in the build only with '
      'spring.ai.a2ui.remote-agent.enabled', () {
    expect(
      buildSwitch('springBootStarterAiA2uiRemoteAgentAutoConfiguration'),
      allOf(
        contains("'spring.ai.a2ui.remote-agent.enabled'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
  });

  test('a reply: the client message posted to the base URL and the '
      'conversation, the events read as they come', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://agent.example.org/assistant',
      ).respondEvents([
        ServerSentEvent(jsonEncode({'kind': 'text', 'text': 'Here.\n'})),
        ServerSentEvent(
          jsonEncode({
            'kind': 'message',
            'message': {
              'version': '1.0',
              'deleteSurface': {'surfaceId': 'old'},
            },
          }),
        ),
      ]);
    await _runner(server, [
      'spring.ai.a2ui.remote-agent.enabled=true',
      'spring.http.serviceclient.a2ui.base-url=$_baseUrl',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final client = context.getBean<A2uiAgentClient>();
      final events = await client
          .reply(
            const A2uiClientMessage(
              conversationId: '0123456789abcdef0123456789abcdef',
              text: 'Oslo',
            ),
          )
          .toList();
      expect(
        [for (final e in events) e.kind],
        [
          A2uiAgentEventKind.text,
          A2uiAgentEventKind.message,
        ],
      );
      expect(events.first.text, 'Here.\n');
      expect(events.last.message!['deleteSurface'], {'surfaceId': 'old'});
      expect(
        jsonBody(server.requests.single),
        allOf(
          containsPair('text', 'Oslo'),
          containsPair('conversationId', '0123456789abcdef0123456789abcdef'),
        ),
      );
    });
  });

  test('without spring.ai.a2ui.remote-agent.enabled there is no client', () {
    return _runner(MockHttpTransport()).runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(context, doesNotHaveBean<A2uiAgentClient>());
    });
  });
}
