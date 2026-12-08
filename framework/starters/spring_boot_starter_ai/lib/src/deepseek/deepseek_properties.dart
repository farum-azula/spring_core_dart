import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_chat_options.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';

/// The `spring.ai.deepseek.*` properties: where DeepSeek's API is, the
/// key, and the chat model's settings (with a connection of its own when
/// set).
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       chat: deepseek
///     deepseek:
///       api-key: ${DEEPSEEK_API_KEY}
///       chat:
///         model: deepseek-flash
///         reasoning-effort: max
/// ```
///
/// Spring AI (Java): `DeepSeekConnectionProperties` and
/// `DeepSeekChatProperties` (`spring.ai.deepseek.chat.*`, without the
/// `.options` segment of 1.x, and without `enabled`, which Spring AI 2.1
/// reads nowhere).
@ConfigurationProperties('spring.ai.deepseek')
class DeepSeekProperties {
  /// Where the API is: the paths `chat.completions-path` and
  /// `chat.beta-prefix-path` (`/chat/completions`,
  /// `/beta/chat/completions`) are added to it. Default:
  /// `https://api.deepseek.com`.
  String baseUrl = 'https://api.deepseek.com';

  /// The API key, sent as `Authorization: Bearer`. Default: none.
  String? apiKey;

  /// The chat model's settings.
  DeepSeekChatProperties chat = DeepSeekChatProperties();
}

/// The `spring.ai.deepseek.chat.*` properties.
class DeepSeekChatProperties {
  /// The path of the chat completions of DeepSeek's API.
  ///
  /// Spring AI (Java): `DeepSeekChatProperties.DEFAULT_COMPLETIONS_PATH`.
  static const defaultCompletionsPath = '/chat/completions';

  /// The path before it of a chat prefix completion.
  ///
  /// Spring AI (Java): `DeepSeekChatProperties.DEFAULT_BETA_PREFIX_PATH`.
  static const defaultBetaPrefixPath = '/beta';

  /// The chat model's own base URL. Default: `spring.ai.deepseek.base-url`.
  String? baseUrl;

  /// The chat model's own key. Default: `spring.ai.deepseek.api-key`.
  String? apiKey;

  /// The path of the chat completions, after the base URL. Default:
  /// `/chat/completions`.
  String completionsPath = DeepSeekChatProperties.defaultCompletionsPath;

  /// The path a chat prefix completion (DeepSeek's beta) puts before
  /// [completionsPath]. Default: `/beta`.
  String betaPrefixPath = DeepSeekChatProperties.defaultBetaPrefixPath;

  /// The model, such as `deepseek-flash`. Required: no default model.
  String? model;

  /// The most tokens of an answer. Default: none (DeepSeek's, by mode).
  int? maxTokens;

  /// How random the answer is (no effect in thinking mode). Default: none.
  double? temperature;

  /// Nucleus sampling. Default: none.
  double? topP;

  /// Not sent: DeepSeek ignores it (a warning is logged once). Default:
  /// none.
  double? frequencyPenalty;

  /// Not sent: DeepSeek ignores it (a warning is logged once). Default:
  /// none.
  double? presencePenalty;

  /// Texts that end the answer. Default: none.
  List<String>? stop;

  /// Whether the answers come with the log probabilities of their tokens.
  /// Default: none (no).
  bool? logprobs;

  /// How many of the most likely tokens come with each token's log
  /// probability, 0 to 20. Default: none.
  int? topLogprobs;

  /// The format of the answers.
  DeepSeekResponseFormatProperties responseFormat =
      DeepSeekResponseFormatProperties();

  /// Thinking.
  DeepSeekThinkingProperties thinking = DeepSeekThinkingProperties();

  /// How hard the model thinks: `none`, `low`, `high` or `max`. Default:
  /// none (DeepSeek's, `high`).
  String? reasoningEffort;

  /// How the model picks tools: `auto`, `none` or `required` (one function
  /// by its name is chosen in code, `DeepSeekToolChoice.function`). Sent
  /// only with tools. Default: none (DeepSeek's: `auto` with tools).
  String? toolChoice;

  /// The chat model's default options of these properties.
  DeepSeekChatOptions toOptions() => DeepSeekChatOptions(
    model: model,
    maxTokens: maxTokens,
    temperature: temperature,
    topP: topP,
    frequencyPenalty: frequencyPenalty,
    presencePenalty: presencePenalty,
    stopSequences: stop,
    logprobs: logprobs,
    topLogprobs: topLogprobs,
    responseFormat: switch (responseFormat.type) {
      final type? => OpenAiResponseFormat(type: type),
      null => null,
    },
    thinking: switch (thinking.type) {
      final type? => DeepSeekThinking(type),
      null => null,
    },
    reasoningEffort: reasoningEffort,
    toolChoice: DeepSeekToolChoice.parse(toolChoice),
  );
}

/// The `spring.ai.deepseek.chat.response-format.*` properties.
class DeepSeekResponseFormatProperties {
  /// `text` or `json_object`. Default: none (text).
  String? type;
}

/// The `spring.ai.deepseek.chat.thinking.*` properties.
class DeepSeekThinkingProperties {
  /// `enabled` or `disabled`. Default: none (DeepSeek's: enabled, unless
  /// `reasoning-effort` is `none`).
  String? type;
}
