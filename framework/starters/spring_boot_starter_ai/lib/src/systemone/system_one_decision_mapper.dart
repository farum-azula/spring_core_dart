import 'dart:convert';

import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/systemone/system_one_messages.dart';

/// Maps a [DecisionPrompt] to a request of the System One protocol, and
/// its answer back to a [DecisionResponse].
///
/// The input is the request's `state`: a text input's text; the fields as
/// a JSON object in their order (a field of parts becomes their text); a
/// conversation as `{"messages": [...]}`, each message with its `role`,
/// its text as `content`, its `tool_calls` and `tool_results` (a call's
/// JSON arguments as an object), a message with nothing of these left
/// out. The protocol judges text: a media part fails the call (an
/// [ArgumentError]); a conversation's reasoning and unknown parts are not
/// sent, and in a text input or a field any part but text fails too.
///
/// A [YesNoQuestion] is a `noul` (its `whenYes` and `whenNo` the `true`
/// and `false` criteria), a [ChoiceQuestion] a `choice` (each option with
/// its description or `null`), a [ScoreQuestion] a `score` (each level
/// its label, or a `{"label", "description"}` object).
///
/// Spring AI (Java): `SystemOneDecisionMapper`.
abstract final class SystemOneDecisionMapper {
  /// The key of a conversation's messages in the state.
  static const messagesField = 'messages';

  /// The state of [input]; an [ArgumentError] for a part it cannot send.
  static Object state(DecisionInput input) => switch (input) {
    TextInput(:final parts) => _text(parts, 'the input'),
    FieldsInput(:final fields) => {
      for (final MapEntry(key: name, :value) in fields.entries)
        name: switch (value) {
          final MessagePart part => _text([part], "field '$name'"),
          final List<Object?> list when FieldsInput.isPartList(list) => _text(
            list.cast<MessagePart>(),
            "field '$name'",
          ),
          _ => value,
        },
    },
    ConversationInput(:final messages) => {
      messagesField: [
        for (final message in messages) ?_message(message),
      ],
    },
  };

  /// The questions of [prompt], by name, in order.
  static Map<String, SystemOneQuestion> questions(DecisionPrompt prompt) => {
    for (final MapEntry(key: name, value: question) in prompt.questions.entries)
      name: SystemOneDecisionMapper.question(question),
  };

  /// The protocol's question of [question].
  static SystemOneQuestion question(DecisionQuestion question) =>
      switch (question) {
        YesNoQuestion(:final text, :final whenYes, :final whenNo) =>
          SystemOneQuestion.noul(text, whenTrue: whenYes, whenFalse: whenNo),
        ChoiceQuestion(:final text, :final options) => SystemOneQuestion.choice(
          text,
          options,
        ),
        ScoreQuestion(:final text, :final levels) => SystemOneQuestion.score(
          text,
          [
            for (final level in levels)
              if (level.description case final description?)
                {'label': level.label, 'description': description}
              else
                level.label,
          ],
        ),
      };

  /// The response to [prompt] of [response], with [requestId] (the
  /// server's request id, when it sends one) as its id.
  static DecisionResponse response(
    DecisionPrompt prompt,
    SystemOneResponse response, [
    String? requestId,
  ]) => DecisionResponse.of(
    prompt,
    {
      for (final MapEntry(key: name, value: answer) in response.answers.entries)
        name: _answer(name, answer, prompt.questions[name]),
    },
    metadata: DecisionResponseMetadata(
      id: requestId,
      model: response.model,
      usage: _usage(response.usage),
    ),
  );

  static DecisionAnswer _answer(
    String name,
    SystemOneAnswer answer,
    DecisionQuestion? question,
  ) => switch (answer.type) {
    SystemOneQuestion.noulType => YesNoAnswer(answer.noul ?? 0),
    SystemOneQuestion.choiceType => ChoiceAnswer(
      answer.choice ?? '',
      probabilities: answer.probabilities ?? const {},
      confidence: answer.confidence,
    ),
    SystemOneQuestion.scoreType => ScoreAnswer(
      answer.score ?? 0,
      probabilities: _levelProbabilities(name, answer, question),
      confidence: answer.confidence,
    ),
    final type => throw StateError(
      "Unsupported answer type for question '$name': $type",
    ),
  };

