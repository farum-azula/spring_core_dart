import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';

/// The `spring.ai.openai.*` properties: where the API is (OpenAI's, or a
/// compatible server's such as Groq's), the key, and the chat model's
/// settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       chat: openai
///     openai:
///       base-url: https://api.groq.com/openai/v1 # a compatible server
///       api-key: ${GROQ_API_KEY}
///       chat:
///         model: qwen/qwen3.6-27b
///         reasoning-effort: none
///         max-completion-tokens: 1024
/// ```
///
/// Microsoft Foundry (Azure OpenAI) and GitHub Models are OpenAI's API
/// too:
///
/// ```yaml
/// spring:
///   ai:
///     openai:
///       base-url: https://my-library.openai.azure.com
///       api-key: ${MICROSOFT_FOUNDRY_API_KEY}
///       microsoft-deployment-name: books-chat
///       chat:
///         model: gpt-6.1-terra
/// ```
///
/// The key not set, an environment variable is read, and sent only to
/// the provider's own host: `OPENAI_API_KEY` for `https://api.openai.com`
/// (not for a compatible server), `MICROSOFT_FOUNDRY_API_KEY` on
/// Microsoft Foundry (`*.openai.azure.com`,
/// `*.cognitiveservices.azure.com`), `GITHUB_TOKEN` on GitHub Models.
/// The address not set, `AZURE_OPENAI_BASE_URL`, else `OPENAI_BASE_URL`,
/// as Spring AI's `OpenAiSetup`.
/// Spring AI's `credential` (an Azure `TokenCredential`, Microsoft Entra
/// ID) is not supported: Microsoft Foundry takes a key, of the properties,
/// of the variables, or of the application's `openAiApiKey` bean.
///
/// Spring AI (Java): `OpenAiCommonProperties` and `OpenAiChatProperties`
/// (`spring.ai.openai.chat.*`, without the `.options` segment of 1.x).
@ConfigurationProperties('spring.ai.openai')
class OpenAiProperties {
  /// Where the API is, with its version: each model's path
  /// (`/chat/completions`, `/responses`, `/embeddings`, ...) is added to
  /// it. Default:
  /// `https://api.openai.com/v1` (`https://models.github.ai/inference` on
  /// GitHub Models; Microsoft Foundry's must be set).
  String baseUrl = 'https://api.openai.com/v1';

  /// The API key, sent as `Authorization: Bearer` (as `api-key` on
  /// Microsoft Foundry). Default: none (the provider's environment
  /// variable, for the provider's own host).
  String? apiKey;

  /// The organization the calls are billed to, sent as
  /// `OpenAI-Organization`. Default: none (the key's default).
  String? organizationId;

  /// The project the calls belong to, sent as `OpenAI-Project`. Default:
  /// none (the key's default).
  String? projectId;

  /// The model of a chat model that names none
  /// (`spring.ai.openai.chat.model`, `spring.ai.openai.responses.model`).
  /// Default: none.
  String? model;

  /// How long a call waits for the server without a byte. Default: 60
  /// seconds.
  Duration timeout = const Duration(seconds: 60);

  /// Headers sent with every call. Default: none.
  Map<String, String> customHeaders = {};

  /// Whether the API is Microsoft Foundry's (Azure OpenAI): the key sent
  /// as `api-key`, the query parameter `api-version`, and the calls on
  /// the deployment's path (`/openai/deployments/<deployment>`) unless the
  /// base URL ends with `/openai/v1`. Also detected from a base URL
  /// ending with `openai.azure.com` or `cognitiveservices.azure.com`, a
  /// deployment name or a service version. Default: `false`.
  bool microsoftFoundry = false;

  /// Whether the API is GitHub Models' (its base URL
  /// `https://models.github.ai/inference` unless an organization's is
  /// set); also detected from that base URL. GitHub Models has no
  /// Responses API. Default: `false`.
  bool gitHubModels = false;

  /// The Microsoft Foundry deployment every model calls, sent as the
  /// model (and in the path, unless the base URL ends with `/openai/v1`);
  /// set, it means Microsoft Foundry. Default: none (each model's name).
  String? microsoftDeploymentName;

  /// The Microsoft Foundry API version (`api-version`), such as
  /// `2025-04-01-preview`; set, it means Microsoft Foundry. Default: none
  /// (`2024-10-21` on a deployment's path, `2025-04-01-preview` for the
  /// Responses API, none sent on `/openai/v1`).
  String? microsoftFoundryServiceVersion;

  /// The chat model's settings.
  OpenAiChatProperties chat = OpenAiChatProperties();
}

