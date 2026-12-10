// OpenAI's image, transcription and speech models on the wire:
// /images/generations (a URL or base64 image, the revised prompt, the
// size of width and height), /audio/transcriptions (a multipart upload,
// a JSON or a text answer, a stream of events), /audio/speech (the audio
// bytes, a stream of them), missing models, a successful answer that is
// no transcription or no audio, the build switches.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/build_switch.dart';

ApplicationContextRunner _runner(
  BeanModule module,
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(module)
    .withPropertyValues([
      'spring.ai.openai.api-key=sk-test',
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

void main() {
  group('images', () {
    const url = 'https://api.openai.com/v1/images/generations';

    test('the instructions and the options, a URL and a base64 image, the '
        'revised prompt, the creation time and the usage', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'created': 1764374400,
            'data': [
              {'url': 'https://img.test/1.png', 'revised_prompt': 'A cat'},
              {'b64_json': 'aGk='},
            ],
            'usage': {
              'input_tokens': 10,
              'output_tokens': 4160,
              'total_tokens': 4170,
              'input_tokens_details': {'text_tokens': 10, 'image_tokens': 0},
            },
            'output_format': 'png',
            'size': '1024x1024',
          },
        );
      await _runner(springBootStarterAiOpenAiImageAutoConfiguration, server, [
        'spring.ai.openai.image.model=gpt-image-2',
        'spring.ai.openai.image.quality=HIGH',
        'spring.ai.openai.image.width=1024',
        'spring.ai.openai.image.height=1024',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<ImageModel>();
        expect(model, isA<OpenAiImageModel>());
        final response = await model.call(
          ImagePrompt.text(
            'a cat',
            options: const OpenAiImageOptions(
              n: 2,
              background: 'transparent',
              outputFormat: 'png',
            ),
          ),
        );
        final request = server.lastRequest;
        expect(request.headers['authorization'], 'Bearer sk-test');
        expect(jsonBody(request), {
          'model': 'gpt-image-2',
          'prompt': 'a cat',
          'n': 2,
          'quality': 'high',
          'size': '1024x1024',
          'background': 'transparent',
          'output_format': 'png',
        });
        final [first, second] = response.results;
        expect(first.output.url, 'https://img.test/1.png');
        expect(first.metadata['revisedPrompt'], 'A cat');
        expect(second.output.b64Json, 'aGk=');
        expect(second.metadata, isEmpty);
        expect(
          response.created,
          DateTime.fromMillisecondsSinceEpoch(1764374400000, isUtc: true),
        );
        expect(response.usage.promptTokens, 10);
        expect(response.usage.completionTokens, 4160);
      });
    });

    test('no image is an error; without a model the call fails naming the '
        'property', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          url,
        ).respond(200, json: {'created': 1, 'data': <Object?>[]});
      await _runner(
        springBootStarterAiOpenAiImageAutoConfiguration,
        server,
      ).runAsync((context) async {
        final model = context.getBean<ImageModel>();
        await expectLater(
          model.call(ImagePrompt.text('a cat')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.openai.image.model'),
            ),
          ),
        );
        await expectLater(
          model.call(
            ImagePrompt.text(
              'a cat',
              options: const ImageOptions(model: 'gpt-image-2'),
            ),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('no image returned'),
            ),
          ),
        );
      });
    });

    test('the build switch: spring.ai.model.image names openai', () {
      expectBuildSwitch(
        'springBootStarterAiOpenAiImageAutoConfiguration',
        'spring.ai.model.image',
        'openai',
      );
    });
  });

  group('transcription', () {
    const url = 'https://api.openai.com/v1/audio/transcriptions';
    final audio = ByteArrayResource(Uint8List.fromList([1, 2, 3, 4]));

    test('a multipart upload of the audio and the options; a JSON answer '
        'with its usage; a text answer as it is; text by default', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'text': 'Hello there.',
            'usage': {
              'type': 'tokens',
              'input_tokens': 14,
              'output_tokens': 4,
              'total_tokens': 18,
            },
          },
        )
        ..when(HttpMethod.post, url).respond(
          200,
          body: '1\n00:00:00,000 --> 00:00:01,000\nHello there.\n',
          headers: {'content-type': 'text/plain'},
        );
      await _runner(
        springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration,
        server,
        [
          'spring.ai.openai.audio.transcription.model=gpt-4o-transcribe',
          'spring.ai.openai.audio.transcription.language=en',
          'spring.ai.openai.audio.transcription.response-format=json',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<TranscriptionModel>();
        expect(model, isA<OpenAiAudioTranscriptionModel>());
        final response = await model.call(AudioTranscriptionPrompt(audio));
        expect(response.text, 'Hello there.');
        expect(response.usage.promptTokens, 14);
        expect(response.usage.totalTokens, 18);
        final request = server.lastRequest;
        expect(request.headers['authorization'], 'Bearer sk-test');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        final form = latin1.decode(request.body!);
        expect(form, contains('name="file"; filename="audio"'));
        expect(form, contains('name="model"\r\n\r\ngpt-4o-transcribe\r\n'));
        expect(form, contains('name="language"\r\n\r\nen\r\n'));
        expect(form, isNot(contains('name="prompt"')));

        final srt = await model.transcribe(
          audio,
          const OpenAiAudioTranscriptionOptions(
            responseFormat: OpenAiAudioTranscriptionResponseFormat.srt,
            timestampGranularities: [
              OpenAiAudioTranscriptionTimestampGranularity.word,
              OpenAiAudioTranscriptionTimestampGranularity.segment,
            ],
          ),
        );
        expect(srt, startsWith('1\n00:00:00,000'));
        final second = latin1.decode(server.lastRequest.body!);
        expect(second, contains('name="response_format"\r\n\r\nsrt\r\n'));
        expect(
          second,
          contains('name="timestamp_granularities[]"\r\n\r\nword\r\n'),
        );
        expect(
          second,
          contains('name="timestamp_granularities[]"\r\n\r\nsegment\r\n'),
        );
      });
    });

    test('text by default, as Spring AI: the answer as it is', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          body: 'Hello there.',
          headers: {'content-type': 'text/plain'},
        );
      await _runner(
        springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration,
        server,
        ['spring.ai.openai.audio.transcription.model=gpt-4o-transcribe'],
      ).runAsync((context) async {
        final text = await context.getBean<TranscriptionModel>().transcribe(
          audio,
        );
        expect(text, 'Hello there.');
        expect(
          latin1.decode(server.lastRequest.body!),
          contains('name="response_format"\r\n\r\ntext\r\n'),
        );
      });
    });

    test('a successful answer that is no transcription fails naming the '
        'status, the content type and the size, never the body: a JSON one '
        'without text, a page in either format, JSON for a transcript', () {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: const <String, Object?>{},
          headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'error': {'message': 'quota'},
          },
          headers: {'Content-Type': 'application/json', 'Content-Length': '29'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          body: '<html><body>Sign in to the network</body></html>',
          headers: {'Content-Type': 'text/html; charset=utf-8'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          body: '<html><body>Sign in to the network</body></html>',
          headers: {'Content-Type': 'text/html; charset=utf-8'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'error': {'message': 'quota'},
          },
        );
      return _runner(
        springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration,
        server,
        ['spring.ai.openai.audio.transcription.model=gpt-4o-transcribe'],
      ).runAsync((context) async {
        final model = context.getBean<OpenAiAudioTranscriptionModel>();
        const json = OpenAiAudioTranscriptionOptions(
          responseFormat: OpenAiAudioTranscriptionResponseFormat.json,
        );
        Matcher fails(String message) => throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            message,
          ),
        );
        await expectLater(
          model.call(AudioTranscriptionPrompt(audio, options: json)),
          fails(
            'The OpenAI transcription answered 200 without text '
            '(content type [application/json], 2 bytes)',
          ),
        );
        await expectLater(
          model.call(AudioTranscriptionPrompt(audio, options: json)),
          fails(
            'The OpenAI transcription answered 200 without text '
            '(content type [application/json], 29 bytes)',
          ),
        );
        await expectLater(
          model.call(AudioTranscriptionPrompt(audio, options: json)),
          fails(
            'The OpenAI transcription answered 200 without a JSON '
            'transcription (content type [text/html; charset=utf-8])',
          ),
        );
        await expectLater(
          model.transcribe(audio),
          fails(
            'The OpenAI transcription answered 200 without a transcript '
            '(content type [text/html; charset=utf-8])',
          ),
        );
        await expectLater(
          model.transcribe(audio),
          fails(
            'The OpenAI transcription answered 200 without a transcript '
            '(content type [application/json])',
          ),
        );
        expect(server.requests, hasLength(5));
      });
    });

    test('a stream: the text deltas as they come, then the done event with '
        'the usage', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respondEvents([
          const ServerSentEvent({
            'type': 'transcript.text.delta',
            'delta': 'Hello',
          }),
          const ServerSentEvent({
            'type': 'transcript.text.delta',
            'delta': ' there.',
          }),
          const ServerSentEvent({
            'type': 'transcript.text.done',
            'text': 'Hello there.',
            'usage': {
              'type': 'tokens',
              'input_tokens': 14,
              'output_tokens': 4,
              'total_tokens': 18,
            },
          }),
        ]);
      await _runner(
        springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration,
        server,
        ['spring.ai.openai.audio.transcription.model=gpt-4o-transcribe'],
      ).runAsync((context) async {
        final model = context.getBean<TranscriptionModel>();
        final events = await model
            .stream(AudioTranscriptionPrompt(audio))
            .toList();
        expect([for (final e in events) e.text], ['Hello', ' there.', '']);
        expect(events.last.metadata['text'], 'Hello there.');
        expect(events.last.usage.totalTokens, 18);
        expect(
          latin1.decode(server.lastRequest.body!),
          contains('name="stream"\r\n\r\ntrue\r\n'),
        );
      });
    });

    test('without a model the call fails naming the property', () async {
      await _runner(
        springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration,
        MockHttpTransport(),
      ).runAsync((context) async {
        await expectLater(
          context.getBean<TranscriptionModel>().transcribe(audio),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.openai.audio.transcription.model'),
            ),
          ),
        );
      });
    });

    test('the build switch: spring.ai.model.audio.transcription names '
        'openai', () {
      expectBuildSwitch(
        'springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration',
        'spring.ai.model.audio.transcription',
        'openai',
      );
    });
  });

  group('speech', () {
    const url = 'https://api.openai.com/v1/audio/speech';

    test('the text, the model, the default voice and the options; the '
        'audio bytes; a stream of them', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          bytes: [0x49, 0x44, 0x33, 7],
          headers: {'content-type': 'audio/mpeg'},
        )
        ..when(HttpMethod.post, url).respondStream(
          200,
          () => Stream.fromIterable([
            [1, 2],
            [3],
          ]),
          headers: {'content-type': 'audio/mpeg'},
        );
      await _runner(
        springBootStarterAiOpenAiAudioSpeechAutoConfiguration,
        server,
        [
          'spring.ai.openai.audio.speech.model=gpt-4o-mini-tts',
          'spring.ai.openai.audio.speech.speed=1.25',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<TextToSpeechModel>();
        expect(model, isA<OpenAiAudioSpeechModel>());
        final speech = await model.speak(
          'Hello',
          const OpenAiAudioSpeechOptions(
            format: 'MP3',
            instructions: 'Cheerful',
          ),
        );
        expect(speech, [0x49, 0x44, 0x33, 7]);
        expect(jsonBody(server.lastRequest), {
          'model': 'gpt-4o-mini-tts',
          'input': 'Hello',
          'voice': 'alloy',
          'instructions': 'Cheerful',
          'response_format': 'mp3',
          'speed': 1.25,
        });

        final chunks = await model
            .stream(const TextToSpeechPrompt('Hello'))
            .map((r) => r.speech)
            .toList();
        expect(chunks, [
          [1, 2],
          [3],
        ]);
        expect(jsonBody(server.lastRequest)['stream_format'], 'audio');
      });
    });

    test('a successful answer without audio fails naming the status, the '
        'content type and the size, never the body: JSON, a page or no '
        'bytes', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'error': {'message': 'quota'},
          },
          headers: {'Content-Type': 'application/json', 'Content-Length': '29'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          body: '<html><body>Sign in to the network</body></html>',
          headers: {'Content-Type': 'text/html; charset=utf-8'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          headers: {'Content-Type': 'audio/mpeg', 'Content-Length': '0'},
        );
      await _runner(
        springBootStarterAiOpenAiAudioSpeechAutoConfiguration,
        server,
        ['spring.ai.openai.audio.speech.model=gpt-4o-mini-tts'],
      ).runAsync((context) async {
        final model = context.getBean<TextToSpeechModel>();
        Matcher fails(String message) => throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            message,
          ),
        );
        await expectLater(
          model.speak('Hello'),
          fails(
            'The OpenAI speech answered 200 without audio '
            '(content type [application/json], 29 bytes)',
          ),
        );
        await expectLater(
          model.speak('Hello'),
          fails(
            'The OpenAI speech answered 200 without audio '
            '(content type [text/html; charset=utf-8])',
          ),
        );
        await expectLater(
          model.speak('Hello'),
          fails(
            'The OpenAI speech answered 200 without audio '
            '(content type [audio/mpeg], 0 bytes)',
          ),
        );
        expect(server.requests, hasLength(3));
      });
    });

    test('without a model or with an empty text the call fails', () async {
      final server = MockHttpTransport();
      await _runner(
        springBootStarterAiOpenAiAudioSpeechAutoConfiguration,
        server,
      ).runAsync((context) async {
        final model = context.getBean<TextToSpeechModel>();
        await expectLater(
          model.speak('Hello'),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.openai.audio.speech.model'),
            ),
          ),
        );
        await expectLater(
          model.speak(
            ' ',
            const TextToSpeechOptions(model: 'gpt-4o-mini-tts'),
          ),
          throwsArgumentError,
        );
        expect(server.requests, isEmpty);
      });
    });

    test('the build switch: spring.ai.model.audio.speech names openai', () {
      expectBuildSwitch(
        'springBootStarterAiOpenAiAudioSpeechAutoConfiguration',
        'spring.ai.model.audio.speech',
        'openai',
      );
    });
  });
}
