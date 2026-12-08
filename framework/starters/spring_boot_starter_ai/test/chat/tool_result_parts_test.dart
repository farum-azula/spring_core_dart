// Tool results as parts: a result's text and its files, sent as files by
// the providers whose API takes them (Anthropic's tool_result blocks,
// OpenAI's function_call_output parts, Gemini's function_result), as text
// by the others, and kept by the session codec.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final _png = Media.png([1, 2, 3]);

ToolResultPart _chart() => ToolResultPart(
  id: 'call_1',
  name: 'drawChart',
  content: [const TextPart('The chart'), MediaPart(_png)],
);

List<Message> _conversation() => [
  UserMessage('Draw the sales'),
  AssistantMessage([
    const ToolCallPart(id: 'call_1', name: 'drawChart', arguments: '{}'),
  ]),
  ToolResponseMessage([_chart()]),
];

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

ApplicationContextRunner _runner(
  BeanModule provider,
  MockHttpTransport server,
  List<String> properties,
) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(provider)
    .withPropertyValues(properties)
    .withBean<HttpTransport>(() => server);

void main() {
  test('a result of text, of parts: its text, its files', () {
    const text = ToolResultPart(id: 'c', name: 't', result: '{"ok":true}');
    expect(text.result, '{"ok":true}');
    expect(text.content.single, isA<TextPart>());
    expect(text.hasMedia, isFalse);
    expect(text.media, isEmpty);
    final chart = _chart();
    expect(chart.result, 'The chart');
    expect(chart.hasMedia, isTrue);
    expect(chart.media, [_png]);
    expect(chart.content, hasLength(2));
    expect(chart.attributes, isEmpty);
    expect(chart.payload, isNull);
  });

  test('Anthropic: a tool_result of text and image blocks', () async {
    const url = 'https://api.anthropic.com/v1/messages';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, url).respond(
        200,
        json: {
          'id': 'msg_1',
          'type': 'message',
          'role': 'assistant',
          'model': 'claude-sonnet-5-5',
          'content': [
            {'type': 'text', 'text': 'Sales are up.'},
          ],
          'stop_reason': 'end_turn',
        },
      );
    await _runner(springBootStarterAiAnthropicAutoConfiguration, server, [
      'spring.ai.anthropic.api-key=sk-test',
      'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
    ]).runAsync((context) async {
      await context.getBean<AnthropicChatModel>().call(
        Prompt(_conversation()),
      );
      final turn = (_json(server.lastRequest)['messages']! as List)[2] as Map;
      expect(turn['content'], [
        {
          'type': 'tool_result',
          'tool_use_id': 'call_1',
          'content': [
            {'type': 'text', 'text': 'The chart'},
            {
              'type': 'image',
              'source': {
                'type': 'base64',
                'media_type': 'image/png',
                'data': base64Encode([1, 2, 3]),
              },
            },
          ],
        },
      ]);
    });
  });

  test("OpenAI's Responses API: a function_call_output of parts", () async {
    const url = 'https://api.openai.com/v1/responses';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, url).respond(
        200,
        json: {
          'id': 'resp_1',
          'object': 'response',
          'model': 'gpt-5-mini',
          'status': 'completed',
          'output': [
            {
              'id': 'msg_1',
              'type': 'message',
              'role': 'assistant',
              'status': 'completed',
              'content': [
                {'type': 'output_text', 'text': 'Up.'},
              ],
            },
          ],
        },
      );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiResponsesAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.openai.api-key=sk-test',
          'spring.ai.openai.chat.api=responses',
          'spring.ai.openai.responses.model=gpt-5-mini',
        ])
        .withBean<HttpTransport>(() => server)
        .runAsync((context) async {
          await context.getBean<OpenAiResponsesChatModel>().call(
            Prompt(_conversation()),
          );
          final input = _json(server.lastRequest)['input']! as List;
          expect(input.last, {
            'type': 'function_call_output',
            'call_id': 'call_1',
            'output': [
              {'type': 'input_text', 'text': 'The chart'},
              {
                'type': 'input_image',
                'image_url': 'data:image/png;base64,${base64Encode([1, 2, 3])}',
                'detail': 'auto',
              },
            ],
          });
        });
  });

  test("Gemini's Interactions API: a function_result of contents", () async {
    const url = 'https://generativelanguage.googleapis.com/v1/interactions';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, url).respond(
        200,
        json: {
          'id': 'v1_text',
          'object': 'interaction',
          'model': 'gemini-3.8-flash',
          'status': 'completed',
          'steps': [
            {
              'type': 'model_output',
              'content': [
                {'type': 'text', 'text': 'Up.'},
              ],
            },
          ],
        },
      );
    await _runner(springBootStarterAiGoogleGenAiAutoConfiguration, server, [
      'spring.ai.google.genai.api-key=gk-test',
      'spring.ai.google.genai.chat.model=gemini-3.8-flash',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<GoogleGenAiChatModel>().call(
        Prompt(_conversation()),
      );
      final input = _json(server.lastRequest)['input']! as List;
      expect(input.last, {
        'type': 'function_result',
        'name': 'drawChart',
        'call_id': 'call_1',
        'result': [
          {'type': 'text', 'text': 'The chart'},
          {
            'type': 'image',
            'data': base64Encode([1, 2, 3]),
            'mime_type': 'image/png',
          },
        ],
      });
    });
  });

  test("OpenAI's Chat Completions: the text, as Spring AI sends it", () async {
    const url = 'https://api.openai.com/v1/chat/completions';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, url).respond(
        200,
        json: {
          'id': 'c1',
          'object': 'chat.completion',
          'model': 'gpt-5-mini',
          'choices': [
            {
              'index': 0,
              'message': {'role': 'assistant', 'content': 'Up.'},
              'finish_reason': 'stop',
            },
          ],
        },
      );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiCompletionsAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.openai.api-key=sk-test',
          'spring.ai.openai.chat.model=gpt-5-mini',
        ])
        .withBean<HttpTransport>(() => server)
        .runAsync((context) async {
          await context.getBean<OpenAiChatModel>().call(
            Prompt(_conversation()),
          );
          final messages = _json(server.lastRequest)['messages']! as List;
          expect(messages.last, {
            'role': 'tool',
            'content': 'The chart',
            'tool_call_id': 'call_1',
          });
        });
  });

  test('System One refuses a tool result with files, as Spring AI', () {
    expect(
      () => SystemOneDecisionMapper.state(
        DecisionInput.conversation(_conversation()),
      ),
      throwsArgumentError,
    );
  });

  test('the session codec keeps the parts, the payload and attributes', () {
    const codec = SessionEventCodec();
    final result = ToolResultPart(
      id: 'call_1',
      name: 'drawChart',
      content: [const TextPart('The chart'), MediaPart(_png)],
      isError: true,
      payload: const OpaquePayload('anthropic', {'cache': true}),
      attributes: const {'source': 'charts'},
    );
    final encoded = codec.encode(
      SessionEvent(sessionId: 's', message: ToolResponseMessage([result])),
    );
    final decoded =
        (codec
                    .decode(
                      encoded,
                      id: 'e1',
                      sessionId: 's',
                      timestamp: DateTime.utc(2026),
                    )
                    .message
                as ToolResponseMessage)
            .responses
            .single;
    expect(decoded.result, 'The chart');
    expect(decoded.media.single.mimeType, 'image/png');
    expect(decoded.media.single.bytes, [1, 2, 3]);
    expect(decoded.isError, isTrue);
    expect(decoded.payload!.provider, 'anthropic');
    expect(decoded.payload!.value, {'cache': true});
    expect(decoded.attributes, {'source': 'charts'});

    const text = ToolResultPart(id: 'c', name: 't', result: '[]');
    final plain = jsonDecode(
      codec
          .encode(
            SessionEvent(sessionId: 's', message: ToolResponseMessage([text])),
          )
          .payload,
    );
    final part = ((plain as Map)['parts'] as List).single as Map;
    expect(part.containsKey('content'), isFalse, reason: 'text stays text');
    expect(part['result'], '[]');
  });
}
