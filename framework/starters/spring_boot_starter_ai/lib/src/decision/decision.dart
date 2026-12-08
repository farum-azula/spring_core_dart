import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';

/// A question a decision model answers about an input: yes or no, one of
/// some options, or a level of a scale.
///
/// Spring AI (Java): `DecisionQuestion` (2.1).
sealed class DecisionQuestion {
  const DecisionQuestion(this.text);

  /// The question.
  final String text;

  static String _checked(String text) => text.trim().isEmpty
      ? throw ArgumentError('text cannot be null or empty')
      : text;
}

/// A yes-or-no question: what yes and no mean, when the text alone does
/// not say.
///
/// ```dart
/// final aboutTheBook = DecisionPrompt(
///   FieldsInput({'review': 'The plot drags, but the ending is worth it'}),
///   {
///     'aboutTheBook': YesNoQuestion(
///       'Is the `review` about the book itself?',
///       whenYes: 'It judges the story, the writing or the characters',
///     ),
///   },
/// );
/// ```
///
/// Spring AI (Java): `YesNoQuestion`.
final class YesNoQuestion extends DecisionQuestion {
  /// The question [text].
  YesNoQuestion(String text, {String? whenYes, String? whenNo})
    : whenYes = _blankToNull(whenYes),
      whenNo = _blankToNull(whenNo),
      super(DecisionQuestion._checked(text));

  /// What yes means, or `null`.
  final String? whenYes;

  /// What no means, or `null`.
  final String? whenNo;
}

/// A question of one of [options] (at least two), each with what it
/// means.
///
/// Spring AI (Java): `ChoiceQuestion`.
final class ChoiceQuestion extends DecisionQuestion {
  /// The question [text] of [options] and their descriptions.
  ChoiceQuestion(String text, Map<String, String?> options)
    : options = Map.unmodifiable({
        for (final MapEntry(:key, :value) in options.entries)
          _optionName(key): _blankToNull(value),
      }),
      super(DecisionQuestion._checked(text)) {
    if (this.options.length < 2) {
      throw ArgumentError('a choice question needs at least 2 options');
    }
  }

  /// The question [text] of the [options] named.
  factory ChoiceQuestion.of(String text, List<String> options) {
    final named = <String, String?>{};
    for (final option in options) {
      if (named.containsKey(option)) {
        throw ArgumentError("duplicate option '$option'");
      }
      named[option] = null;
    }
    return ChoiceQuestion(text, named);
  }

  /// The options and what each means.
  final Map<String, String?> options;

  /// The options' names, in order.
  List<String> get optionNames => List.unmodifiable(options.keys);

  static String _optionName(String name) => name.trim().isEmpty
      ? throw ArgumentError('option names cannot be null or empty')
      : name;
}

/// A level of a [ScoreQuestion]'s scale.
///
/// Spring AI (Java): `ScoreLevel`.
final class ScoreLevel {
  /// The level [label], with what it means.
  ScoreLevel(this.label, {String? description})
    : description = _blankToNull(description) {
    if (label.trim().isEmpty) {
      throw ArgumentError('label cannot be null or empty');
    }
  }

  /// Its label.
  final String label;

  /// What it means, or `null`.
  final String? description;

  @override
  bool operator ==(Object other) =>
      other is ScoreLevel &&
      other.label == label &&
      other.description == description;

  @override
  int get hashCode => Object.hash(label, description);
}

/// A question of a level of a scale ([levels], at least two, the lowest
/// first).
///
/// Spring AI (Java): `ScoreQuestion`.
final class ScoreQuestion extends DecisionQuestion {
  /// The question [text] of [levels].
  ScoreQuestion(String text, List<ScoreLevel> levels)
    : levels = List.unmodifiable(levels),
      super(DecisionQuestion._checked(text)) {
    if (levels.length < 2) {
      throw ArgumentError('a score question needs at least 2 levels');
    }
  }

  /// The question [text] of the levels labelled [labels].
  factory ScoreQuestion.of(String text, List<String> labels) =>
      ScoreQuestion(text, [for (final label in labels) ScoreLevel(label)]);

