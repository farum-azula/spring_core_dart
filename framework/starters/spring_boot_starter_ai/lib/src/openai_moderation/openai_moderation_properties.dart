import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_model.dart';

/// The `spring.ai.openai.moderation.*` properties: the connection of the
/// moderation model (the chat model's `spring.ai.openai.*` when not set)
/// and its model.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       moderation: openai
///     openai:
///       api-key: ${OPENAI_API_KEY}
/// ```
///
/// Spring AI (Java): `OpenAiModerationProperties`
/// (`spring.ai.openai.moderation.*`, without the `.options` segment of
/// 1.x).
@ConfigurationProperties('spring.ai.openai.moderation')
class OpenAiModerationProperties {
  /// Where the API is, with its version: the path `/moderations` is added to
  /// it. Default: `spring.ai.openai.base-url` (the application's
  /// `OpenAiConnectionDetails` bean's instead, when it has one), else the
  /// environment's `AZURE_OPENAI_BASE_URL` or `OPENAI_BASE_URL`, else
  /// `https://api.openai.com/v1`.
  String? baseUrl;

  /// The API key, sent as `Authorization: Bearer` (as `api-key` on
  /// Microsoft Foundry; blank sends none). Default:
  /// `spring.ai.openai.api-key` (the application's
  /// `OpenAiConnectionDetails` bean's instead, when it has one), else the
  /// provider's environment variable for its own host (`OPENAI_API_KEY`
  /// for `https://api.openai.com`), else none.
  String? apiKey;

  /// The organization, sent as `OpenAI-Organization`. Default:
  /// `spring.ai.openai.organization-id`, else none.
  String? organizationId;

  /// The project, sent as `OpenAI-Project`. Default:
  /// `spring.ai.openai.project-id`, else none.
  String? projectId;

  /// Whether the API is Microsoft Foundry's (Azure OpenAI): the key sent
  /// as `api-key`, the query parameter `api-version`, the calls on the
  /// deployment's path unless the base URL ends with `/openai/v1`. Either
  /// this or `spring.ai.openai.microsoft-foundry` `true` is enough; also
  /// detected from an Azure base URL. Default: `false`.
  bool microsoftFoundry = false;

  /// Whether the API is GitHub Models', as
  /// `spring.ai.openai.git-hub-models` (either one `true` is enough).
  /// Default: `false`.
  bool gitHubModels = false;

  /// The Microsoft Foundry deployment of the moderation model, sent as its
  /// model. Default: `spring.ai.openai.microsoft-deployment-name`, else
  /// none (the model's name).
  String? microsoftDeploymentName;

  /// The Microsoft Foundry API version (`api-version`). Default:
  /// `spring.ai.openai.microsoft-foundry-service-version`, else none
  /// (`2024-10-21` on a deployment's path).
  String? microsoftFoundryServiceVersion;

  /// The model. Default: `omni-moderation-latest`, Spring AI's and
  /// OpenAI's: the moderation endpoint is free to use.
  String model = OpenAiModerationModel.defaultModel;

  /// The moderation model's default options of these properties, of
  /// [deploymentName] (Microsoft Foundry's) over the model.
  OpenAiModerationOptions toOptions([String? deploymentName]) =>
      OpenAiModerationOptions(model: deploymentName ?? model);
}