  // Each level's probability, in order: the question's levels (or the
  // highest level reported), those not reported 0.
  static List<double> _levelProbabilities(
    String name,
    SystemOneAnswer answer,
    DecisionQuestion? question,
  ) {
    final reported = {
      for (final MapEntry(:key, :value)
          in (answer.probabilities ?? const <String, double>{}).entries)
        (int.tryParse(key) ??
                (throw StateError(
                  "The answer to question '$name' reports a probability "
                  "for the level '$key'",
                ))):
            value,
    };
    if (reported.isEmpty) {
      return const [];
    }
    final levels = question is ScoreQuestion
        ? question.levels.length
        : reported.keys.reduce((a, b) => a > b ? a : b) + 1;
    final probabilities = List<double>.filled(levels, 0);
    for (final MapEntry(key: level, value: probability) in reported.entries) {
      if (level < 0 || level >= levels) {
        throw StateError(
          "The answer to question '$name' reports a probability for level "
          '$level of $levels',
        );
      }
      probabilities[level] = probability;
    }
    return probabilities;
  }

  static Usage _usage(SystemOneUsage? usage) => switch (usage) {
    SystemOneUsage(:final inputTokens, :final outputTokens) => Usage(
      promptTokens: inputTokens ?? 0,
      completionTokens: outputTokens ?? 0,
      totalTokens: (inputTokens ?? 0) + (outputTokens ?? 0),
      nativeUsage: usage,
    ),
    null => Usage.empty,
  };

  static String _text(List<MessagePart> parts, String what) {
    final text = StringBuffer();
    for (final part in parts) {
      switch (part) {
        case TextPart(text: final value):
          text.write(value);
        case MediaPart():
          throw ArgumentError(
            'System One decides about text: $what carries media, which is '
            'not supported',
          );
        default:
          throw ArgumentError(
            'Unsupported decision input part ${part.runtimeType} in $what: '
            'System One accepts text parts',
          );
      }
    }
    return '$text';
  }

  static Map<String, Object?>? _message(Message message) {
    final role = message.messageType.name;
    final content = StringBuffer();
    final toolCalls = <Map<String, Object?>>[];
    final toolResults = <Map<String, Object?>>[];
    for (final part in message.parts) {
      switch (part) {
        case TextPart(:final text):
          content.write(text);
        case MediaPart():
          throw ArgumentError(
            'System One decides about text: a $role message carries media, '
            'which is not supported',
          );
        case ToolCallPart(:final id, :final name, :final arguments):
          toolCalls.add({
            'id': id,
            'name': name,
            'arguments': _arguments(arguments),
          });
        case ToolResultPart(:final id, :final name, :final result):
          if (part.hasMedia) {
            throw ArgumentError(
              'System One decides about text: a tool result carries media, '
              'which is not supported',
            );
          }
          toolResults.add({
            'id': id,
            'name': name,
            'result': result,
            if (part.isError) 'error': true,
          });
        case ReasoningPart() || UnknownPart():
          break;
      }
    }
    final hasContent = '$content'.trim().isNotEmpty;
    if (!hasContent && toolCalls.isEmpty && toolResults.isEmpty) {
      return null;
    }
    return {
      'role': role,
      if (hasContent) 'content': '$content',
      if (toolCalls.isNotEmpty) 'tool_calls': toolCalls,
      if (toolResults.isNotEmpty) 'tool_results': toolResults,
    };
  }

  // A call's arguments as an object when they are one, else as they are.
  static Object? _arguments(String arguments) {
    if (!arguments.trim().startsWith('{')) {
      return arguments;
    }
    try {
      return jsonDecode(arguments);
    } on FormatException {
      return arguments;
    }
  }
}