  /// The levels, the lowest first.
  final List<ScoreLevel> levels;

  /// The levels' labels.
  List<String> get levelLabels => [for (final level in levels) level.label];
}

/// What a decision model judges: a text (or other content), named
/// fields, or a conversation.
///
/// Spring AI (Java): `DecisionInput` (`text`, `content`, `fields`,
/// `conversation`).
sealed class DecisionInput {
  const DecisionInput();

  /// The input of [text].
  factory DecisionInput.text(String text) => TextInput([TextPart(text)]);

  /// The input of [parts] (text, files).
  factory DecisionInput.content(List<MessagePart> parts) = TextInput;

  /// The input of named [fields]: strings, numbers, booleans, maps,
  /// lists, or a top-level part (or list of parts) such as a file.
  factory DecisionInput.fields(Map<String, Object?> fields) = FieldsInput;

  /// The input of [messages].
  factory DecisionInput.conversation(List<Message> messages) =
      ConversationInput;
}

/// Content to judge.
///
/// Spring AI (Java): `TextInput`.
final class TextInput extends DecisionInput {
  /// The input of [parts] (not empty).
  TextInput(List<MessagePart> parts) : parts = List.unmodifiable(parts) {
    if (parts.isEmpty) {
      throw ArgumentError('parts cannot be null or empty');
    }
  }

  /// The parts.
  final List<MessagePart> parts;

  /// Its text parts joined.
  String get text => [
    for (final part in parts)
      if (part is TextPart) part.text,
  ].join();
}

/// Named values to judge.
///
/// Spring AI (Java): `FieldsInput`.
final class FieldsInput extends DecisionInput {
  /// The input of [fields] (not empty).
  FieldsInput(Map<String, Object?> fields) : fields = Map.unmodifiable(fields) {
    if (fields.isEmpty) {
      throw ArgumentError('fields cannot be null or empty');
    }
    for (final MapEntry(:key, :value) in fields.entries) {
      if (key.trim().isEmpty) {
        throw ArgumentError('field names cannot be null or empty');
      }
      _check(key, value, topLevel: true);
    }
  }

  /// The fields.
  final Map<String, Object?> fields;

  /// Whether [value] is a list of parts (not empty).
  static bool isPartList(Object? value) =>
      value is List && value.isNotEmpty && value.every((v) => v is MessagePart);

  static void _check(String name, Object? value, {required bool topLevel}) {
    switch (value) {
      case null || String() || num() || bool():
        return;
      case MessagePart():
        if (!topLevel) {
          throw ArgumentError(
            "field '$name': content parts are only supported at the top level",
          );
        }
      case final Map<Object?, Object?> map:
        for (final MapEntry(:key, value: nested) in map.entries) {
          if (key is! String) {
            throw ArgumentError("field '$name': map keys must be strings");
          }
          _check(name, nested, topLevel: false);
        }
      case final List<Object?> list:
        if (list.any((v) => v is MessagePart)) {
          if (!topLevel) {
            throw ArgumentError(
              "field '$name': content parts are only supported at the top "
              'level',
            );
          }
          if (!list.every((v) => v is MessagePart)) {
            throw ArgumentError(
              "field '$name': a list of content parts cannot hold other "
              'values',
            );
          }
          return;
        }
        for (final nested in list) {
          _check(name, nested, topLevel: false);
        }
      default:
        throw ArgumentError(
          "field '$name': unsupported value type ${value.runtimeType}, use "
          'strings, numbers, booleans, maps, lists or content parts',
        );
    }
  }
}

/// A conversation to judge.
///
/// Spring AI (Java): `ConversationInput`.
final class ConversationInput extends DecisionInput {
  /// The input of [messages] (not empty).
  ConversationInput(List<Message> messages)
    : messages = List.unmodifiable(messages) {
    if (messages.isEmpty) {
      throw ArgumentError('messages cannot be null or empty');
    }
  }

  /// The messages.
  final List<Message> messages;
}

/// The options of a decision call.
///
/// Spring AI (Java): `DecisionOptions` (`getModel()`).
class DecisionOptions {
  /// Options with [model].
  const DecisionOptions({this.model});

