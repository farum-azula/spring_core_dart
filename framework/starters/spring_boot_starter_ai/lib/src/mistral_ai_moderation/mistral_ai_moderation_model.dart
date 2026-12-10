import 'package:spring_boot_dart/spring_boot_dart.dart' show RetryTemplate;
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_messages.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/moderation/moderation_model.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The moderation model on Mistral AI's `/v1/moderations`
/// ([MistralAiModerationApi]): the verdict on the prompt's text, in
/// Mistral AI's categories (OpenAI's own ones are `false` and 0). A text
/// is flagged when a category is: Mistral AI sends no verdict of its own.
///
/// A successful answer without `results` (an error in its place among
/// them) is a `NonTransientAiException` that names the call, the status,
/// the content type and the size, never the body: no verdict is no
/// verdict of "not flagged".
///
/// A call is tried again by [retryTemplate]. There is no observation:
/// Spring AI has none for moderation.
///
/// Spring AI (Java): `MistralAiModerationModel` (which leaves out the
/// older models' `dangerous_and_criminal_content`; here it is
/// `dangerousAndCriminalContent`).
final class MistralAiModerationModel implements ModerationModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given.
  MistralAiModerationModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate;

  /// The model of Spring AI's defaults, Mistral AI's only moderation
  /// model.
  static const defaultModel = 'mistral-moderation-latest';

  final MistralAiModerationApi _api;

  /// The options a prompt's own options are merged over.
  final MistralAiModerationOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  @override
  Future<ModerationResponse> call(ModerationPrompt prompt) async {
    if (prompt.text.isEmpty) {
      throw ArgumentError.value(prompt.text, 'prompt', 'has no text');
    }
    final options = defaultOptions.mergedWith(prompt.options);
    final body = MistralAiModerationRequest(
      input: prompt.text,
      model: switch (options.model) {
        final model? when model.isNotEmpty => model,
        _ => defaultModel,
      },
    );
    final (response, results) = await RetryUtils.execute(
      retryTemplate,
      () async {
        final answer = SuccessfulAnswer(
          'The Mistral AI moderation',
          await _api.moderate(body),
        );
        final response = answer.body;
        return (
          response,
          response.results ?? (throw answer.lacking('results')),
        );
      },
    );
    return ModerationResponse(
      [for (final result in results) _result(result)],
      id: response.id,
      model: response.model,
    );
  }

  static ModerationResult _result(MistralAiModerationResult result) {
    final flags = result.categories;
    final scores = result.categoryScores;
    return ModerationResult(
      flagged: result.flagged,
      categories: _categories(flags, false),
      categoryScores: _categories<double>(scores, 0),
    );
  }

  static ModerationCategories<T> _categories<T>(Map<String, T> of, T none) {
    T at(String name) => of[name] ?? none;
    return ModerationCategories(
      sexual: at('sexual'),
      hate: at('hate_and_discrimination'),
      harassment: none,
      selfHarm: at('selfharm'),
      sexualMinors: none,
      hateThreatening: none,
      violenceGraphic: none,
      selfHarmIntent: none,
      selfHarmInstructions: none,
      harassmentThreatening: none,
      violence: at('violence_and_threats'),
      dangerousAndCriminalContent: at('dangerous_and_criminal_content'),
      criminal: at('criminal'),
      dangerous: at('dangerous'),
      jailbreaking: at('jailbreaking'),
      health: at('health'),
      financial: at('financial'),
      law: at('law'),
      pii: at('pii'),
    );
  }
}

/// The options of Mistral AI's moderation model: the model.
///
/// Spring AI (Java): `MistralAiModerationOptions` (its connection
/// settings are `spring.ai.mistralai.moderation.*` here, not options).
class MistralAiModerationOptions extends ModerationOptions {
  /// Options with [model]; `null` leaves it to the default.
  const MistralAiModerationOptions({super.model});

  @override
  MistralAiModerationOptions mergedWith(ModerationOptions? over) => over == null
      ? this
      : MistralAiModerationOptions(model: over.model ?? model);
}
