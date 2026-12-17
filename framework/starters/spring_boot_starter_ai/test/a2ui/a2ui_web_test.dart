// The agent behind a controller the application writes: a client's message
// posted as JSON, the reply streamed back as server-sent events, the
// conversation's id issued in the first event, the second request
// continuing the conversation with it.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('a POST of a client message is answered with the events of the '
      'reply, text/event-stream', () async {
    final model = MockChatModel()
      ..respondStream([
        block('Here.', [weatherCard('weather:a2ui/v1')]),
      ])
      ..respondStream(['Still four degrees.']);
    await weatherRunner([
          'spring.test.web-environment=mock',
        ], controller: true)
        .withAutoConfiguration(springBootStarterWebAutoConfiguration)
        .withBean<ChatModel>(() => model)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final mvc = MockMvc.of(context.context);
          final first = await mvc
              .post(
                '/assistant',
                json: {
                  'text': 'Oslo?',
                  'capabilities': {
                    '1.0': {
                      'supportedCatalogIds': [
                        'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
                        'weather:a2ui/v1',
                      ],
                    },
                  },
                },
              )
              .andReturn();
          await first.completion;
          expect(
            first.response.headers.contentType,
            startsWith(MediaType.textEventStream),
          );
          final events = [
            for (final event in first.response.events)
              if (event.data case final String data)
                jsonDecode(data) as Map<String, Object?>,
          ];
          final id = events.first['conversationId'];
          expect(events.first, {'kind': 'conversation', 'conversationId': id});
          expect(events[1], {'kind': 'text', 'text': 'Here.'});
          expect(
            events.any(
              (e) =>
                  e['kind'] == 'message' &&
                  (e['message']! as Map).containsKey('createSurface'),
            ),
            isTrue,
          );

          final second = await mvc
              .post(
                '/assistant',
                json: {'conversationId': id, 'text': 'And now?'},
              )
              .andReturn();
          await second.completion;
          expect(
            [for (final m in model.prompts.last.messages) m.text],
            containsAllInOrder(['Oslo?', 'And now?']),
          );
        });
  });
}