  /// The model, or `null` for the provider's default.
  final String? model;

  /// These options with every value [over] sets.
  DecisionOptions mergedWith(DecisionOptions? over) =>
      over == null ? this : DecisionOptions(model: over.model ?? model);
}

/// What a decision model is asked: [questions] (each by name) about
/// [input].
///
/// ```dart
/// final prompt = DecisionPrompt.text('Great phone, battery died in a week', {
///   'sentiment': ChoiceQuestion.of('The sentiment?', ['good', 'bad']),
///   'defect': YesNoQuestion('Does it report a defect?'),
/// });
/// ```
///
/// Spring AI (Java): `DecisionPrompt`.
final class DecisionPrompt {
  /// The [questions] (at least one) about [input].
  DecisionPrompt(
    this.input,
    Map<String, DecisionQuestion> questions, {
    this.options,
  }) : questions = Map.unmodifiable(questions) {
    if (questions.isEmpty) {
      throw ArgumentError('at least one question is required');
    }
    if (questions.keys.any((name) => name.trim().isEmpty)) {
      throw ArgumentError('question name cannot be null or empty');
    }
  }

  /// The [questions] about [text].
  factory DecisionPrompt.text(
    String text,
    Map<String, DecisionQuestion> questions, {
    DecisionOptions? options,
  }) => DecisionPrompt(DecisionInput.text(text), questions, options: options);

  /// What is judged.
  final DecisionInput input;

  /// The questions, by name, in order.
  final Map<String, DecisionQuestion> questions;

  /// The options, or `null`.
  final DecisionOptions? options;
}

/// A decision model's answer to one question.
///
/// Spring AI (Java): `DecisionAnswer`.
sealed class DecisionAnswer {
  const DecisionAnswer();
}

/// The answer to a [YesNoQuestion]: how probable yes is.
///
/// Spring AI (Java): `YesNoAnswer` (`DEFAULT_THRESHOLD` 0.5).
final class YesNoAnswer extends DecisionAnswer {
  /// The answer of [probability] (0 to 1).
  YesNoAnswer(this.probability) {
    _checkProbability('probability', probability);
  }

  /// The threshold of [isYes] unless given.
  static const defaultThreshold = 0.5;

  /// How probable yes is.
  final double probability;

  /// Whether yes is at least [threshold] probable.
  bool isYes([double threshold = defaultThreshold]) => probability >= threshold;

  @override
  String toString() => 'YesNoAnswer($probability)';
}

/// The answer to a [ChoiceQuestion]: the option chosen, with each
/// option's probability when the provider gives them.
///
/// Spring AI (Java): `ChoiceAnswer`.
final class ChoiceAnswer extends DecisionAnswer {
  /// The answer [value].
  ChoiceAnswer(
    this.value, {
    Map<String, double> probabilities = const {},
    this.confidence,
  }) : probabilities = Map.unmodifiable(probabilities) {
    if (value.trim().isEmpty) {
      throw ArgumentError('value cannot be null or empty');
    }
    probabilities.forEach(_checkProbability);
    if (confidence case final c?) {
      _checkProbability('confidence', c);
    }
  }

  /// The option chosen.
  final String value;

  /// Each option's probability, or empty.
  final Map<String, double> probabilities;

  /// How sure the provider is, or `null`.
  final double? confidence;

  /// The chosen option's probability, or `null`.
  double? get probability => probabilities[value];

  /// [option]'s probability, or `null`.
  double? probabilityOf(String option) => probabilities[option];

  /// The options by probability, the most probable first.
  List<String> get rankedOptions =>
      (probabilities.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .map((e) => e.key)
          .toList();

  @override
  String toString() => 'ChoiceAnswer($value)';
}

/// The answer to a [ScoreQuestion]: a level (0 the lowest, fractional
/// when the provider gives an expected value), with each level's
/// probability when it gives them.
///
/// Spring AI (Java): `ScoreAnswer`.
final class ScoreAnswer extends DecisionAnswer {
  /// The answer [value] (0 or more).
  ScoreAnswer(
    this.value, {
    List<double> probabilities = const [],
    this.confidence,
  }) : probabilities = List.unmodifiable(probabilities) {
    if (value.isNaN || value < 0) {
      throw ArgumentError('value must be 0 or more, but was $value');
    }
    for (final p in probabilities) {
      _checkProbability('probabilities', p);
    }
    if (confidence case final c?) {
      _checkProbability('confidence', c);
    }
  }

