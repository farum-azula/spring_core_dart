import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/audio/text_to_speech_model_observation.dart';
import 'package:spring_boot_starter_ai/src/audio/transcription_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/decision/decision_model_observation.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/image/image_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';

/// The token usage metric of the chat models: with the application's
/// `AiMeterRegistry` bean, the tokens of every call are counted into it
/// (`gen_ai.client.token.usage`); without one, nothing is.
///
/// The handlers that log the prompts and the answers are modules of
/// their own, in the build only when `spring.ai.chat.observations.*`
/// switch them on.
///
/// Spring AI (Java): `ChatObservationAutoConfiguration` (its handlers
/// on a `MeterRegistry` bean).
@Configuration()
class ChatObservationConfiguration {
  /// Counts the tokens of the chat model calls.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnBean(AiMeterRegistry)
  ChatModelMeterObservationHandler chatModelMeterObservationHandler(
    AiMeterRegistry meterRegistry,
  ) => ChatModelMeterObservationHandler(meterRegistry);
}

/// The token usage metric of the embedding models, as
/// [ChatObservationConfiguration]'s.
///
/// Spring AI (Java): `EmbeddingObservationAutoConfiguration`.
@Configuration()
class EmbeddingObservationConfiguration {
  /// Counts the tokens of the embedding model calls.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnBean(AiMeterRegistry)
  EmbeddingModelMeterObservationHandler embeddingModelMeterObservationHandler(
    AiMeterRegistry meterRegistry,
  ) => EmbeddingModelMeterObservationHandler(meterRegistry);
}

/// The token usage metric of the image models, as
/// [ChatObservationConfiguration]'s.
///
/// Spring AI (Java): `ImageObservationAutoConfiguration` (without the
/// handler that logs the prompts, `spring.ai.image.observations.*`).
@Configuration()
class ImageObservationConfiguration {
  /// Counts the tokens of the image model calls.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnBean(AiMeterRegistry)
  ImageModelMeterObservationHandler imageModelMeterObservationHandler(
    AiMeterRegistry meterRegistry,
  ) => ImageModelMeterObservationHandler(meterRegistry);
}

/// The token usage metric of the transcription and speech models, as
/// [ChatObservationConfiguration]'s.
///
/// Spring AI (Java): `AudioObservationAutoConfiguration` (without the
/// handlers that log the texts, `spring.ai.audio.*.observations.*`).
@Configuration()
class AudioObservationConfiguration {
  /// Counts the tokens of the transcription model calls.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnBean(AiMeterRegistry)
  TranscriptionModelMeterObservationHandler
  transcriptionModelMeterObservationHandler(AiMeterRegistry meterRegistry) =>
      TranscriptionModelMeterObservationHandler(meterRegistry);

  /// Counts the tokens of the speech model calls.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnBean(AiMeterRegistry)
  TextToSpeechModelMeterObservationHandler
  textToSpeechModelMeterObservationHandler(AiMeterRegistry meterRegistry) =>
      TextToSpeechModelMeterObservationHandler(meterRegistry);
}

/// The token usage metric of the decision models, as
/// [ChatObservationConfiguration]'s.
///
/// Spring AI (Java): `DecisionObservationAutoConfiguration`.
@Configuration()
class DecisionObservationConfiguration {
  /// Counts the tokens of the decision model calls.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnBean(AiMeterRegistry)
  DecisionModelMeterObservationHandler decisionModelMeterObservationHandler(
    AiMeterRegistry meterRegistry,
  ) => DecisionModelMeterObservationHandler(meterRegistry);
}
