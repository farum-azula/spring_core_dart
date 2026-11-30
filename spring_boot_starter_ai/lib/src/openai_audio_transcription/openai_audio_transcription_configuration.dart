import 'package:spring_boot_starter_ai/src/audio/transcription_model_observation.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription_api.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription_model.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's transcription beans: the `OpenAiAudioTranscriptionApi` client
/// of the group `openai-audio-transcription`, set from
/// `spring.ai.openai.audio.transcription.*` (else the chat model's
/// `spring.ai.openai.*`), and the transcription model on it.
///
/// Spring AI (Java): `OpenAiAudioTranscriptionAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'openai-audio-transcription',
  types: [OpenAiAudioTranscriptionApi],
)
class OpenAiAudioTranscriptionConfiguration {
  /// The group's base URL, key, organization and project, so
  /// `spring.http.serviceclient.openai-audio-transcription.*` is never
  /// needed (and still changes them, after); its errors become Spring
  /// AI's exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer openAiAudioTranscriptionGroup(
    OpenAiAudioTranscriptionProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('openAiApiKey') ApiKey? apiKey,
  ) => _connection(
    properties,
    environment,
  ).groupConfigurer('openai-audio-transcription', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor openAiAudioTranscriptionApiKeys(
    OpenAiAudioTranscriptionProperties properties,
    Environment environment,
  ) => OpenAiConnection.apiKeys(
    'spring.ai.openai.audio.transcription.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor openAiAudioTranscriptionAddresses(
    OpenAiAudioTranscriptionProperties properties,
    Environment environment,
  ) => _connection(properties, environment).addresses();

  /// The transcription model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `OpenAiAudioTranscriptionModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiAudioTranscriptionModel openAiSdkAudioTranscriptionModel(
    OpenAiAudioTranscriptionApi api,
    OpenAiAudioTranscriptionProperties properties,
    Environment environment,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TranscriptionModelObservationConvention? observationConvention,
  ) => OpenAiAudioTranscriptionModel(
    api,
    properties.toOptions(
      _connection(properties, environment).deploymentName,
    ),
    mapper,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static OpenAiConnection _connection(
    OpenAiAudioTranscriptionProperties properties,
    Environment environment,
  ) => OpenAiConnection.resolve(
    environment,
    baseUrl: properties.baseUrl,
    apiKey: properties.apiKey,
    organizationId: properties.organizationId,
    projectId: properties.projectId,
    microsoftFoundry: properties.microsoftFoundry,
    gitHubModels: properties.gitHubModels,
    deploymentName: properties.microsoftDeploymentName,
    serviceVersion: properties.microsoftFoundryServiceVersion,
    model: properties.model,
  );
}
