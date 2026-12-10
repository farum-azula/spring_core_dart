import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_model.dart';

/// The `spring.ai.openai.audio.speech.*` properties: the connection of
/// the speech model (the chat model's `spring.ai.openai.*` when not set)
/// and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       audio:
///         speech: openai
///     openai:
///       api-key: ${OPENAI_API_KEY}
///       audio:
///         speech:
///           model: gpt-4o-mini-tts
///           voice: marin
///           response-format: opus
/// ```
///
/// `tts-1`, `tts-1-hd` and `gpt-4o-mini-tts` shut down on 6 January 2027,
/// and OpenAI names no model for `/audio/speech` after them: their
/// successor, `gpt-realtime-2.1-mini`, is on the Realtime API only. The
/// model then is one of a server that keeps the endpoint.
///
/// Spring AI (Java): `OpenAiAudioSpeechProperties`
/// (`spring.ai.openai.audio.speech.*`, without the `.options` segment of
/// 1.x).
@ConfigurationProperties('spring.ai.openai.audio.speech')
class OpenAiAudioSpeechProperties {
  /// Where the API is, with its version: the path `/audio/speech` is added to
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

  /// The Microsoft Foundry deployment of the speech model, sent as its
  /// model. Default: `spring.ai.openai.microsoft-deployment-name`, else
  /// none (the model's name).
  String? microsoftDeploymentName;

  /// The Microsoft Foundry API version (`api-version`). Default:
  /// `spring.ai.openai.microsoft-foundry-service-version`, else none
  /// (`2024-10-21` on a deployment's path).
  String? microsoftFoundryServiceVersion;

  /// The model, such as `gpt-4o-mini-tts`. Required: no default model.
  String? model;

  /// The voice: `alloy`, `ash`, `ballad`, `coral`, `echo`, `fable`,
  /// `onyx`, `nova`, `sage`, `shimmer`, `verse`, `marin` or `cedar`.
  /// Default: `alloy`, as in Spring AI (OpenAI has none, and a voice
  /// costs nothing more than another).
  String voice = 'alloy';

  /// The format: `mp3`, `opus`, `aac`, `flac`, `wav` or `pcm`. Default:
  /// none (OpenAI's, `mp3`).
  String? responseFormat;

  /// How fast, 0.25 to 4. Default: none (OpenAI's, 1).
  double? speed;

  /// How to say the text (not for `tts-1` and `tts-1-hd`). Default:
  /// none.
  String? instructions;

  /// A text said instead of every prompt's. Default: none.
  String? input;

  /// The speech model's default options of these properties, of
  /// [deploymentName] (Microsoft Foundry's) over the model.
  OpenAiAudioSpeechOptions toOptions([String? deploymentName]) =>
      OpenAiAudioSpeechOptions(
        model: deploymentName ?? model,
        voice: voice,
        format: responseFormat,
        speed: speed,
        instructions: instructions,
        input: input,
      );
}
