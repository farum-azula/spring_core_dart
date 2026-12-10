import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /v1/moderations`: the verdict on [input].
///
/// Spring AI (Java): `MistralAiModerationApi.MistralAiModerationRequest`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class MistralAiModerationRequest {
  /// The request of [input] for [model].
  const MistralAiModerationRequest({required this.input, required this.model});

  /// The text.
  final String input;

  /// The model, such as `mistral-moderation-latest`.
  final String model;
}

/// The answer of `POST /v1/moderations`: a verdict per text.
///
/// Spring AI (Java): `MistralAiModerationApi.MistralAiModerationResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralAiModerationResponse {
  /// The answer of [results].
  const MistralAiModerationResponse({
    this.id = '',
    this.model = '',
    this.results,
  });

  /// The request's id.
  final String id;

  /// The model that answered.
  final String model;

  /// The verdicts; `null` when the answer has no `results`, which the
  /// moderation model refuses.
  final List<MistralAiModerationResult>? results;
}

/// The verdict on one text: each category, flagged or not, and its score,
/// by the names of the moderation model (`sexual`,
/// `hate_and_discrimination`, `violence_and_threats`, `dangerous`,
/// `criminal` or the older `dangerous_and_criminal_content`, `selfharm`,
/// `health`, `financial`, `law`, `pii`, `jailbreaking`).
///
/// Spring AI (Java): `MistralAiModerationApi.MistralAiModerationResult`
/// (`Categories`, `CategoryScores`).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralAiModerationResult {
  /// The verdict.
  const MistralAiModerationResult({
    this.categories = const {},
    this.categoryScores = const {},
  });

  /// Each category, flagged or not.
  final Map<String, bool> categories;

  /// Each category's score, 0 to 1.
  final Map<String, double> categoryScores;

  /// Whether a category is flagged: Mistral AI sends no verdict of its
  /// own.
  bool get flagged => categories.values.any((flag) => flag);
}
