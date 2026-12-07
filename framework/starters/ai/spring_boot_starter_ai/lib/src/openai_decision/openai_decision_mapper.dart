import 'dart:convert';

import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision_messages.dart';

/// Maps a [DecisionPrompt] to a request of OpenAI's Decisions API, and its
/// answer back to a [DecisionResponse].
///
/// An input of text only is sent as a string. Any other becomes one user
/// message of parts, in order: a [TextInput]'s parts; a text part per
/// field (`name: value`, the value as JSON unless a string), or the
/// field's name followed by its parts; or each message of a conversation,
/// its text, tool calls and results as lines prefixed with its role, its
/// images where they are. A [YesNoQuestion] is a `predicate`, its
/// criteria added to the instructions (the API has no field for them); a
/// [ChoiceQuestion] a `choice`; a [ScoreQuestion] a `score`.
///
/// Spring AI (Java): `OpenAiDecisionMapper`.
abstract final class OpenAiDecisionMapper {
  /// The input of [input]: a text, or a user message of parts.
  static Object input(DecisionInput input) {
    if (input is TextInput && input.parts.every((part) => part is TextPart)) {
      return input.text;
    }
    final parts = switch (input) {
      TextInput(:final parts) => [for (final part in parts) _part(part)],
      FieldsInput(:final fields) => [
        for (final MapEntry(key: name, :value) in fields.entries)
          ...switch (value) {
            final MessagePart part => [_text('$name:'), _part(part)],
            final List<Object?> list when FieldsInput.isPartList(list) => [
              _text('$name:'),
              for (final part in list) _part(part! as MessagePart),
            ],
            final String text => [_text('$name: $text')],
            _ => [_text('$name: ${jsonEncode(value)}')],
          },
      ],
      ConversationInput(:final messages) => [
        for (final message in messages) ..._messageParts(message),
      ],
    };
    return [OpenAiDecisionInputMessage(content: parts)];
  }

  /// The question [name] of [question].
  static OpenAiDecisionQuestion question(
    String name,
    DecisionQuestion question,
  ) => switch (question) {
    YesNoQuestion() => OpenAiDecisionQuestion(
      type: 'predicate',
      name: name,
      instructions: _predicateInstructions(question),
    ),
    ChoiceQuestion(:final text, :final options) => OpenAiDecisionQuestion(
      type: 'choice',
      name: name,
      instructions: text,
      choices: [
        for (final MapEntry(key: value, value: description) in options.entries)
          OpenAiDecisionChoice(value: value, description: description),
      ],
    ),
    ScoreQuestion(:final text, :final levels) => OpenAiDecisionQuestion(
      type: 'score',
      name: name,
      instructions: text,
      levels: [
        for (final level in levels)
          OpenAiDecisionLevel(
            label: level.label,
            description: level.description,
          ),
      ],
    ),
  };

  /// The response to [prompt] of [decision], with [requestId] (the
  /// request's `x-request-id`) as its id. An answer without a name is
  /// that of the question at its position.
  static DecisionResponse response(
    DecisionPrompt prompt,
    OpenAiDecision decision,
    String? requestId,
  ) {
    final names = prompt.questions.keys.toList();
    final answers = <String, DecisionAnswer>{};
    for (final (position, answer) in decision.answers.indexed) {
      final name =
          answer.name ??
          (position < names.length
              ? names[position]
              : throw StateError(
                  'The response has more answers than the request has '
                  'questions',
                ));
      answers[name] = _answer(answer, prompt.questions[name]);
    }
    return DecisionResponse.of(
      prompt,
      answers,
      metadata: DecisionResponseMetadata(
        id: requestId,
        model: decision.model,
        usage: _usage(decision.usage),
      ),
    );
  }

  static DecisionAnswer _answer(
    OpenAiDecisionAnswer answer,
    DecisionQuestion? question,
  ) => switch (answer.type) {
    'predicate' => YesNoAnswer(answer.probability ?? 0),
    'choice' => ChoiceAnswer(
      _choiceValue(answer.choice),
      probabilities: {
        for (final probability in answer.probabilities)
          _choiceValue(probability.value): probability.probability,
      },
      confidence: answer.confidence,
    ),
    'score' => ScoreAnswer(
      answer.score ?? 0,
      probabilities: _levelProbabilities(answer, question),
      confidence: answer.confidence,
    ),
    'refusal' => const RefusalAnswer(),
    final type => throw StateError(
      'Unsupported answer type in the response: $type',
    ),
  };

