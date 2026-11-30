import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_ocr/mistral_ai_ocr_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_ocr/mistral_ai_ocr_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's OCR beans: the `MistralOcrApi` client of the group
/// `mistral-ai-ocr` (the bean `mistralOcrApi`), set from
/// `spring.ai.mistralai.ocr.*` (else the chat model's
/// `spring.ai.mistralai.base-url` and `api-key`), and the properties whose
/// `toOptions()` the requests take.
///
/// Spring AI (Java): `MistralAiOcrAutoConfiguration` (which needs a key
/// at startup; here the key may come from a `mistralAiApiKey` bean on
/// each request).
@Configuration()
@ImportHttpServices(group: 'mistral-ai-ocr', types: [MistralOcrApi])
class MistralAiOcrConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.mistral-ai-ocr.*` is never needed (and
  /// still changes them, after); its errors become Spring AI's exceptions
  /// by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer mistralAiOcrGroup(
    MistralAiOcrProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('mistralAiApiKey') ApiKey? apiKey,
  ) {
    final baseUrl = _baseUrl(properties, environment);
    final key =
        properties.apiKey ??
        environment.getProperty('spring.ai.mistralai.api-key');
    return RestClientHttpServiceGroupConfigurer.of(
      (groups) => groups.filterByName(['mistral-ai-ocr']).forEachClient(
        (group, builder) {
          (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
            builder,
          );
          builder.baseUrl(baseUrl);
          ApiKeys.applyTo(builder, apiKey, key);
        },
      ),
    );
  }

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor mistralAiOcrApiKeys(
    MistralAiOcrProperties properties,
    Environment environment,
  ) => AiApiKeyContributor.of([
    AiApiKey(
      'spring.ai.mistralai.ocr.api-key',
      properties.apiKey,
      consequence: _keyConsequence,
    ),
    AiApiKey(
      'spring.ai.mistralai.api-key',
      environment.getProperty('spring.ai.mistralai.api-key'),
      consequence: _keyConsequence,
    ),
  ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor mistralAiOcrAddresses(
    MistralAiOcrProperties properties,
    Environment environment,
  ) => AllowedAddressesContributor.of([_baseUrl(properties, environment)]);

  static String _baseUrl(
    MistralAiOcrProperties properties,
    Environment environment,
  ) =>
      properties.baseUrl ??
      environment.getProperty('spring.ai.mistralai.base-url') ??
      'https://api.mistral.ai';
}

const _keyConsequence =
    "whoever has the app can call Mistral AI's API on your workspace: every "
    'request is billed to you, and its files, batches, fine-tuning jobs and '
    'agents can be read and deleted';