  /// The level.
  final double value;

  /// Each level's probability, or empty.
  final List<double> probabilities;

  /// How sure the provider is, or `null`.
  final double? confidence;

  /// The most probable level (the nearest to [value] of equally probable
  /// ones), or [roundedLevel] without probabilities.
  int get nearestLevel {
    var nearest = -1;
    for (final (level, p) in probabilities.indexed) {
      if (p <= 0) {
        continue;
      }
      if (nearest < 0 ||
          p > probabilities[nearest] ||
          (p == probabilities[nearest] &&
              (level - value).abs() < (nearest - value).abs())) {
        nearest = level;
      }
    }
    return nearest >= 0 ? nearest : roundedLevel;
  }

  /// [value] rounded.
  int get roundedLevel => value.round();

  @override
  String toString() => 'ScoreAnswer($value)';
}

/// The provider would not answer.
///
/// Spring AI (Java): `RefusalAnswer`.
final class RefusalAnswer extends DecisionAnswer {
  /// The refusal, with its [reason].
  const RefusalAnswer({this.reason});

  /// Why, or `null`.
  final String? reason;

  @override
  String toString() => 'RefusalAnswer($reason)';
}

/// One question's answer in a response.
///
/// Spring AI (Java): `DecisionResult`.
final class DecisionResult {
  /// The answer [output] to the question [name].
  DecisionResult(
    this.name,
    this.output, {
    Map<String, Object?> metadata = const {},
  }) : metadata = Map.unmodifiable(metadata);

  /// The question's name.
  final String name;

  /// The answer.
  final DecisionAnswer output;

  /// The provider's values about it.
  final Map<String, Object?> metadata;
}

/// The response's id, model and usage.
///
/// Spring AI (Java): `DecisionResponseMetadata`.
final class DecisionResponseMetadata {
  /// The metadata.
  const DecisionResponseMetadata({
    this.id,
    this.model,
    this.usage = Usage.empty,
  });

  /// The provider's id, or `null`.
  final String? id;

  /// The model that answered, or `null`.
  final String? model;

  /// The tokens used.
  final Usage usage;
}

/// A decision model's answers to a prompt, in the order of its questions.
///
/// Spring AI (Java): `DecisionResponse` (`getYesNo`, `getChoice`,
/// `getScore`, `isRefused`).
final class DecisionResponse {
  /// The response of [answers] to [prompt]'s questions: one for each, of
  /// the kind the question asks (or a refusal), a choice among its
  /// options, a score within its levels.
  factory DecisionResponse.of(
    DecisionPrompt prompt,
    Map<String, DecisionAnswer> answers, {
    Map<String, Map<String, Object?>> resultMetadata = const {},
    DecisionResponseMetadata metadata = const DecisionResponseMetadata(),
  }) {
    for (final name in answers.keys) {
      if (!prompt.questions.containsKey(name)) {
        throw StateError("the prompt has no question named '$name'");
      }
    }
    final results = <DecisionResult>[];
    for (final MapEntry(key: name, value: question)
        in prompt.questions.entries) {
      final answer =
          answers[name] ??
          (throw StateError("missing answer for question '$name'"));
      _check(name, question, answer);
      results.add(
        DecisionResult(
          name,
          answer,
          metadata: resultMetadata[name] ?? const {},
        ),
      );
    }
    return DecisionResponse._(results, metadata);
  }

  DecisionResponse._(List<DecisionResult> results, this.metadata)
    : results = List.unmodifiable(results),
      answers = Map.unmodifiable({for (final r in results) r.name: r.output});

  /// The answers, in the order of the questions.
  final List<DecisionResult> results;

  /// The answers by question name.
  final Map<String, DecisionAnswer> answers;

  /// The response's id, model and usage.
  final DecisionResponseMetadata metadata;

