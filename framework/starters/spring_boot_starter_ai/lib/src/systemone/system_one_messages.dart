import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of the System One protocol (`POST /v1/systemone`): the
/// [questions], by name, about the [state].
///
/// Spring AI (Java): `SystemOneRequest`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class SystemOneRequest {
  /// The request of [questions] about [state] for [model].
  const SystemOneRequest({
    required this.model,
    required this.state,
    required this.questions,
    this.keepAlive,
  });

  /// The model, such as `nimble`.
  final String model;

  /// What is judged: a string, or a JSON object or array.
  final Object state;

  /// The questions by name, in order.
  final Map<String, SystemOneQuestion> questions;

  /// How long Ollama keeps the model loaded after the request, such as
  /// `5m` (Ollama's field; other servers of the protocol ignore it).
  final String? keepAlive;
}

/// A question of a System One request: a `noul` (yes or no), a `choice`
/// or a `score`.
///
/// Spring AI (Java): `Question` (`Noul`, `Choice`, `Score`).
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class SystemOneQuestion {
  /// A question of [type].
  const SystemOneQuestion({
    required this.type,
    this.instructions,
    this.criteria,
  });

  /// A yes-or-no question of [instructions], with the descriptions of its
  /// two outcomes when given.
  factory SystemOneQuestion.noul(
    String instructions, {
    String? whenTrue,
    String? whenFalse,
  }) => SystemOneQuestion(
    type: noulType,
    instructions: instructions,
    criteria: whenTrue == null && whenFalse == null
        ? null
        : {'true': ?whenTrue, 'false': ?whenFalse},
  );

  /// A choice of [instructions] among [options], each with its
  /// description or `null`.
  factory SystemOneQuestion.choice(
    String instructions,
    Map<String, String?> options,
  ) => SystemOneQuestion(
    type: choiceType,
    instructions: instructions,
    criteria: options,
  );

  /// A score of [instructions] on [levels], from the lowest to the
  /// highest: each a label, or a `{"label", "description"}` object.
  factory SystemOneQuestion.score(String instructions, List<Object> levels) =>
      SystemOneQuestion(
        type: scoreType,
        instructions: instructions,
        criteria: levels,
      );

  /// The type of a yes-or-no question and answer.
  static const noulType = 'noul';

  /// The type of a choice.
  static const choiceType = 'choice';

  /// The type of a score.
  static const scoreType = 'score';

  /// `noul`, `choice` or `score`.
  final String type;

  /// What is asked: a string, or a JSON object or array.
  final Object? instructions;

  /// A noul's `true` and `false` descriptions, a choice's options with
  /// their descriptions, or a score's levels.
  final Object? criteria;
}

/// The answer of `POST /v1/systemone`: the answers by question name, the
/// model and the tokens used.
///
/// Spring AI (Java): `SystemOneResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class SystemOneResponse {
  /// The answer of [answers].
  const SystemOneResponse({
    this.model,
    this.answers = const {},
    this.usage,
  });

  /// The model that answered.
  final String? model;

  /// The answers by question name.
  final Map<String, SystemOneAnswer> answers;

  /// The tokens used.
  final SystemOneUsage? usage;
}

/// One answer of a System One response, by its [type]: a `noul`'s
/// probability of true, a `choice`'s option, a `score`'s level, with the
/// probabilities and the confidence.
///
/// Spring AI (Java): `Answer` (`NoulAnswer`, `ChoiceAnswer`,
/// `ScoreAnswer`, `UnknownAnswer`).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class SystemOneAnswer {
  /// The answer of [type].
  const SystemOneAnswer({
    this.type,
    this.noul,
    this.choice,
    this.score,
    this.probabilities,
    this.confidence,
  });

  /// `noul`, `choice` or `score` (another type is unknown).
  final String? type;

  /// A noul's probability of true, 0 to 1.
  final double? noul;

  /// A choice's option.
  final String? choice;

  /// A score's level, the probability-weighted mean of the levels.
  final double? score;

  /// A choice's probability by option, or a score's by level (`"0"`,
  /// `"1"`, ...).
  final Map<String, double>? probabilities;

  /// How sure the model is, 0 to 1 (a choice's and a score's).
  final double? confidence;
}

/// The tokens a System One request used.
///
/// Spring AI (Java): `Usage` of the System One API.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class SystemOneUsage {
  /// The usage.
  const SystemOneUsage({this.inputTokens, this.outputTokens});

  /// The tokens read.
  final int? inputTokens;

  /// The tokens generated for scoring.
  final int? outputTokens;
}

/// The answer of `GET /v1/models`: the server's models.
///
/// Spring AI (Java): `ListModelsResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class SystemOneModelList {
  /// The list of [models].
  const SystemOneModelList({this.models});

  /// The models; `null` when the answer has no `models`, which the
  /// decision model refuses rather than read as none.
  final List<SystemOneModelInfo>? models;
}

/// A model a System One server serves.
///
/// Spring AI (Java): `ModelMetadata`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class SystemOneModelInfo {
  /// The model [name].
  const SystemOneModelInfo({
    required this.name,
    this.description,
    this.releaseDate,
  });

  /// Its name or alias.
  final String name;

  /// What it is, or `null`.
  final String? description;

  /// When it was released, such as `2026-09-01`, or `null`.
  final String? releaseDate;
}
