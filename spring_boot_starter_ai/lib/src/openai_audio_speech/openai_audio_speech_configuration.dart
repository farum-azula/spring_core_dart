import 'package:spring_boot_starter_ai/src/audio/text_to_speech_model_observation.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_api.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_model.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's speech beans: the `OpenAiAudioSpeechApi` client of the group
/// `openai-audio-speech`, set from `spring.ai.openai.audio.speech.*`
/// (else the chat model's `spring.ai.openai.*`), and the speech model on
/// it.
///
/// Spring AI (Java): `OpenAiAudioSpeechAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'openai-audio-speech',
  types: [OpenAiAudioSpeechApi],
)
class OpenAiAudioSpeechConfiguration {
  /// The group's base URL, key, organization and project, so
  /// `spring.http.serviceclient.openai-audio-speech.*` is never needed
  /// (and still changes them, after); its errors become Spring AI's
  /// exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer openAiAudioSpeechGroup(
    OpenAiAudioSpeechProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('openAiApiKey') ApiKey? apiKey,
  ) => _connection(
    properties,
    environment,
  ).groupConfigurer('openai-audio-speech', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor openAiAudioSpeechApiKeys(
    OpenAiAudioSpeechProperties properties,
    Environment environment,
  ) => OpenAiConnection.apiKeys(
    'spring.ai.openai.audio.speech.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor openAiAudioSpeechAddresses(
    OpenAiAudioSpeechProperties properties,
    Environment environment,
  ) => _connection(properties, environment).addresses();

  /// The speech model, its calls retried by [retryTemplate] and observed
  /// in [observationRegistry]; the application's own
  /// `OpenAiAudioSpeechModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiAudioSpeechModel openAiSdkAudioSpeechModel(
    OpenAiAudioSpeechApi api,
    OpenAiAudioSpeechProperties properties,
    Environment environment,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TextToSpeechModelObservationConvention? observationConvention,
  ) => OpenAiAudioSpeechModel(
    api,
    properties.toOptions(
      _connection(properties, environment).deploymentName,
    ),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static OpenAiConnection _connection(
    OpenAiAudioSpeechProperties properties,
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
