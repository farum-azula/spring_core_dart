import 'dart:convert';

import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_messages.dart';

/// [model] as the path of `/models/{model}:generateContent`: without the
/// `models/` of its resource name.
String geminiModelPath(String model) =>
    model.startsWith('models/') ? model.substring('models/'.length) : model;

/// [media] as a part: its bytes in base64 (`inlineData`), or its address
/// (`fileData`, a Files API URI or a public URL), with its media type.
///
/// Spring AI (Java): `Part.fromBytes` and `Part.fromUri` of the image
/// model's media.
GeminiPart geminiMediaPart(Media media) => switch (media) {
  Media(:final bytes?) => GeminiPart(
    inlineData: GeminiBlob(mimeType: media.mimeType, data: base64Encode(bytes)),
  ),
  Media(:final uri?) => GeminiPart(
    fileData: GeminiFileData(mimeType: media.mimeType, fileUri: '$uri'),
  ),
  _ => throw ArgumentError.value(media, 'media', 'has neither bytes nor uri'),
};

/// The text of [response]'s first candidate: its parts' texts that are no
/// thoughts, joined; `null` when it has none.
///
/// Spring AI (Java): Google's SDK `GenerateContentResponse.text()`.
String? geminiText(GeminiGenerateContentResponse response) {
  final parts =
      response.candidates.firstOrNull?.content?.parts ?? const <GeminiPart>[];
  final texts = [
    for (final part in parts)
      if (part.thought != true) ?part.text,
  ];
  return texts.isEmpty ? null : texts.join();
}

/// [usage] as the starter counts it: the prompt's tokens in, the
/// candidates' out, the cached ones read, Google's counts as the native
/// usage.
Usage geminiUsage(GeminiUsageMetadata? usage) => usage == null
    ? Usage.empty
    : Usage(
        promptTokens: usage.promptTokenCount ?? 0,
        completionTokens: usage.candidatesTokenCount ?? 0,
        totalTokens: usage.totalTokenCount,
        cacheReadInputTokens: usage.cachedContentTokenCount,
        nativeUsage: usage,
      );