/// The `spring.ai.openai.chat.*` properties: the chat model's own
/// connection (each setting not set is `spring.ai.openai.*`'s) and its
/// default options.
///
/// Spring AI (Java): `OpenAiChatProperties`.
class OpenAiChatProperties {
  /// The API the chat model calls: `chat-completions` (`OpenAiChatModel`)
  /// or `responses` (`OpenAiResponsesChatModel`, set from
  /// `spring.ai.openai.responses.*`); only the chosen model's code is in
  /// the build, and another value leaves no OpenAI chat model. Default:
  /// `chat-completions`, which every compatible server has.
  ///
  /// Tool calling with `gpt-6-astra`, `gpt-6.1-sol`, `gpt-6.1-terra`,
  /// `gpt-6.2-astra` and `gpt-6.2-sol` needs `responses`: those models
  /// answer on Chat Completions, but not with tools. `gpt-6-sol` and
  /// `gpt-6-luna` call tools on Chat Completions only with
  /// `reasoning-effort: none`.
  OpenAiChatApi api = OpenAiChatApi.chatCompletions;

  /// The chat model's own address, instead of `spring.ai.openai.base-url`.
  /// Default: none.
  String? baseUrl;

  /// The chat model's own key, instead of `spring.ai.openai.api-key`
  /// (blank: none sent). Default: none.
  String? apiKey;

  /// The chat model's own organization. Default: none.
  String? organizationId;

  /// The chat model's own project. Default: none.
  String? projectId;

  /// The chat model's own timeout. Default: none
  /// (`spring.ai.openai.timeout`).
  Duration? timeout;

  /// The chat model's own headers, instead of
  /// `spring.ai.openai.custom-headers`. Default: none.
  Map<String, String> customHeaders = {};

  /// Whether the chat model's API is Microsoft Foundry's, as
  /// `spring.ai.openai.microsoft-foundry` (either one `true` is enough).
  /// Default: `false`.
  bool microsoftFoundry = false;

  /// Whether the chat model's API is GitHub Models', as
  /// `spring.ai.openai.git-hub-models` (either one `true` is enough).
  /// Default: `false`.
  bool gitHubModels = false;

  /// The chat model's own Microsoft Foundry deployment, sent as its
  /// model, instead of `spring.ai.openai.microsoft-deployment-name`.
  /// Default: none.
  String? microsoftDeploymentName;

  /// The chat model's own Microsoft Foundry API version, instead of
  /// `spring.ai.openai.microsoft-foundry-service-version`. Default: none.
  String? microsoftFoundryServiceVersion;

  /// The model, such as `gpt-6.1-terra`. Required: no default model.
  String? model;

  /// The most tokens of an answer, sent as `max_tokens` (deprecated by
  /// OpenAI and refused by its reasoning models). Default: none.
  int? maxTokens;

  /// The most tokens of an answer, reasoning included, sent as
  /// `max_completion_tokens`; when set, `max-tokens` is not sent (the
  /// Responses API's is `spring.ai.openai.responses.max-output-tokens`).
  /// Default: none.
  int? maxCompletionTokens;

  /// How random the answer is, 0 to 2. Some reasoning models refuse any
  /// value but the default. Default: none (the model's).
  double? temperature;

  /// Nucleus sampling, 0 to 1. Default: none (the model's).
  double? topP;

  /// How much a token repeated often is penalized, -2 to 2. Default: none
  /// (0).
  double? frequencyPenalty;

  /// How much a token that appeared at all is penalized, -2 to 2.
  /// Default: none (0).
  double? presencePenalty;

  /// Texts that end the answer (up to 4). Default: none.
  List<String>? stop;

  /// The seed of a sampling meant to be repeatable (a best effort).
  /// Default: none.
  int? seed;

  /// How much more or less likely each token (by its id) is, -100 to 100.
  /// Default: none.
  Map<String, int>? logitBias;

  /// Whether the answer's tokens come with their log probabilities, in
  /// each generation's metadata (`logprobs`). Default: none (no).
  bool? logprobs;

  /// How many of the likeliest tokens at each position come with their
  /// log probabilities, 0 to 20. Default: none.
  int? topLogprobs;

  /// How many answers to give, each billed. Default: none (1).
  int? n;

  /// What the answer is made of: `text`, and `audio` for an audio model
  /// (`gpt-audio-1.5`), which then needs `output-audio`. Default: none
  /// (text).
  List<String>? outputModalities;

  /// The voice (`alloy`, `marin`, ...) and format (`wav`, `mp3`, `flac`,
  /// `opus`, `pcm16`, `aac`) of an audio model's spoken answer. Default:
  /// none.
  OpenAiAudioParameters? outputAudio;