  static List<double> _levelProbabilities(
    OpenAiDecisionAnswer answer,
    DecisionQuestion? question,
  ) {
    final levels = question is ScoreQuestion
        ? question.levels.length
        : answer.probabilities.length;
    final probabilities = List<double>.filled(levels, 0);
    for (final probability in answer.probabilities) {
      final level = switch (probability.value) {
        final num index => index.toInt(),
        _ => -1,
      };
      if (level < 0 || level >= levels) {
        throw StateError(
          'The response reports a probability for level $level of $levels',
        );
      }
      probabilities[level] = probability.probability;
    }
    return probabilities;
  }

  static String _choiceValue(Object? value) => switch (value) {
    final String text => text,
    final bool flag => '$flag',
    _ => throw StateError('A choice of neither a text nor a boolean: $value'),
  };

  static Usage _usage(OpenAiDecisionUsage? usage) => switch (usage) {
    final usage? => Usage(
      promptTokens: usage.inputTokens,
      completionTokens: usage.outputTokens,
      totalTokens: usage.totalTokens,
      cacheReadInputTokens: usage.inputTokensDetails?.cachedTokens,
      cacheWriteInputTokens: usage.inputTokensDetails?.cacheWriteTokens,
      nativeUsage: usage,
    ),
    null => Usage.empty,
  };

  // The parts of a message, in order: its text, tool calls and results as
  // lines of a text part prefixed with its role, each image a part where
  // it is. Reasoning and unknown parts are not sent; a message with
  // nothing else adds no part.
  static List<OpenAiDecisionInputPart> _messageParts(Message message) {
    final role = message.messageType.name;
    final parts = <OpenAiDecisionInputPart>[];
    final lines = <String>[];
    void flush() {
      if (parts.isEmpty) {
        parts.add(_text('$role: ${lines.join('\n')}'));
      } else if (lines.isNotEmpty) {
        parts.add(_text(lines.join('\n')));
      }
      lines.clear();
    }

    for (final part in message.parts) {
      switch (part) {
        case MediaPart(:final media):
          flush();
          parts.add(_image(media));
        case TextPart(:final text) when text.trim().isNotEmpty:
          lines.add(text);
        case ToolCallPart(:final name, :final arguments):
          lines.add('[calls $name $arguments]');
        case ToolResultPart(:final id, :final name, :final result):
          lines.add('${name.isEmpty ? id : name}: $result');
        case TextPart() || ReasoningPart() || UnknownPart():
          break;
      }
    }
    if (lines.isNotEmpty) {
      flush();
    }
    return parts;
  }

  static OpenAiDecisionInputPart _part(MessagePart part) => switch (part) {
    TextPart(:final text) => _text(text),
    MediaPart(:final media) => _image(media),
    _ => throw ArgumentError.value(
      part,
      'part',
      'the OpenAI Decisions API takes text and image parts',
    ),
  };

  static OpenAiDecisionInputPart _text(String text) =>
      OpenAiDecisionInputPart.text(text);

  // The image as a `data:` URL of its bytes, or its own URL when it is a
  // `data:` or `http(s):` one, the forms the Decisions API takes.
  static OpenAiDecisionInputPart _image(Media media) {
    if (!media.isImage) {
      throw ArgumentError.value(
        media,
        'media',
        'the OpenAI Decisions API takes images, not ${media.mimeType}',
      );
    }
    return OpenAiDecisionInputPart.image(switch (media) {
      Media(:final bytes?) =>
        'data:${media.mimeType};base64,${base64Encode(bytes)}',
      Media(:final uri?)
          when const {
            'data',
            'http',
            'https',
          }.contains(uri.scheme) =>
        '$uri',
      _ => throw ArgumentError.value(
        media,
        'media',
        'the OpenAI Decisions API takes the bytes of an image or a data:, '
            'http: or https: URL',
      ),
    });
  }

  static String _predicateInstructions(YesNoQuestion question) => [
    question.text,
    if (question.whenYes case final yes?) 'Answer "yes" if: $yes',
    if (question.whenNo case final no?) 'Answer "no" if: $no',
  ].join('\n');
}
