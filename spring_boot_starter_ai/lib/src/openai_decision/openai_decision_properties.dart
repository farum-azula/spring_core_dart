import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision_model.dart';

/// The `spring.ai.openai.decision.*` properties: the connection of the
/// decision model (the chat model's `spring.ai.openai.*` when not set)
/// and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       decision: openai
///     openai:
///       api-key: ${OPENAI_API_KEY}
///       decision:
///         model: gpt-6-luna
/// ```
///
/// Spring AI (Java): `OpenAiDecisionProperties`
/// (`spring.ai.openai.decision.*`), with the `prompt-cache-key` of
/// OpenAI's API besides.
@ConfigurationProperties('spring.ai.openai.decision')
class OpenAiDecisionProperties {
  /// Where the API is, with its version: the path `/decisions` is added to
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

  /// The Microsoft Foundry deployment of the decision model, sent as its
  /// model. Default: `spring.ai.openai.microsoft-deployment-name`, else
  /// none (the model's name).
  String? microsoftDeploymentName;

  /// The Microsoft Foundry API version (`api-version`). Default:
  /// `spring.ai.openai.microsoft-foundry-service-version`, else none
  /// (`2024-10-21` on a deployment's path).
  String? microsoftFoundryServiceVersion;

  /// The model, such as `gpt-6-luna`. Required: no default model (Spring
  /// AI's is `gpt-6-luna`).
  String? model;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  /// Default: none.
  String? safetyIdentifier;

  /// The key that groups requests of one prompt prefix for the cache.
  /// Default: none.
  String? promptCacheKey;

  /// The decision model's default options of these properties, of
  /// [deploymentName] (Microsoft Foundry's) over the model.
  OpenAiDecisionOptions toOptions([String? deploymentName]) =>
      OpenAiDecisionOptions(
        model: deploymentName ?? model,
        safetyIdentifier: safetyIdentifier,
        promptCacheKey: promptCacheKey,
      );
}
