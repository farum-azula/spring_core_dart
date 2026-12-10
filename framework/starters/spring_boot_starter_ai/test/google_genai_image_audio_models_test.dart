// Google GenAI's image, transcription and speech models on the wire, all
// on the Gemini API's generateContent: the JSON of each request (contents,
// generationConfig, imageConfig, speechConfig, safety settings, labels),
// the answers read back (images with their metadata, the text, the PCM in
// a WAV file), the properties bound, the key and base URL fallbacks,
// missing models, a successful answer without candidates and a prompt
// Google blocked, the build switches.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/build_switch.dart';

const _v1beta = 'https://generativelanguage.googleapis.com/v1beta';

ApplicationContextRunner _runner(
  BeanModule module,
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(module)
    .withPropertyValues([
      'spring.ai.google.genai.api-key=gk-test',
      // Fields this version does not know are left, not a failure.
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

const _usage = <String, Object?>{
  'promptTokenCount': 12,
  'candidatesTokenCount': 1290,
  'totalTokenCount': 1302,
  'promptTokensDetails': [
    {'modality': 'TEXT', 'tokenCount': 12},
  ],
};

final class _NamedAudio extends ByteArrayResource {
  _NamedAudio(super.bytes, this.filename);

  @override
  final String filename;
}

void main() {
  group('images', () {
    const url = '$_v1beta/models/gemini-2.5-flash-image:generateContent';

    test('the messages as user contents of text and images, the options as '
        'generationConfig, imageConfig, safety settings and labels; each '
        'image with its metadata, the text and the model in the '
        "response's", () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'candidates': [
              {
                'content': {
                  'role': 'model',
                  'parts': [
                    {'text': 'Here is your lighthouse.'},
                    {
                      'inlineData': {'mimeType': 'image/png', 'data': 'aGk='},
                    },
                  ],
                },
                'finishReason': 'STOP',
                'index': 0,
              },
              {
                'content': {
                  'role': 'model',
                  'parts': [
                    {
                      'inlineData': {'mimeType': 'image/png', 'data': 'eW8='},
                    },
                  ],
                },
                'finishReason': 'STOP',
                'finishMessage': 'Done.',
                'index': 1,
              },
            ],
            'usageMetadata': _usage,
            'modelVersion': 'gemini-2.5-flash-image',
            'responseId': 'r-1',
          },
        );
      await _runner(
        springBootStarterAiGoogleGenAiImageAutoConfiguration,
        server,
        [
          'spring.ai.google.genai.image.model=gemini-2.5-flash-image',
          'spring.ai.google.genai.image.aspect-ratio=16:9',
          'spring.ai.google.genai.image.safety-filter-level=BLOCK_ONLY_HIGH',
          'spring.ai.google.genai.image.labels.team=art',
          'spring.ai.google.genai.image.temperature=0.4',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<ImageModel>();
        expect(model, isA<GoogleGenAiImageModel>());
        expect(context.containsBean('googleGenAiImageModel'), isTrue);
        final response = await model.call(
          ImagePrompt(
            [
              ImageMessage('A lighthouse at dawn'),
              ImageMessage(
                'In this style',
                media: [
                  Media.png([1, 2, 3]),
                  Media.uri(
                    'image/jpeg',
                    Uri.parse('https://files.example/style.jpg'),
                  ),
                ],
              ),
              ImageMessage(''),
            ],
            options: const GoogleGenAiImageOptions(
              n: 2,
              seed: 7,
              imageSize: '2K',
              personGeneration: GoogleGenAiImagePersonGeneration.dontAllow,
              maxOutputTokens: 4096,
            ),
          ),
        );
        final request = server.lastRequest;
        expect(request.headers['x-goog-api-key'], 'gk-test');
        expect(jsonBody(request), {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': 'A lighthouse at dawn'},
              ],
            },
            {
              'role': 'user',
              'parts': [
                {'text': 'In this style'},
                {
                  'inlineData': {
                    'mimeType': 'image/png',
                    'data': base64Encode([1, 2, 3]),
                  },
                },
                {
                  'fileData': {
                    'mimeType': 'image/jpeg',
                    'fileUri': 'https://files.example/style.jpg',
                  },
                },
              ],
            },
          ],
          'generationConfig': {
            'responseModalities': ['TEXT', 'IMAGE'],
            'candidateCount': 2,
            'seed': 7,
            'temperature': 0.4,
            'maxOutputTokens': 4096,
            'imageConfig': {
              'aspectRatio': '16:9',
              'imageSize': '2K',
              'personGeneration': 'DONT_ALLOW',
            },
          },
          'safetySettings': [
            for (final category in [
              'HARM_CATEGORY_HARASSMENT',
              'HARM_CATEGORY_HATE_SPEECH',
              'HARM_CATEGORY_SEXUALLY_EXPLICIT',
              'HARM_CATEGORY_DANGEROUS_CONTENT',
            ])
              {'category': category, 'threshold': 'BLOCK_ONLY_HIGH'},
          ],
          'labels': {'team': 'art'},
        });
        final [first, second] = response.results;
        expect(first.output.b64Json, 'aGk=');
        expect(first.output.url, isNull);
        expect(first.metadata, {
          'raiFilteredReason': 'STOP',
          'mimeType': 'image/png',
        });
        expect(second.output.b64Json, 'eW8=');
        expect(second.metadata['raiFilteredReason'], 'Done.');
        expect(response.metadata, {
          'model': 'gemini-2.5-flash-image',
          'text': 'Here is your lighthouse.',
        });
        expect(response.usage.promptTokens, 12);
        expect(response.usage.completionTokens, 1290);
        expect(response.usage.totalTokens, 1302);
      });
    });

    test(
      'nothing but the modalities by default; a refusal is no image and '
      'its text; no model or no message fails, naming the property',
      () async {
        final server = MockHttpTransport()
          ..when(HttpMethod.post, url).respond(
            200,
            json: {
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {'text': 'I cannot draw that.'},
                    ],
                  },
                  'finishReason': 'IMAGE_SAFETY',
                },
              ],
            },
          );
        await _runner(
          springBootStarterAiGoogleGenAiImageAutoConfiguration,
          server,
        ).runAsync((context) async {
          final model = context.getBean<GoogleGenAiImageModel>();
          await expectLater(
            model.call(ImagePrompt.text('a cat')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.google.genai.image.model'),
              ),
            ),
          );
          const options = ImageOptions(model: 'models/gemini-2.5-flash-image');
          expect(
            () => model.call(ImagePrompt.text('', options: options)),
            throwsArgumentError,
          );
          final response = await model.call(
            ImagePrompt.text('a cat', options: options),
          );
          expect(jsonBody(server.lastRequest), {
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': 'a cat'},
                ],
              },
            ],
            'generationConfig': {
              'responseModalities': ['TEXT', 'IMAGE'],
            },
          });
          expect(response.results, isEmpty);
          expect(response.metadata, {'text': 'I cannot draw that.'});
          expect(response.usage, same(Usage.empty));
        });
      },
    );

    test('its own base URL and key win over the shared ones; the shared '
        'base URL when it has none', () async {
      const own = 'https://gemini.proxy.test/v1beta';
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          '$own/models/gemini-3-pro-image:generateContent',
        ).respond(200, json: const {'candidates': <Object?>[]});
      await _runner(
        springBootStarterAiGoogleGenAiImageAutoConfiguration,
        server,
        [
          'spring.ai.google.genai.base-url=https://unused.test/v1',
          'spring.ai.google.genai.image.base-url=$own',
          'spring.ai.google.genai.image.api-key=gk-image',
          'spring.ai.google.genai.image.model=gemini-3-pro-image',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await context.getBean<ImageModel>().call(ImagePrompt.text('a cat'));
        expect(server.lastRequest.headers['x-goog-api-key'], 'gk-image');
      });

      const shared = 'https://gemini.shared.test/v1beta';
      final sharedServer = MockHttpTransport()
        ..when(
          HttpMethod.post,
          '$shared/models/gemini-3-pro-image:generateContent',
        ).respond(200, json: const {'candidates': <Object?>[]});
      await _runner(
        springBootStarterAiGoogleGenAiImageAutoConfiguration,
        sharedServer,
        [
          'spring.ai.google.genai.base-url=$shared',
          'spring.ai.google.genai.image.model=gemini-3-pro-image',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await context.getBean<ImageModel>().call(ImagePrompt.text('a cat'));
        expect(sharedServer.lastRequest.headers['x-goog-api-key'], 'gk-test');
      });
    });

    test('a successful answer without candidates fails naming the status, '
        'the content type and the size, never the body; a prompt Google '
        'blocked is no image, as in Spring AI', () async {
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
        )
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'promptFeedback': {'blockReason': 'SAFETY'},
            'usageMetadata': _usage,
          },
        );
      await _runner(
        springBootStarterAiGoogleGenAiImageAutoConfiguration,
        server,
        ['spring.ai.google.genai.image.model=gemini-2.5-flash-image'],
      ).runAsync((context) async {
        final model = context.getBean<ImageModel>();
        await expectLater(
          model.call(ImagePrompt.text('a cat')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              'The Gemini image generation answered 200 without candidates '
                  '(content type [application/json], 2 bytes)',
            ),
          ),
        );
        await expectLater(
          model.call(ImagePrompt.text('a cat')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              allOf(contains('without candidates'), isNot(contains('quota'))),
            ),
          ),
        );
        final blocked = await model.call(ImagePrompt.text('a cat'));
        expect(blocked.results, isEmpty);
        expect(server.requests, hasLength(3));
      });
    });

    test('the build switch: spring.ai.model.image names google-genai', () {
      expectBuildSwitch(
        'springBootStarterAiGoogleGenAiImageAutoConfiguration',
        'spring.ai.model.image',
        'google-genai',
      );
    });
  });

  group('transcription', () {
    const url = '$_v1beta/models/gemini-3.5-transcribe:generateContent';

    test("the audio inline of its extension's type, the instruction with "
        'the language, the sampling; the text, the model version and the '
        'usage; a stream of one response', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'candidates': [
              {
                'content': {
                  'role': 'model',
                  'parts': [
                    {'text': 'Let me think.', 'thought': true},
                    {'text': 'Hello '},
                    {'text': 'there.'},
                  ],
                },
                'finishReason': 'STOP',
              },
            ],
            'usageMetadata': {
              'promptTokenCount': 40,
              'candidatesTokenCount': 3,
              'totalTokenCount': 43,
            },
            'modelVersion': 'gemini-3.5-transcribe-001',
          },
        );
      await _runner(
        springBootStarterAiGoogleGenAiTranscriptionAutoConfiguration,
        server,
        [
          'spring.ai.google.genai.transcription.model=gemini-3.5-transcribe',
          'spring.ai.google.genai.transcription.language=en-US',
          'spring.ai.google.genai.transcription.temperature=0',
          'spring.ai.google.genai.transcription.stop-sequences=END',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<TranscriptionModel>();
        expect(model, isA<GoogleGenAiTranscriptionModel>());
        expect(context.containsBean('googleGenAiTranscriptionModel'), isTrue);
        final audio = _NamedAudio(Uint8List.fromList([1, 2, 3]), 'hello.MP3');
        final response = await model.call(
          AudioTranscriptionPrompt(
            audio,
            options: const GoogleGenAiAudioTranscriptionOptions(
              prompt: 'Write it down verbatim.',
              seed: 3,
            ),
          ),
        );
        expect(server.lastRequest.headers['x-goog-api-key'], 'gk-test');
        expect(jsonBody(server.lastRequest), {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {
                  'inlineData': {
                    'mimeType': 'audio/mp3',
                    'data': base64Encode([1, 2, 3]),
                  },
                },
                {
                  'text':
                      'Write it down verbatim. The audio language is en-US.',
                },
              ],
            },
          ],
          'generationConfig': {
            'seed': 3,
            'temperature': 0.0,
            'stopSequences': ['END'],
          },
        });
        expect(response.text, 'Hello there.');
        expect(response.metadata, {
          'modelVersion': 'gemini-3.5-transcribe-001',
        });
        expect(response.usage.promptTokens, 40);
        expect(response.usage.completionTokens, 3);
        expect(response.usage.totalTokens, 43);

        final streamed = await model
            .streamTranscribe(ByteArrayResource(Uint8List.fromList([4])))
            .toList();
        expect(streamed, ['Hello there.']);
      });
    });

    test('the default instruction and audio/wav without a file name, no '
        'generationConfig by default; no model fails naming the '
        'property', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: const <String, Object?>{'candidates': <Object?>[]},
        );
      await _runner(
        springBootStarterAiGoogleGenAiTranscriptionAutoConfiguration,
        server,
        ['spring.ai.google.genai.transcription.api-key=gk-own'],
      ).runAsync((context) async {
        final model = context.getBean<TranscriptionModel>();
        final audio = ByteArrayResource(Uint8List.fromList([9]));
        await expectLater(
          model.transcribe(audio),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.google.genai.transcription.model'),
            ),
          ),
        );
        final text = await model.transcribe(
          audio,
          const AudioTranscriptionOptions(model: 'gemini-3.5-transcribe'),
        );
        expect(text, '');
        expect(server.lastRequest.headers['x-goog-api-key'], 'gk-own');
        expect(jsonBody(server.lastRequest), {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {
                  'inlineData': {
                    'mimeType': 'audio/wav',
                    'data': base64Encode([9]),
                  },
                },
                {'text': 'Transcribe the audio.'},
              ],
            },
          ],
        });
      });
    });

    test('a successful answer without candidates fails naming the status, '
        'the content type and the size, never the body; a prompt Google '
        'blocked is an empty text, as in Spring AI', () async {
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
          json: {
            'promptFeedback': {'blockReason': 'PROHIBITED_CONTENT'},
          },
        );
      await _runner(
        springBootStarterAiGoogleGenAiTranscriptionAutoConfiguration,
        server,
        ['spring.ai.google.genai.transcription.model=gemini-3.5-transcribe'],
      ).runAsync((context) async {
        final model = context.getBean<TranscriptionModel>();
        final audio = ByteArrayResource(Uint8List.fromList([9]));
        await expectLater(
          model.transcribe(audio),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              'The Gemini transcription answered 200 without candidates '
                  '(content type [application/json], 29 bytes)',
            ),
          ),
        );
        expect(await model.transcribe(audio), '');
        expect(server.requests, hasLength(2));
      });
    });

    test('the build switch: spring.ai.model.audio.transcription names '
        'google-genai', () {
      expectBuildSwitch(
        'springBootStarterAiGoogleGenAiTranscriptionAutoConfiguration',
        'spring.ai.model.audio.transcription',
        'google-genai',
      );
    });
  });

  group('speech', () {
    const url = '$_v1beta/models/gemini-2.5-flash-tts:generateContent';
    final pcm = [1, 0, 2, 0];
    final audio = {
      'candidates': [
        {
          'content': {
            'role': 'model',
            'parts': [
              {
                'inlineData': {
                  'mimeType': 'audio/L16;codec=pcm;rate=24000',
                  'data': base64Encode(pcm),
                },
              },
            ],
          },
          'finishReason': 'STOP',
        },
      ],
      'usageMetadata': {
        'promptTokenCount': 8,
        'candidatesTokenCount': 25,
        'totalTokenCount': 33,
      },
    };

    test('the text after the style prompt, the AUDIO modality, the default '
        'voice Kore; the PCM in a WAV file of 24 kHz, 16-bit, mono, or as '
        'it is; a stream of one response', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: audio)
        ..when(HttpMethod.post, url).respond(200, json: audio)
        ..when(HttpMethod.post, url).respond(200, json: audio);
      await _runner(
        springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration,
        server,
        [
          'spring.ai.google.genai.tts.model=gemini-2.5-flash-tts',
          'spring.ai.google.genai.tts.style-prompt=Say cheerfully',
          'spring.ai.google.genai.tts.language-code=en-US',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<TextToSpeechModel>();
        expect(model, isA<GoogleGenAiTextToSpeechModel>());
        expect(context.containsBean('googleGenAiTextToSpeechModel'), isTrue);
        final response = await model.call(
          const TextToSpeechPrompt('Have a wonderful day!'),
        );
        expect(server.lastRequest.headers['x-goog-api-key'], 'gk-test');
        expect(jsonBody(server.lastRequest), {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': 'Say cheerfully: Have a wonderful day!'},
              ],
            },
          ],
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'voiceConfig': {
                'prebuiltVoiceConfig': {'voiceName': 'Kore'},
              },
              'languageCode': 'en-US',
            },
          },
        });
        final wav = response.speech;
        expect(wav, hasLength(44 + pcm.length));
        expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
        expect(ascii.decode(wav.sublist(8, 16)), 'WAVEfmt ');
        final header = ByteData.sublistView(wav);
        expect(header.getUint32(4, Endian.little), 36 + pcm.length);
        expect(header.getUint16(20, Endian.little), 1);
        expect(header.getUint16(22, Endian.little), 1);
        expect(header.getUint32(24, Endian.little), 24000);
        expect(header.getUint32(28, Endian.little), 48000);
        expect(header.getUint16(32, Endian.little), 2);
        expect(header.getUint16(34, Endian.little), 16);
        expect(ascii.decode(wav.sublist(36, 40)), 'data');
        expect(header.getUint32(40, Endian.little), pcm.length);
        expect(wav.sublist(44), pcm);
        expect(response.usage.promptTokens, 8);
        expect(response.usage.completionTokens, 25);

        final raw = await model.speak(
          'Hi',
          const GoogleGenAiAudioSpeechOptions(
            voice: 'Puck',
            audioEncoding: GoogleGenAiAudioEncoding.pcm,
          ),
        );
        expect(raw, pcm);
        final config =
            (jsonBody(server.lastRequest)['generationConfig']!
                    as Map)['speechConfig']
                as Map;
        expect(config['voiceConfig'], {
          'prebuiltVoiceConfig': {'voiceName': 'Puck'},
        });

        final streamed = await model
            .stream(const TextToSpeechPrompt('Hi'))
            .toList();
        expect(streamed, hasLength(1));
        expect(streamed.single.speech.sublist(44), pcm);
      });
    });

    test('two speakers from the properties: their voices and their turns '
        'instead of the text, which may then be empty; a replicated voice; '
        'no audio, no model or an empty text without turns fails', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: audio)
        ..when(HttpMethod.post, url).respond(200, json: audio)
        ..when(HttpMethod.post, url).respond(
          200,
          json: const <String, Object?>{'candidates': <Object?>[]},
        );
      const tts = 'spring.ai.google.genai.tts';
      await _runner(
        springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration,
        server,
        [
          '$tts.model=gemini-2.5-flash-tts',
          '$tts.voice-name=Puck',
          '$tts.speaker-voice-configs[0].speaker=Joe',
          '$tts.speaker-voice-configs[0].voice-name=Kore',
          '$tts.speaker-voice-configs[1].speaker=Jane',
          '$tts.speaker-voice-configs[1].voice-name=Puck',
          '$tts.multi-speaker-turns[0].speaker=Joe',
          '$tts.multi-speaker-turns[0].text=How is it going?',
          '$tts.multi-speaker-turns[1].speaker=Jane',
          '$tts.multi-speaker-turns[1].text=Not bad.',
          '$tts.audio-encoding=PCM',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<GoogleGenAiTextToSpeechModel>();
        expect(await model.speak(''), pcm);
        expect(jsonBody(server.lastRequest), {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': 'Joe: How is it going?\nJane: Not bad.\n'},
              ],
            },
          ],
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'multiSpeakerVoiceConfig': {
                'speakerVoiceConfigs': [
                  {
                    'speaker': 'Joe',
                    'voiceConfig': {
                      'prebuiltVoiceConfig': {'voiceName': 'Kore'},
                    },
                  },
                  {
                    'speaker': 'Jane',
                    'voiceConfig': {
                      'prebuiltVoiceConfig': {'voiceName': 'Puck'},
                    },
                  },
                ],
              },
            },
          },
        });

        await model.speak(
          'Hello',
          const GoogleGenAiAudioSpeechOptions(
            speakerVoiceConfigs: [],
            multiSpeakerTurns: [],
            replicatedVoice: GoogleGenAiReplicatedVoice(
              [5, 6],
              consentSignature: 'consent-1',
            ),
          ),
        );
        final body = jsonBody(server.lastRequest);
        expect((body['contents']! as List).single, {
          'role': 'user',
          'parts': [
            {'text': 'Hello'},
          ],
        });
        expect(
          (body['generationConfig']! as Map)['speechConfig']! as Map,
          {
            'voiceConfig': {
              'replicatedVoiceConfig': {
                'mimeType': 'audio/wav',
                'voiceSampleAudio': base64Encode([5, 6]),
                'voiceConsentSignature': {'signature': 'consent-1'},
              },
            },
          },
        );

        await expectLater(
          model.speak('Hello'),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('no audio data'),
            ),
          ),
        );
        expect(
          () => model.speak(
            '  ',
            const GoogleGenAiAudioSpeechOptions(multiSpeakerTurns: []),
          ),
          throwsArgumentError,
        );
        expect(
          () => model.speak('Hi', const TextToSpeechOptions(model: '')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.google.genai.tts.model'),
            ),
          ),
        );
      });
    });

    test('a successful answer without candidates fails naming the status, '
        'the content type and the size, never the body; a prompt Google '
        'blocked has no audio, a StateError as in Spring AI', () async {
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
          json: {
            'promptFeedback': {'blockReason': 'SAFETY'},
          },
        );
      await _runner(
        springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration,
        server,
        ['spring.ai.google.genai.tts.model=gemini-2.5-flash-tts'],
      ).runAsync((context) async {
        final model = context.getBean<TextToSpeechModel>();
        await expectLater(
          model.call(const TextToSpeechPrompt('Hello')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              'The Gemini speech answered 200 without candidates '
                  '(content type [application/json], 29 bytes)',
            ),
          ),
        );
        await expectLater(
          model.call(const TextToSpeechPrompt('Hello')),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'Gemini-TTS response contains no audio data',
            ),
          ),
        );
        expect(server.requests, hasLength(2));
      });
    });

    test('a speaker without a voice fails the start naming the '
        'property', () async {
      await _runner(
        springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration,
        MockHttpTransport(),
        ['spring.ai.google.genai.tts.speaker-voice-configs[0].speaker=Joe'],
      ).runAsync((context) {
        expect(
          '${context.startupFailure}',
          contains('spring.ai.google.genai.tts.speaker-voice-configs[0]'),
        );
      });
    });

    test('the build switch: spring.ai.model.audio.speech names '
        'google-genai', () {
      expectBuildSwitch(
        'springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration',
        'spring.ai.model.audio.speech',
        'google-genai',
      );
    });
  });
}
