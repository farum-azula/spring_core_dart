import 'package:spring_boot_dart/spring_boot_dart.dart' show RetryTemplate;
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/moderation/moderation_model.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_api.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The moderation model on OpenAI's `/moderations`
/// ([OpenAiModerationApi]), and on every server compatible with it: the
/// verdict on the prompt's text, in OpenAI's eleven categories (those of
/// Mistral's are `false` and 0; `illicit` and `illicit/violent` have no
/// place in Spring AI's categories and are left out, as there).
///
/// A successful answer without `results` (an error in its place among
/// them) is a `NonTransientAiException` that names the call, the status,
/// the content type and the size, never the body: no verdict is no
/// verdict of "not flagged".
///
/// A call is tried again by [retryTemplate]. There is no observation:
/// Spring AI has none for moderation.
///
/// Spring AI (Java): `OpenAiModerationModel` (whose SDK client retries by
/// itself, and refuses an answer without `results`; here the starter's
/// `retryTemplate`).
final class OpenAiModerationModel implements ModerationModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given.
  OpenAiModerationModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate;

  /// The model of Spring AI's defaults: OpenAI's moderation endpoint is
  /// free to use.
  static const defaultModel = 'omni-moderation-latest';

  final OpenAiModerationApi _api;

  /// The options a prompt's own options are merged over.
  final OpenAiModerationOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  @override
  Future<ModerationResponse> call(ModerationPrompt prompt) async {
    final options = defaultOptions.mergedWith(prompt.options);
    final body = OpenAiModerationRequest(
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
          'The OpenAI moderation',
          await _api.moderations(body),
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

  static ModerationResult _result(OpenAiModeration result) {
    final flags = result.categories;
    final scores = result.categoryScores;
    return ModerationResult(
      flagged: result.flagged,
      categories: ModerationCategories(
        sexual: flags.sexual ?? false,
        hate: flags.hate ?? false,
        harassment: flags.harassment ?? false,
        selfHarm: flags.selfHarm ?? false,
        sexualMinors: flags.sexualMinors ?? false,
        hateThreatening: flags.hateThreatening ?? false,
        violenceGraphic: flags.violenceGraphic ?? false,
        selfHarmIntent: flags.selfHarmIntent ?? false,
        selfHarmInstructions: flags.selfHarmInstructions ?? false,
        harassmentThreatening: flags.harassmentThreatening ?? false,
        violence: flags.violence ?? false,
        dangerousAndCriminalContent: false,
        criminal: false,
        dangerous: false,
        jailbreaking: false,
        health: false,
        financial: false,
        law: false,
        pii: false,
      ),
      categoryScores: ModerationCategories(
        sexual: scores.sexual ?? 0,
        hate: scores.hate ?? 0,
        harassment: scores.harassment ?? 0,
        selfHarm: scores.selfHarm ?? 0,
        sexualMinors: scores.sexualMinors ?? 0,
        hateThreatening: scores.hateThreatening ?? 0,
        violenceGraphic: scores.violenceGraphic ?? 0,
        selfHarmIntent: scores.selfHarmIntent ?? 0,
        selfHarmInstructions: scores.selfHarmInstructions ?? 0,
        harassmentThreatening: scores.harassmentThreatening ?? 0,
        violence: scores.violence ?? 0,
        dangerousAndCriminalContent: 0,
        criminal: 0,
        dangerous: 0,
        jailbreaking: 0,
        health: 0,
        financial: 0,
        law: 0,
        pii: 0,
      ),
    );
  }
}

/// The options of OpenAI's moderation model: the model.
///
/// Spring AI (Java): `OpenAiModerationOptions` (its connection settings
/// are `spring.ai.openai.moderation.*` here, not options).
class OpenAiModerationOptions extends ModerationOptions {
  /// Options with [model]; `null` leaves it to the default.
  const OpenAiModerationOptions({super.model});

  @override
  OpenAiModerationOptions mergedWith(ModerationOptions? over) =>
      over == null ? this : OpenAiModerationOptions(model: over.model ?? model);
}
