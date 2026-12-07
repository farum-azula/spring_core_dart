import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /decisions`: the answers to [questions] about
/// [input].
///
/// Spring AI (Java): the OpenAI SDK's `DecisionCreateParams`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiDecisionRequest {
  /// The request of [questions] about [input] for [model].
  const OpenAiDecisionRequest({
    required this.model,
    required this.input,
    required this.questions,
    this.safetyIdentifier,
    this.promptCacheKey,
  });

  /// The model, such as `gpt-6-luna`.
  final String model;

  /// A text, or a list of [OpenAiDecisionInputMessage]s.
  final Object input;

  /// The questions, 1 to 400; the answers come in their order.
  final List<OpenAiDecisionQuestion> questions;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  final String? safetyIdentifier;

  /// The key that groups requests of one prompt prefix for the cache.
  final String? promptCacheKey;
}

/// A message of a decision's input, made of parts.
///
/// Spring AI (Java): the OpenAI SDK's `DecisionInputMessage`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiDecisionInputMessage {
  /// The message of [role] made of [content].
  const OpenAiDecisionInputMessage({
    required this.content,
    this.role = 'user',
    this.type = 'message',
  });

  /// `message`.
  final String type;

  /// `user`.
  final String role;

  /// The text and image parts, in order.
  final List<OpenAiDecisionInputPart> content;
}

/// A part of a decision's input: a text (`input_text`) or an image
/// (`input_image`, a `data:` or `https:` URL).
///
/// Spring AI (Java): the OpenAI SDK's `DecisionInputPart`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiDecisionInputPart {
  /// A part of [type].
  const OpenAiDecisionInputPart({required this.type, this.text, this.imageUrl});

  /// The text part of [text].
  const OpenAiDecisionInputPart.text(String this.text)
    : type = 'input_text',
      imageUrl = null;

  /// The image part of the image at [imageUrl].
  const OpenAiDecisionInputPart.image(String this.imageUrl)
    : type = 'input_image',
      text = null;

  /// `input_text` or `input_image`.
  final String type;

  /// The text of a text part.
  final String? text;

  /// The image of an image part: a `data:` URL, or an `https:` one.
  final String? imageUrl;
}

/// A question of a decision: a `predicate` (yes or no), a `choice` among
/// [choices], or a `score` on [levels].
///
/// Spring AI (Java): the OpenAI SDK's `DecisionCreateParams.Question`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiDecisionQuestion {
  /// A question of [type].
  const OpenAiDecisionQuestion({
    required this.type,
    required this.name,
    required this.instructions,
    this.choices,
    this.levels,
  });

  /// `predicate`, `choice` or `score`.
  final String type;

  /// The question's name, which its answer carries.
  final String name;

  /// What is asked.
  final String instructions;

  /// The options of a choice, 2 to 255.
  final List<OpenAiDecisionChoice>? choices;

  /// The levels of a score, 2 to 10, the lowest first.
  final List<OpenAiDecisionLevel>? levels;
}

/// An option of a choice question.
///
/// Spring AI (Java): the OpenAI SDK's `DecisionChoiceOption`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiDecisionChoice {
  /// The option [value], with what it means.
  const OpenAiDecisionChoice({required this.value, this.description});

  /// The option.
  final String value;

  /// What it means.
  final String? description;
}

/// A level of a score question.
///
/// Spring AI (Java): the OpenAI SDK's `Question.Score.Level`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiDecisionLevel {
  /// The level [label], with what it means.
  const OpenAiDecisionLevel({required this.label, this.description});

  /// The level's label.
  final String label;

  /// What it means.
  final String? description;
}

/// The answer of `POST /decisions`: an answer per question, in their
/// order.
///
/// Spring AI (Java): the OpenAI SDK's `Decision`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiDecision {
  /// The answer of [answers].
  const OpenAiDecision({this.answers = const [], this.model, this.usage});

  /// The answers, in the order of the questions.
  final List<OpenAiDecisionAnswer> answers;

  /// The model that answered.
  final String? model;

  /// The tokens used.
  final OpenAiDecisionUsage? usage;
}

/// One answer: a `predicate`'s [probability], a `choice`'s [choice], a
/// `score`'s [score] (with the [probabilities] and [confidence] of
/// both), or a `refusal`.
///
/// Spring AI (Java): the OpenAI SDK's `Decision.Answer`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiDecisionAnswer {
  /// The answer of [type].
  const OpenAiDecisionAnswer({
    this.type = '',
    this.name,
    this.probability,
    this.choice,
    this.score,
    this.confidence,
    this.probabilities = const [],
  });

  /// `predicate`, `choice`, `score` or `refusal`.
  final String type;

  /// The question's name, `null` for an unnamed one.
  final String? name;

  /// How probable yes is (a predicate).
  final double? probability;

  /// The option chosen, a text or a boolean (a choice).
  final Object? choice;

  /// The level, fractional (a score).
  final double? score;

  /// How sure the model is (a choice or a score).
  final double? confidence;

  /// The probability of each option or level.
  final List<OpenAiDecisionProbability> probabilities;
}

/// The probability of an option (its [value]) or of a level (its index
/// [value] and [label]).
///
/// Spring AI (Java): the OpenAI SDK's `Decision.Answer.*.Probability`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiDecisionProbability {
  /// The [probability] of [value].
  const OpenAiDecisionProbability({
    this.value,
    this.probability = 0,
    this.label,
  });

  /// The option (a text or a boolean), or the level's index.
  final Object? value;

  /// How probable it is.
  final double probability;

  /// The level's label.
  final String? label;
}

/// The tokens of a decision.
///
/// Spring AI (Java): the OpenAI SDK's `Decision.Usage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiDecisionUsage {
  /// The usage of [inputTokens] and [outputTokens].
  const OpenAiDecisionUsage({
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.totalTokens,
    this.inputTokensDetails,
  });

  /// The input's and the questions' tokens.
  final int inputTokens;

  /// The answers' tokens.
  final int outputTokens;

  /// All tokens.
  final int? totalTokens;

  /// The input tokens read from and written to the cache.
  final OpenAiDecisionInputTokensDetails? inputTokensDetails;
}

/// The input tokens of a decision read from and written to OpenAI's
/// cache.
///
/// Spring AI (Java): the OpenAI SDK's `Decision.Usage.InputTokensDetails`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiDecisionInputTokensDetails {
  /// The details.
  const OpenAiDecisionInputTokensDetails({
    this.cachedTokens,
    this.cacheWriteTokens,
  });

  /// The tokens read from the cache.
  final int? cachedTokens;

  /// The tokens written to the cache.
  final int? cacheWriteTokens;
}
