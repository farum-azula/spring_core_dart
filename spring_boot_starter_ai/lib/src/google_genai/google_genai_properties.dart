import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_interactions.dart';

/// The `spring.ai.google.genai.*` properties: where the Gemini API is, the
/// key, and the chat model's settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       chat: google-genai
///     google:
///       genai:
///         api-key: ${GEMINI_API_KEY}
///         chat:
///           model: gemini-3.8-flash
///           thinking-level: low
/// ```
///
/// Only the Gemini API with an API key: Vertex AI (Spring AI's
/// `project-id`, `location` and `credentials-uri`) is not possible yet.
///
/// Spring AI (Java): `GoogleGenAiConnectionProperties` and
/// `GoogleGenAiChatProperties` (`spring.ai.google.genai.chat.*`, without
/// the `.options` segment of 1.x).
@ConfigurationProperties('spring.ai.google.genai')
class GoogleGenAiProperties {
  /// Where the Gemini API is, with its version: the path `/interactions`
  /// is added to it (`https://generativelanguage.googleapis.com/v1beta`
  /// for the preview version). Default:
  /// `https://generativelanguage.googleapis.com/v1`, where the
  /// Interactions API is generally available.
  String baseUrl = 'https://generativelanguage.googleapis.com/v1';

  /// The API key, sent as `x-goog-api-key`. Default: none.
  String? apiKey;

  /// The chat model's settings.
  GoogleGenAiChatProperties chat = GoogleGenAiChatProperties();
}

/// The `spring.ai.google.genai.chat.*` properties.
///
/// Spring AI's `candidate-count`, `thinking-budget`,
/// `cached-content-name`, `use-cached-content`, `auto-cache-threshold`,
/// `auto-cache-ttl`, `include-server-side-tool-invocations` and
/// `enable-cached-content` have no counterpart on the Interactions API
/// (see `GoogleGenAiChatOptions`) and are not here.
class GoogleGenAiChatProperties {
  /// The model, such as `gemini-3.8-flash`. Required: no default model.
  String? model;

  /// The most tokens of an answer, thoughts included. Default: none (the
  /// API's).
  int? maxOutputTokens;

  /// Texts that end the answer. Default: none.
  List<String> stopSequences = [];

  /// How random the sampling is. Not sent (a warning is logged once):
  /// Gemini 4 and 3.6+ ignore it and `v1` has none. Default: none.
  double? temperature;

  /// The cumulative probability of the tokens sampled from. Not sent (a
  /// warning is logged once), as `temperature`. Default: none.
  double? topP;

  /// How many of the likeliest tokens are sampled from. Not sent (a
  /// warning is logged once): the Interactions API has none. Default:
  /// none.
  int? topK;

  /// The penalty of a token by how often it is in the answer. Not sent
  /// (a warning is logged once): the Interactions API has none. Default:
  /// none.
  double? frequencyPenalty;

  /// The penalty of a token already in the answer. Not sent (a warning
  /// is logged once): the Interactions API has none. Default: none.
  double? presencePenalty;

  /// The JSON Schema of the answers, as JSON text, sent as
  /// `response_format` with the media type `application/json`. Default:
  /// none.
  String? responseSchema;

  /// How hard the model thinks: `minimal`, `low`, `medium`, `high` or
  /// `xhigh` (the levels a model takes vary). Default: none (the model's).
  GoogleGenAiThinkingLevel? thinkingLevel;

  /// Whether answers hold the summaries of the model's thoughts. Default:
  /// none (the API's: no summaries).
  bool? includeThoughts;

  /// The media type of the answers' text: `application/json` or
  /// `text/plain`. Default: none (text).
  String? responseMimeType;

  /// The service tier: `standard`, `priority` or `flex`. Default: none
  /// (`standard`).
  GoogleGenAiServiceTier? serviceTier;

  /// Whether Google keeps the requests and the answers on its servers
  /// (`store`, which the API defaults to `true`). Default: `false`:
  /// nothing is kept unless asked.
  bool store = false;

  /// How the model picks tools.
  GoogleGenAiToolChoiceProperties toolChoice =
      GoogleGenAiToolChoiceProperties();

  /// Whether the model may search Google to ground its answers (the
  /// built-in tool `google_search`). Default: none (no search).
  bool? googleSearchRetrieval;

