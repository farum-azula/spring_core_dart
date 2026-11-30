import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_model.dart';

/// The `spring.ai.mistralai.moderation.*` properties: the connection of
/// the moderation model (the chat model's `spring.ai.mistralai.base-url`
/// and `api-key` when not set) and its model.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       moderation: mistral
///     mistralai:
///       api-key: ${MISTRAL_API_KEY}
/// ```
///
/// Spring AI (Java): `MistralAiModerationProperties`
/// (`spring.ai.mistralai.moderation.*`, without the `.options` segment of
/// 1.x).
@ConfigurationProperties('spring.ai.mistralai.moderation')
class MistralAiModerationProperties {
  /// Where the API is: the path `/v1/moderations` is added to it.
  /// Default: `spring.ai.mistralai.base-url`, else
  /// `https://api.mistral.ai`.
  String? baseUrl;

  /// The API key, sent as `Authorization: Bearer`. Default:
  /// `spring.ai.mistralai.api-key`, else none.
  String? apiKey;

  /// The model. Default: `mistral-moderation-latest`, Spring AI's and
  /// Mistral AI's only moderation model.
  String model = MistralAiModerationModel.defaultModel;

  /// The moderation model's default options of these properties.
  MistralAiModerationOptions toOptions() =>
      MistralAiModerationOptions(model: model);
}
