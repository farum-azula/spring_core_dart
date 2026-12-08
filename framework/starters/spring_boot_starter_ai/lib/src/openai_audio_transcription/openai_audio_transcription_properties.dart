import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription_model.dart';

/// The `spring.ai.openai.audio.transcription.*` properties: the
/// connection of the transcription model (the chat model's
/// `spring.ai.openai.*` when not set) and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       audio:
///         transcription: openai
///     openai:
///       api-key: ${OPENAI_API_KEY}
///       audio:
///         transcription:
///           model: gpt-transcribe
///           response-format: json
/// ```
///
/// `gpt-transcribe` is OpenAI's model for recorded speech; `whisper-1`,
/// `gpt-4o-transcribe`, `gpt-4o-mini-transcribe` and
/// `gpt-4o-transcribe-diarize` shut down on 26 February 2027.
///
/// Spring AI (Java): `OpenAiAudioTranscriptionProperties`
/// (`spring.ai.openai.audio.transcription.*`, without the `.options`
/// segment of 1.x).
@ConfigurationProperties('spring.ai.openai.audio.transcription')
class OpenAiAudioTranscriptionProperties {
  /// Where the API is, with its version: the path
  /// `/audio/transcriptions` is added to it. Default:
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

  /// The Microsoft Foundry deployment of the transcription model, sent as its
  /// model. Default: `spring.ai.openai.microsoft-deployment-name`, else
  /// none (the model's name).
  String? microsoftDeploymentName;

  /// The Microsoft Foundry API version (`api-version`). Default:
  /// `spring.ai.openai.microsoft-foundry-service-version`, else none
  /// (`2024-10-21` on a deployment's path).
  String? microsoftFoundryServiceVersion;

  /// The model, such as `gpt-transcribe`. Required: no default model.
  String? model;

  /// The format of the answer: `json`, `text`, `srt`, `verbose_json`,
  /// `vtt` or `diarized_json`. Default: `text`, as in Spring AI (no
  /// usage comes with it; `json` has it).
  OpenAiAudioTranscriptionResponseFormat? responseFormat =
      OpenAiAudioTranscriptionResponseFormat.text;

  /// A text that guides the style, or the end of a previous segment.
  /// Default: none.
  String? prompt;

  /// The language of the audio, in ISO-639-1 (`en`), for `whisper-1` and
  /// the `gpt-4o-*` models (`gpt-transcribe` takes a list, `languages`,
  /// in its place, which this starter does not send yet). Default: none
  /// (heard).
  String? language;

  /// The sampling temperature, 0 to 1. Default: none (OpenAI's, 0).
  double? temperature;

  /// The times of a `verbose_json` answer: `word`, `segment`. Default:
  /// none (OpenAI's, `segment`).
  List<OpenAiAudioTranscriptionTimestampGranularity>? timestampGranularities;

  /// What more the answer includes: `logprobs` (with `json`). Default:
  /// none.
  List<String>? include;

  /// How the audio is cut into chunks: `auto` (a voice activity
  /// detection of its own is not a property, as in Spring AI). Default:
  /// none.
  String? chunkingStrategy;

  /// The names of the known speakers of a diarized answer. Default: none.
  List<String>? knownSpeakerNames;

  /// The samples of the known speakers' voices, as `data:` URLs. Default:
  /// none.
  List<String>? knownSpeakerReferences;

  /// The transcription model's default options of these properties, of
  /// [deploymentName] (Microsoft Foundry's) over the model; an
  /// `IllegalArgumentException`-like [ArgumentError] when
  /// `chunking-strategy` is not `auto`.
  OpenAiAudioTranscriptionOptions toOptions([String? deploymentName]) {
    if (chunkingStrategy case final strategy?
        when strategy.toLowerCase() != 'auto') {
      throw ArgumentError.value(
        strategy,
        'spring.ai.openai.audio.transcription.chunking-strategy',
        "only 'auto' is supported through the properties; set "
            'OpenAiAudioTranscriptionOptions.chunkingStrategy otherwise',
      );
    }
    return OpenAiAudioTranscriptionOptions(
      model: deploymentName ?? model,
      responseFormat: responseFormat,
      prompt: prompt,
      language: language,
      temperature: temperature,
      timestampGranularities: timestampGranularities,
      include: include,
      chunkingStrategy: chunkingStrategy?.toLowerCase(),
      knownSpeakerNames: knownSpeakerNames,
      knownSpeakerReferences: knownSpeakerReferences,
    );
  }
}