  /// What the safety filters block, each a `category` and a `threshold`
  /// (and a `method`). Default: none (Google's filters).
  List<GoogleGenAiSafetySettingProperties> safetySettings = [];

  /// The labels billing reports are split by. Default: none.
  Map<String, String> labels = {};

  /// Whether the usage's native usage holds Google's counts (by
  /// modality, of the grounding tools) and the cached tokens are told.
  /// Default: none (yes, as Spring AI).
  bool? includeExtendedUsageMetadata;

  /// The chat model's default options of these properties; a
  /// [StateError] for a safety setting without a category or a
  /// threshold, a [FormatException] for a response schema that is no
  /// JSON object.
  GoogleGenAiChatOptions toOptions() => GoogleGenAiChatOptions(
    model: model,
    maxTokens: maxOutputTokens,
    stopSequences: stopSequences.isEmpty ? null : stopSequences,
    temperature: temperature,
    topP: topP,
    topK: topK,
    frequencyPenalty: frequencyPenalty,
    presencePenalty: presencePenalty,
    outputSchema: switch (responseSchema) {
      final schema? when schema.trim().isNotEmpty => _schema(schema),
      _ => null,
    },
    thinkingLevel: thinkingLevel,
    includeThoughts: includeThoughts,
    responseMimeType: responseMimeType,
    serviceTier: serviceTier,
    store: store,
    toolChoice: switch (toolChoice.mode) {
      final mode? => GoogleGenAiToolChoice(
        mode,
        allowedFunctionNames: toolChoice.allowedFunctionNames.isEmpty
            ? null
            : toolChoice.allowedFunctionNames,
      ),
      null => null,
    },
    googleSearchRetrieval: googleSearchRetrieval,
    safetySettings: safetySettings.isEmpty
        ? null
        : [
            for (final (index, setting) in safetySettings.indexed)
              setting.toSetting(index),
          ],
    labels: labels.isEmpty ? null : labels,
    includeExtendedUsageMetadata: includeExtendedUsageMetadata,
  );

  static Map<String, Object?> _schema(String text) => switch (jsonDecode(
    text,
  )) {
    final Map<String, Object?> schema => schema,
    _ => throw FormatException(
      'spring.ai.google.genai.chat.response-schema is no JSON object',
      text,
    ),
  };
}

/// One `spring.ai.google.genai.chat.safety-settings[*]` entry. Spring AI's
/// names are taken too: `HARM_CATEGORY_HARASSMENT` is `harassment`,
/// `BLOCK_NONE` is `off` (the Interactions API's closest threshold) and
/// `HARM_BLOCK_METHOD_SEVERITY` is `severity`.
///
/// Spring AI (Java): `GoogleGenAiSafetySetting` (`category`, `threshold`,
/// `method`).
class GoogleGenAiSafetySettingProperties {
  /// `hate_speech`, `dangerous_content`, `harassment`,
  /// `sexually_explicit` or `jailbreak`. Required.
  String? category;

  /// `block_low_and_above`, `block_medium_and_above`, `block_only_high`
  /// or `off`. Required.
  String? threshold;

  /// `severity` or `probability`. Default: none (`probability`).
  String? method;

  /// The setting of these properties, the [index]-th of the list.
  GoogleGenAiSafetySetting toSetting(int index) {
    final category = _name(this.category, 'harm_category_');
    final threshold = _name(this.threshold, 'harm_block_threshold_');
    if (category == null || threshold == null) {
      throw StateError(
        'spring.ai.google.genai.chat.safety-settings[$index] needs a '
        'category and a threshold',
      );
    }
    return GoogleGenAiSafetySetting(
      category: category,
      threshold: threshold == 'block_none' ? 'off' : threshold,
      method: _name(method, 'harm_block_method_'),
    );
  }

  static String? _name(String? value, String springPrefix) {
    final name = value?.trim().toLowerCase().replaceAll('-', '_');
    if (name == null || name.isEmpty) {
      return null;
    }
    return name.startsWith(springPrefix)
        ? name.substring(springPrefix.length)
        : name;
  }
}

/// The `spring.ai.google.genai.chat.tool-choice.*` properties.
class GoogleGenAiToolChoiceProperties {
  /// `auto`, `any`, `none` or `validated`. Default: none (`auto`).
  GoogleGenAiToolChoiceMode? mode;

  /// The only tools the model may call, read in the modes `any` and
  /// `validated`. Default: none (every tool).
  List<String> allowedFunctionNames = [];
}
