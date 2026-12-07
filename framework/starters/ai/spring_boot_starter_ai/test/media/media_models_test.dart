// The other models' defaults: transcribe and speak by call, streams that
// fail unless a provider streams, and the image and moderation shapes.
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

final class _Transcriber extends TranscriptionModel {
  @override
  Future<AudioTranscriptionResponse> call(
    AudioTranscriptionPrompt prompt,
  ) async => AudioTranscriptionResponse(
    '${prompt.audio.description} said hello (${prompt.options?.model})',
  );
}

final class _Speaker extends TextToSpeechModel {
  @override
  Future<TextToSpeechResponse> call(TextToSpeechPrompt prompt) async =>
      TextToSpeechResponse(Uint8List.fromList(prompt.text.codeUnits));
}

void main() {
  test('transcribe by call; no stream unless the provider has one', () async {
    final audio = ByteArrayResource(Uint8List(4), description: 'memo');
    expect(
      await _Transcriber().transcribe(
        audio,
        const AudioTranscriptionOptions(model: 'whisper'),
      ),
      'memo said hello (whisper)',
    );
    await expectLater(
      _Transcriber().streamTranscribe(audio).toList(),
      throwsUnsupportedError,
    );
  });

  test('speak by call', () async {
    expect(await _Speaker().speak('hi'), Uint8List.fromList('hi'.codeUnits));
    expect(_Speaker().options.voice, isNull);
  });

  test('images and moderation', () {
    final images = ImageResponse([
      const ImageGeneration(Image(url: 'https://x.test/a.png')),
    ]);
    expect(images.result!.output.url, 'https://x.test/a.png');
    expect(ImagePrompt.text('A whale').messages.single.text, 'A whale');
    final verdict = ModerationResponse([
      const ModerationResult(flagged: true),
    ], model: 'omni-moderation');
    expect(verdict.results.single.flagged, isTrue);
  });
}
