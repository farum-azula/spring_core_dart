import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /moderations`: the verdict on [input].
///
/// Spring AI (Java): the OpenAI SDK's `ModerationCreateParams`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiModerationRequest {
  /// The request of [input] for [model].
  const OpenAiModerationRequest({required this.input, this.model});

  /// The text.
  final String input;

  /// The model, such as `omni-moderation-latest`.
  final String? model;
}

/// The answer of `POST /moderations`: a verdict per input.
///
/// Spring AI (Java): the OpenAI SDK's `ModerationCreateResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiModerationResponse {
  /// The answer of [results].
  const OpenAiModerationResponse({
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
  final List<OpenAiModeration>? results;
}

/// The verdict on one input.
///
/// Spring AI (Java): the OpenAI SDK's `Moderation`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiModeration {
  /// The verdict.
  const OpenAiModeration({
    this.flagged = false,
    this.categories = const OpenAiModerationCategories(),
    this.categoryScores = const OpenAiModerationCategoryScores(),
  });

  /// Whether the input breaks a rule.
  final bool flagged;

  /// The categories flagged.
  final OpenAiModerationCategories categories;

  /// Each category's score.
  final OpenAiModerationCategoryScores categoryScores;
}

/// The categories of a verdict, flagged or not.
///
/// Spring AI (Java): the OpenAI SDK's `Moderation.Categories`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiModerationCategories {
  /// The categories.
  const OpenAiModerationCategories({
    this.harassment,
    this.harassmentThreatening,
    this.hate,
    this.hateThreatening,
    this.illicit,
    this.illicitViolent,
    this.selfHarm,
    this.selfHarmInstructions,
    this.selfHarmIntent,
    this.sexual,
    this.sexualMinors,
    this.violence,
    this.violenceGraphic,
  });

  /// Harassment.
  final bool? harassment;

  /// Threatening harassment.
  @JsonProperty('harassment/threatening')
  final bool? harassmentThreatening;

  /// Hate.
  final bool? hate;

  /// Threatening hate.
  @JsonProperty('hate/threatening')
  final bool? hateThreatening;

  /// Advice for wrongdoing.
  final bool? illicit;

  /// Advice for violent wrongdoing.
  @JsonProperty('illicit/violent')
  final bool? illicitViolent;

  /// Self-harm.
  @JsonProperty('self-harm')
  final bool? selfHarm;

  /// Instructions for self-harm.
  @JsonProperty('self-harm/instructions')
  final bool? selfHarmInstructions;

  /// The intent of self-harm.
  @JsonProperty('self-harm/intent')
  final bool? selfHarmIntent;

  /// Sexual content.
  final bool? sexual;

  /// Sexual content with minors.
  @JsonProperty('sexual/minors')
  final bool? sexualMinors;

  /// Violence.
  final bool? violence;

  /// Graphic violence.
  @JsonProperty('violence/graphic')
  final bool? violenceGraphic;
}

/// The scores of a verdict's categories, 0 to 1.
///
/// Spring AI (Java): the OpenAI SDK's `Moderation.CategoryScores`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiModerationCategoryScores {
  /// The scores.
  const OpenAiModerationCategoryScores({
    this.harassment,
    this.harassmentThreatening,
    this.hate,
    this.hateThreatening,
    this.illicit,
    this.illicitViolent,
    this.selfHarm,
    this.selfHarmInstructions,
    this.selfHarmIntent,
    this.sexual,
    this.sexualMinors,
    this.violence,
    this.violenceGraphic,
  });

  /// Harassment.
  final double? harassment;

  /// Threatening harassment.
  @JsonProperty('harassment/threatening')
  final double? harassmentThreatening;

  /// Hate.
  final double? hate;

  /// Threatening hate.
  @JsonProperty('hate/threatening')
  final double? hateThreatening;

  /// Advice for wrongdoing.
  final double? illicit;

  /// Advice for violent wrongdoing.
  @JsonProperty('illicit/violent')
  final double? illicitViolent;

  /// Self-harm.
  @JsonProperty('self-harm')
  final double? selfHarm;

  /// Instructions for self-harm.
  @JsonProperty('self-harm/instructions')
  final double? selfHarmInstructions;

  /// The intent of self-harm.
  @JsonProperty('self-harm/intent')
  final double? selfHarmIntent;

  /// Sexual content.
  final double? sexual;

  /// Sexual content with minors.
  @JsonProperty('sexual/minors')
  final double? sexualMinors;

  /// Violence.
  final double? violence;

  /// Graphic violence.
  @JsonProperty('violence/graphic')
  final double? violenceGraphic;
}
