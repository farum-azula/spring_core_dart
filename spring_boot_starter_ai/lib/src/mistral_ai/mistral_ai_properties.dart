import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_mapping.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_messages.dart';

/// The `spring.ai.mistralai.*` properties: where Mistral AI's API is, the
/// key, and the chat model's settings (with a connection of its own when
/// set).
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       chat: mistral
///     mistralai:
///       api-key: ${MISTRAL_API_KEY}
///       chat:
///         model: mistral-medium-3-5
///         reasoning-effort: high
/// ```
///
/// Spring AI (Java): `MistralAiCommonProperties` and
/// `MistralAiChatProperties` (`spring.ai.mistralai.chat.*`, without the
/// `.options` segment of 1.x).
@ConfigurationProperties('spring.ai.mistralai')
class MistralAiProperties {
  /// Where the API is: the path `/v1/chat/completions` is added to it.
  /// Default: `https://api.mistral.ai` (`https://api.eu.mistral.ai` and
  /// `https://api.us.mistral.ai` keep the data in a region).
  String baseUrl = 'https://api.mistral.ai';

  /// The API key, sent as `Authorization: Bearer`. Default: none.
  String? apiKey;

  /// The chat model's settings.
  MistralAiChatProperties chat = MistralAiChatProperties();
}

/// The `spring.ai.mistralai.chat.*` properties.
class MistralAiChatProperties {
  /// The chat model's own base URL. Default: `spring.ai.mistralai.base-url`.
  String? baseUrl;

  /// The chat model's own key. Default: `spring.ai.mistralai.api-key`.
  String? apiKey;

  /// The model, such as `mistral-medium-3-5`. Required: no default model.
  String? model;

  /// How random the answer is. Default: none (the model's).
  double? temperature;

  /// Nucleus sampling. Default: none (the model's).
  double? topP;

  /// The most tokens of an answer. Default: none.
  int? maxTokens;

  /// Whether a safety prompt goes before the conversation. Default: none
  /// (Mistral's: no).
  bool? safePrompt;

  /// The seed of the sampling. Default: none.
  int? randomSeed;

  /// The format of the answers. Default: none (text).
  MistralAiResponseFormatProperties responseFormat =
      MistralAiResponseFormatProperties();

  /// Texts that end the answer. Default: none.
  List<String>? stop;

  /// How much a token repeated often is penalized. Default: none.
  double? frequencyPenalty;

  /// How much a token that appeared at all is penalized. Default: none.
  double? presencePenalty;

  /// How many answers. Default: none (one).
  int? n;

  /// Tools of the application's own, which it runs itself; sent only
  /// without tool callbacks. Default: none.
  List<MistralAiToolProperties> tools = [];

  /// How the model picks tools: `auto`, `none`, `any` or `required`.
  /// Default: none (`auto`).
  MistralAiToolChoice? toolChoice;

  /// How hard a reasoning model thinks: `none`, `minimal`, `low`,
  /// `medium`, `high`, `xhigh` or `max`. Default: none (the model's).
  String? reasoningEffort;

  /// The chat model's default options of these properties.
  MistralAiChatOptions toOptions() => MistralAiChatOptions(
    model: model,
    maxTokens: maxTokens,
    temperature: temperature,
    topP: topP,
    stopSequences: stop,
    frequencyPenalty: frequencyPenalty,
    presencePenalty: presencePenalty,
    safePrompt: safePrompt,
    randomSeed: randomSeed,
    responseFormat: responseFormat.toFormat(),
    n: n,
    tools: tools.isEmpty ? null : [for (final tool in tools) tool.toTool()],
    toolChoice: toolChoice,
    reasoningEffort: reasoningEffort,
  );
}

/// The `spring.ai.mistralai.chat.tools[*]` properties: a tool of the
/// application's own.
///
/// ```yaml
/// spring:
///   ai:
///     mistralai:
///       chat:
///         tools:
///           - function:
///               name: findBooks
///               description: Finds books
///               json-schema: '{"type":"object"}'
/// ```
///
/// Spring AI (Java): `MistralAiApi.FunctionTool`, bound from
/// `spring.ai.mistralai.chat.tools`.
class MistralAiToolProperties {
  /// The kind of tool: `function`. Default: `function`.
  String type = 'function';

  /// The function.
  MistralAiFunctionProperties function = MistralAiFunctionProperties();

  /// The tool of these properties.
  MistralAiTool toTool() => MistralAiTool(
    type: type,
    function: MistralAiFunction(
      name:
          function.name ??
          (throw StateError(
            'A tool of spring.ai.mistralai.chat.tools has no function.name',
          )),
      description: function.description ?? '',
      parameters: switch (function.jsonSchema) {
        final text? => (jsonDecode(text) as Map).cast<String, Object?>(),
        null => const {'type': 'object', 'properties': <String, Object?>{}},
      },
    ),
  );
}

/// The `spring.ai.mistralai.chat.tools[*].function.*` properties.
///
/// Spring AI (Java): `MistralAiApi.FunctionTool.Function`.
class MistralAiFunctionProperties {
  /// The tool's name. Required.
  String? name;

  /// What it does. Default: none.
  String? description;

  /// The JSON Schema of the arguments, as JSON text. Default: none (an
  /// object without properties).
  String? jsonSchema;
}

/// The `spring.ai.mistralai.chat.response-format.*` properties.
class MistralAiResponseFormatProperties {
  /// `text`, `json_object` or `json_schema`. Default: none (text).
  String? type;

  /// The JSON Schema (as JSON text) of `json_schema`, sent strict.
  /// Default: none.
  String? schema;

  /// The format of these properties, or `null` for none.
  MistralAiResponseFormat? toFormat() {
    final kind = type;
    if (schema case final text? when kind == null || kind == 'json_schema') {
      return MistralAiResponseFormat.jsonSchema(
        MistralAiJsonSchema(
          name: mistralAiOutputSchemaName,
          schema: (jsonDecode(text) as Map).cast<String, Object?>(),
          strict: true,
        ),
      );
    }
    if (kind == 'json_schema') {
      throw StateError(
        'spring.ai.mistralai.chat.response-format.type is json_schema '
        'without a response-format.schema',
      );
    }
    return kind == null ? null : MistralAiResponseFormat(type: kind);
  }
}