  /// The format of the answer (`type: json_object`, or `json_schema` with
  /// its `json-schema`), unless a prompt asks for its own. Default: none
  /// (text).
  OpenAiResponseFormat? responseFormat;

  /// What a streamed answer adds: `include-usage` (`false` leaves the
  /// usage out), `include-obfuscation` (`false` drops the padding of the
  /// chunks), `additional-properties`. Default: none (the usage asked
  /// for, nothing else sent).
  OpenAiStreamOptions? streamOptions;

  /// Which tool the model calls: `auto`, `none`, `required`, or the JSON
  /// of a function, such as
  /// `{"type": "function", "function": {"name": "find_book"}}`. Default:
  /// none (`auto` with tools).
  String? toolChoice;

  /// Whether the model may call several tools at once. Default: none
  /// (OpenAI's: yes).
  bool? parallelToolCalls;

  /// How hard a reasoning model thinks: `none`, `minimal`, `low`,
  /// `medium`, `high`, `xhigh` or `max` (the values a model takes vary;
  /// Groq's Qwen takes `none` and `default`). Default: none (the model's).
  String? reasoningEffort;

  /// How long the answer is: `low`, `medium` or `high`. Default: none
  /// (the model's).
  String? verbosity;

  /// Whether an earlier answer's reasoning goes back as the
  /// `reasoning_content` of its message, which DeepSeek's thinking mode
  /// needs and Groq refuses (set `false` for Groq). Default: none (sent,
  /// as in Spring AI, unless `false`).
  bool? replayReasoningContent;

  /// The processing tier: `auto`, `default`, `flex`, `scale`, `priority`
  /// or `fast`. Default: none (`auto`).
  String? serviceTier;

  /// The key that groups requests of one prompt prefix for the cache.
  /// Default: none.
  String? promptCacheKey;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  /// Default: none.
  String? safetyIdentifier;

  /// The end user's id (`user`, which OpenAI replaces with
  /// `safety-identifier` and `prompt-cache-key`). Default: none.
  String? user;

  /// Whether OpenAI keeps the Chat Completions model's answers on its
  /// servers (`store`). Default: none, left to the server (OpenAI keeps
  /// nothing). The Responses model is stateless and always sends `false`.
  bool? store;

  /// Up to 16 key-value pairs kept with a stored answer. Default: none.
  Map<String, String>? metadata;

  /// Properties written into each request body as they are, for a
  /// compatible server's own parameters. Default: none.
  Map<String, Object?> extraBody = {};

  /// The chat model's default options of these properties, of
  /// [defaultModel] (`spring.ai.openai.model`) when they name no model,
  /// of [deploymentName] (Microsoft Foundry's) over both.
  OpenAiChatOptions toOptions([String? defaultModel, String? deploymentName]) =>
      OpenAiChatOptions(
        model: deploymentName ?? model ?? defaultModel,
        maxTokens: maxTokens,
        maxCompletionTokens: maxCompletionTokens,
        temperature: temperature,
        topP: topP,
        frequencyPenalty: frequencyPenalty,
        presencePenalty: presencePenalty,
        stopSequences: stop,
        seed: seed,
        logitBias: logitBias,
        logprobs: logprobs,
        topLogprobs: topLogprobs,
        n: n,
        outputModalities: outputModalities,
        outputAudio: outputAudio,
        responseFormat: responseFormat,
        streamOptions: streamOptions,
        toolChoice: toolChoice,
        parallelToolCalls: parallelToolCalls,
        reasoningEffort: reasoningEffort,
        verbosity: verbosity,
        replayReasoningContent: replayReasoningContent,
        serviceTier: serviceTier,
        promptCacheKey: promptCacheKey,
        safetyIdentifier: safetyIdentifier,
        user: user,
        store: store,
        metadata: metadata,
        extraBody: extraBody,
      );
}

/// The API of OpenAI's chat model.
///
/// Spring AI (Java): `OpenAiChatProperties.Api`.
enum OpenAiChatApi {
  /// Chat Completions (`POST /chat/completions`): OpenAI's and every
  /// compatible server's. Some of OpenAI's models answer here but call no
  /// tools (see [responses]).
  chatCompletions,

  /// The Responses API (`POST /responses`): the one where `gpt-6-astra`,
  /// `gpt-6.1-sol`, `gpt-6.1-terra`, `gpt-6.2-astra` and `gpt-6.2-sol`
  /// call tools.
  responses;

  /// Whether the property's [value] names this API (as the binder reads
  /// it: `chat-completions`, `CHAT_COMPLETIONS`, `chatCompletions`).
  bool matches(String? value) =>
      value != null &&
      value.replaceAll(RegExp('[-_]'), '').toLowerCase() == name.toLowerCase();
}