  /// The first answer, or `null`.
  DecisionResult? get result => results.firstOrNull;

  /// Whether the question [name] has an answer.
  bool hasAnswer(String name) => answers.containsKey(name);

  /// The answer to [name].
  DecisionAnswer answer(String name) =>
      answers[name] ?? (throw ArgumentError("no answer for question '$name'"));

  /// The answer to [name] as [A]; a [StateError] when the provider
  /// refused it.
  A answerOf<A extends DecisionAnswer>(String name) => switch (answer(name)) {
    final A typed => typed,
    RefusalAnswer() => throw StateError(
      "the provider refused to answer question '$name'",
    ),
    final other => throw ArgumentError(
      "the answer to question '$name' is a ${other.runtimeType}, not a $A",
    ),
  };

  /// The yes-or-no answer to [name].
  YesNoAnswer yesNo(String name) => answerOf<YesNoAnswer>(name);

  /// The choice answer to [name].
  ChoiceAnswer choice(String name) => answerOf<ChoiceAnswer>(name);

  /// The score answer to [name].
  ScoreAnswer score(String name) => answerOf<ScoreAnswer>(name);

  /// Whether the provider refused [name].
  bool isRefused(String name) => answer(name) is RefusalAnswer;

  static void _check(
    String name,
    DecisionQuestion question,
    DecisionAnswer answer,
  ) {
    if (answer is RefusalAnswer) {
      return;
    }
    switch (question) {
      case YesNoQuestion():
        _expect<YesNoAnswer>(name, answer);
      case ChoiceQuestion(:final options, :final optionNames):
        final choice = _expect<ChoiceAnswer>(name, answer);
        if (!options.containsKey(choice.value)) {
          throw StateError(
            "the answer to question '$name' is '${choice.value}', which is "
            'not one of the offered options $optionNames',
          );
        }
        for (final option in choice.probabilities.keys) {
          if (!options.containsKey(option)) {
            throw StateError(
              "the answer to question '$name' reports a probability for "
              "'$option', which is not one of the offered options "
              '$optionNames',
            );
          }
        }
      case ScoreQuestion(:final levels):
        final score = _expect<ScoreAnswer>(name, answer);
        final maxLevel = levels.length - 1;
        if (score.value > maxLevel) {
          throw StateError(
            "the answer to question '$name' is ${score.value}, which is "
            'above the highest level $maxLevel',
          );
        }
        if (score.probabilities.isNotEmpty &&
            score.probabilities.length != levels.length) {
          throw StateError(
            "the answer to question '$name' reports "
            '${score.probabilities.length} probabilities for '
            '${levels.length} levels',
          );
        }
    }
  }

  static A _expect<A extends DecisionAnswer>(
    String name,
    DecisionAnswer answer,
  ) => answer is A
      ? answer
      : throw StateError(
          "the answer to question '$name' is a ${answer.runtimeType}, but a "
          '$A was expected',
        );
}

/// A model that answers questions about an input with probabilities, not
/// text: classification, scoring, yes or no, cheaper and steadier than a
/// chat model's prose.
///
/// Spring AI (Java): `DecisionModel` (2.1; `call(DecisionPrompt)`,
/// `call(String, Map)`, `call(DecisionInput, Map)`).
abstract class DecisionModel {
  /// A model.
  const DecisionModel();

  /// The answers to [prompt].
  Future<DecisionResponse> call(DecisionPrompt prompt);

  /// The answers to [questions] about [text].
  Future<DecisionResponse> callText(
    String text,
    Map<String, DecisionQuestion> questions,
  ) => call(DecisionPrompt.text(text, questions));

  /// The answers to [questions] about [input].
  Future<DecisionResponse> callInput(
    DecisionInput input,
    Map<String, DecisionQuestion> questions,
  ) => call(DecisionPrompt(input, questions));
}

String? _blankToNull(String? text) =>
    text == null || text.trim().isEmpty ? null : text;

void _checkProbability(String name, double value) {
  if (value.isNaN || value < 0 || value > 1) {
    throw ArgumentError('$name must be between 0 and 1, but was $value');
  }
}
