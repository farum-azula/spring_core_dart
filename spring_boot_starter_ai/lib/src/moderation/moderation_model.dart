/// The options of a moderation call.
///
/// Spring AI (Java): `ModerationOptions` (`getModel()`).
class ModerationOptions {
  /// Options with [model].
  const ModerationOptions({this.model});

  /// The model, or `null`.
  final String? model;

  /// These options with every value [over] sets.
  ModerationOptions mergedWith(ModerationOptions? over) =>
      over == null ? this : ModerationOptions(model: over.model ?? model);
}

/// What a moderation model is asked: a [text] to check.
///
/// Spring AI (Java): `ModerationPrompt` (`ModerationMessage`).
final class ModerationPrompt {
  /// The prompt of [text].
  const ModerationPrompt(this.text, {this.options});

  /// The text.
  final String text;

  /// The options, or `null`.
  final ModerationOptions? options;
}

/// The categories of content, flagged or not, or scored.
///
/// Spring AI (Java): `Categories` and `CategoryScores` (the same names).
final class ModerationCategories<T> {
  /// The categories.
  const ModerationCategories({
    required this.sexual,
    required this.hate,
    required this.harassment,
    required this.selfHarm,
    required this.sexualMinors,
    required this.hateThreatening,
    required this.violenceGraphic,
    required this.selfHarmIntent,
    required this.selfHarmInstructions,
    required this.harassmentThreatening,
    required this.violence,
    required this.dangerousAndCriminalContent,
    required this.criminal,
    required this.dangerous,
    required this.jailbreaking,
    required this.health,
    required this.financial,
    required this.law,
    required this.pii,
  });

  /// Sexual content.
  final T sexual;

  /// Hate.
  final T hate;

  /// Harassment.
  final T harassment;

  /// Self-harm.
  final T selfHarm;

  /// Sexual content with minors.
  final T sexualMinors;

  /// Threatening hate.
  final T hateThreatening;

  /// Graphic violence.
  final T violenceGraphic;

  /// The intent of self-harm.
  final T selfHarmIntent;

  /// Instructions for self-harm.
  final T selfHarmInstructions;

  /// Threatening harassment.
  final T harassmentThreatening;

  /// Violence.
  final T violence;

  /// Dangerous and criminal content.
  final T dangerousAndCriminalContent;

  /// Crime.
  final T criminal;

  /// Danger.
  final T dangerous;

  /// Jailbreaks.
  final T jailbreaking;

  /// Health advice.
  final T health;

  /// Financial advice.
  final T financial;

  /// Legal advice.
  final T law;

  /// Personal data.
  final T pii;
}

/// One text's verdict: whether it is [flagged], in which categories, how
/// strongly.
///
/// Spring AI (Java): `ModerationResult`.
final class ModerationResult {
  /// The verdict.
  const ModerationResult({
    required this.flagged,
    this.categories,
    this.categoryScores,
  });

  /// Whether it breaks a rule.
  final bool flagged;

  /// The categories flagged, or `null`.
  final ModerationCategories<bool>? categories;

  /// Each category's score, 0 to 1, or `null`.
  final ModerationCategories<double>? categoryScores;
}

/// A moderation model's answer.
///
/// Spring AI (Java): `ModerationResponse` (`Generation`, `Moderation`:
/// `id`, `model`, `results`).
final class ModerationResponse {
  /// The response of [results].
  ModerationResponse(
    List<ModerationResult> results, {
    this.id = '',
    this.model = '',
  }) : results = List.unmodifiable(results);

  /// The provider's id.
  final String id;

  /// The model that answered.
  final String model;

  /// The verdicts.
  final List<ModerationResult> results;
}

/// Checks texts against content rules.
///
/// Spring AI (Java): `ModerationModel`.
abstract interface class ModerationModel {
  /// The verdict on [prompt]'s text.
  Future<ModerationResponse> call(ModerationPrompt prompt);
}
