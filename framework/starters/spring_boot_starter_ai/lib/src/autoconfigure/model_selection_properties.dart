import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.model.*` properties: which provider's model of each
/// kind is in the application. Each is a build switch: a provider no
/// property names is no code at all.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       chat: anthropic          # or a list: [anthropic, ollama]
///       embedding: openai
///       decision: ollama         # or a list: [systemone, openai]
///       ocr: mistral
/// ```
///
/// Spring AI (Java): `SpringAIModelProperties` (`spring.ai.model.*`;
/// there `none` turns one off and a missing value means every provider on
/// the classpath, here a missing value means none).
@ConfigurationProperties('spring.ai.model')
class ModelSelectionProperties {
  /// The chat models: `anthropic`, `openai`, `google-genai`, `ollama`,
  /// `mistral`, `deepseek`. Required for a chat model: none by default.
  List<String> chat = [];

  /// The embedding model: `openai`, `ollama`, `mistral`, `supabase` (the
  /// Supabase Edge Runtime's gte-small; Google's is
  /// `spring.ai.model.embedding.text`). Default: none.
  String? embedding;

  /// The image model: `openai`, `google-genai`. Default: none.
  String? image;

  /// The audio models.
  AudioModelSelectionProperties audio = AudioModelSelectionProperties();

  /// The moderation model: `openai`, `mistral`. Default: none.
  String? moderation;

  /// The OCR API: `mistral`. Default: none (Spring AI's
  /// `MistralAiOcrAutoConfiguration` reads it too, with none meaning
  /// Mistral's).
  String? ocr;

  /// The decision models: `openai`, `ollama`, `systemone`; one or a list,
  /// each a bean of its own (`openAiDecisionModel`, `ollamaDecisionModel`,
  /// `systemOneDecisionModel`). Default: none.
  List<String> decision = [];
}

/// The `spring.ai.model.audio.*` properties.
///
/// Spring AI (Java): `SpringAIModelProperties.AUDIO_TRANSCRIPTION_MODEL`
/// and `AUDIO_SPEECH_MODEL`.
class AudioModelSelectionProperties {
  /// The transcription model: `openai`, `google-genai`. Default: none.
  String? transcription;

  /// The speech model: `openai`, `google-genai`. Default: none.
  String? speech;
}

/// The `spring.ai.tokenizer.*` properties (not in Spring AI).
@ConfigurationProperties('spring.ai.tokenizer')
class TokenizerProperties {
  /// The encoding whose `Tokenizer` and `TokenCountEstimator` beans are
  /// made: `cl100k_base`, `o200k_base` or `bert_base_uncased` (a build
  /// switch: the others' data is not in the application). Default: none.
  String? encoding;
}
