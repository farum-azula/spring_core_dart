import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image_model.dart';

/// The `spring.ai.openai.image.*` properties: the connection of the image
/// model (the chat model's `spring.ai.openai.*` when not set) and its
/// settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       image: openai
///     openai:
///       api-key: ${OPENAI_API_KEY}
///       image:
///         model: gpt-image-2.6-sunburst
///         size: 1536x1024
///         quality: medium
/// ```
///
/// Spring AI (Java): `OpenAiImageProperties` (`spring.ai.openai.image.*`,
/// without the `.options` segment of 1.x), and the settings of OpenAI's
/// current API besides.
@ConfigurationProperties('spring.ai.openai.image')
class OpenAiImageProperties {
  /// Where the API is, with its version: the path
  /// `/images/generations` is added to it. Default:
  /// `spring.ai.openai.base-url` (the application's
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

  /// The Microsoft Foundry deployment of the image model, sent as its
  /// model. Default: `spring.ai.openai.microsoft-deployment-name`, else
  /// none (the model's name).
  String? microsoftDeploymentName;

  /// The Microsoft Foundry API version (`api-version`). Default:
  /// `spring.ai.openai.microsoft-foundry-service-version`, else none
  /// (`2024-10-21` on a deployment's path).
  String? microsoftFoundryServiceVersion;

  /// The model, such as `gpt-image-2.6-sunburst`. Required: no default model.
  String? model;

  /// How many images, 1 to 10. Default: none (OpenAI's, 1).
  int? n;

  /// The width in pixels, sent with the height as `size`. Default: none.
  int? width;

  /// The height in pixels, sent with the width as `size`. Default: none.
  int? height;

  /// The size, `WIDTHxHEIGHT` or `auto`; it wins over the width and
  /// height. Default: none (OpenAI's, `auto`).
  String? size;

  /// `auto`, `low`, `medium` or `high` (more by model). Default: none
  /// (OpenAI's, `auto`).
  String? quality;

  /// `url` or `b64_json`, for the retired models only. Default: none.
  String? responseFormat;

  /// `vivid` or `natural`, for the retired models only. Default: none.
  String? style;

  /// The end user (deprecated by OpenAI for `safety-identifier`).
  /// Default: none.
  String? user;

  /// `transparent`, `opaque` or `auto`. Default: none (OpenAI's,
  /// `auto`).
  String? background;

  /// How strict the filtering is: `low` or `auto`. Default: none
  /// (OpenAI's, `auto`).
  String? moderation;

  /// `png`, `webp`, `jpeg`, `gif` or `svg`. Default: none (OpenAI's,
  /// `png`).
  String? outputFormat;

  /// The compression of a `webp` or `jpeg` image, 0 to 100. Default:
  /// none (OpenAI's, 100).
  int? outputCompression;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  /// Default: none.
  String? safetyIdentifier;

  /// How much the model plans the image: `low`, `medium` or `high`.
  /// Default: none (the model's).
  String? complexity;

  /// The frames of a `gif` image, 2 to 16. Default: none (OpenAI's, 9).
  int? frameCount;

  /// The time of each frame of a `gif` image, in milliseconds. Default:
  /// none (OpenAI's, 200).
  int? frameDurationMs;

  /// The image model's default options of these properties, of
  /// [deploymentName] (Microsoft Foundry's) over the model.
  OpenAiImageOptions toOptions([String? deploymentName]) => OpenAiImageOptions(
    model: deploymentName ?? model,
    n: n,
    width: width,
    height: height,
    size: size,
    quality: quality,
    responseFormat: responseFormat,
    style: style,
    user: user,
    background: background,
    moderation: moderation,
    outputFormat: outputFormat,
    outputCompression: outputCompression,
    safetyIdentifier: safetyIdentifier,
    complexity: complexity,
    frameCount: frameCount,
    frameDurationMs: frameDurationMs,
  );
}
