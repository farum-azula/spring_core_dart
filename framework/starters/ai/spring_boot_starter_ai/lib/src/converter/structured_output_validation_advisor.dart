import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show JsonSchema, Ordered, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/guardrail_refusal.dart';
import 'package:spring_boot_starter_ai/src/converter/response_text_cleaner.dart';
import 'package:spring_boot_starter_ai/src/converter/structured_output_converter.dart';

/// Checks the model's answer against a JSON Schema and, when it does not
/// fit, asks again with what is wrong added to the user message, up to
/// [maxRepeatAttempts] more times: `entity<T>(validateSchema: true)` adds
/// it.
///
/// It sits inside the tool loop ([defaultOrder]): a round that calls
/// tools goes back to the loop unchecked, and the loop's next round is
/// checked. A guard's refusal, and an answer a filter stopped, are not
/// asked again. The usage of every attempt is added up in the response.
/// It has no stream: a stream through it fails.
///
/// The answer is checked once [textCleaner] has cleaned it, as the
/// converter reads it (`entity<T>()` gives its converter's cleaner).
///
/// Spring AI (Java): `StructuredOutputValidationAdvisor` (2.0; its order
/// `LOWEST_PRECEDENCE - 2000`, `maxRepeatAttempts` 3; it parses the text
/// as it came, which a fenced answer the converter reads fails).
final class StructuredOutputValidationAdvisor
    implements CallAdvisor, StreamAdvisor {
  /// The advisor checking against [schema]; [order] must be between the
  /// highest and the lowest precedence (an [ArgumentError] otherwise).
  StructuredOutputValidationAdvisor(
    this.schema, {
    this.maxRepeatAttempts = 3,
    this.order = defaultOrder,
    this.textCleaner = BeanOutputConverter.defaultTextCleaner,
  }) : _validator = JsonSchema(schema) {
    if (order <= Ordered.highestPrecedence ||
        order >= Ordered.lowestPrecedence) {
      throw ArgumentError.value(
        order,
        'order',
        'must be between the highest and the lowest precedence',
      );
    }
    if (maxRepeatAttempts < 0) {
      throw ArgumentError.value(
        maxRepeatAttempts,
        'maxRepeatAttempts',
        'must not be negative',
      );
    }
  }

  /// Its place: inside the tool loop, near the model.
  static const int defaultOrder = Ordered.lowestPrecedence - 2000;

  /// The schema the answer must follow.
  final Map<String, Object?> schema;

  /// The calls of the model after the first, at most.
  final int maxRepeatAttempts;

  @override
  final int order;

  /// What cleans the answer before it is checked.
  final ResponseTextCleaner textCleaner;

  final JsonSchema _validator;

  @override
  String get name => 'Structured Output Validation Advisor';

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    ChatClientResponse? response;
    var usage = Usage.empty;
    var processed = request;
    for (var left = 1 + maxRepeatAttempts; left > 0; left--) {
      response = await chain.copy(this).nextCall(processed);
      final chat = response.chatResponse;
      usage = usage + (chat?.metadata.usage ?? Usage.empty);
      if (GuardrailRefusal.isRefusal(chat)) {
        break;
      }
      if (chat != null && chat.hasToolCalls) {
        break;
      }
      final problem = _problem(chat);
      if (problem == null) {
        break;
      }
      if (chat?.hasFinishReasonCategory(FinishReasonCategory.filtered) ??
          false) {
        break;
      }
      _log.warning('JSON validation failed: $problem');
      final message = 'Output JSON validation failed because of: $problem';
      processed = request.copyWith(
        prompt: request.prompt.augmentUserMessage(
          (user) => user.copyWith(text: '${user.text}\n$message'),
        ),
      );
    }
    final last = response!;
    final chat = last.chatResponse;
    if (chat == null || usage.totalTokens == chat.metadata.usage.totalTokens) {
      return last;
    }
    return last.copyWith(
      chatResponse: ChatResponse(
        chat.results,
        metadata: chat.metadata.withUsage(usage),
      ),
    );
  }

  /// A stream cannot be checked before it is given: it fails.
  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => Stream.error(
    UnsupportedError(
      'The Structured Output Validation Advisor does not support streaming.',
    ),
  );

  static const _log = SpringLog('spring.ai.chat.client');

  // What is wrong with [chat]'s text, or `null` when it fits.
  String? _problem(ChatResponse? chat) {
    final text = chat?.result?.output.text;
    if (text == null) {
      return 'Missing required json output for validation.';
    }
    if (text.trim().isEmpty) {
      return 'Empty JSON output for validation.';
    }
    final Object? json;
    try {
      json = jsonDecode(textCleaner.clean(text));
    } on FormatException catch (error) {
      return 'Invalid JSON: ${error.message}';
    }
    final result = _validator.validate(json);
    return result.isValid
        ? null
        : [
            for (final v in result.violations)
              '${v.path.isEmpty ? '/' : v.path}: ${v.message}',
          ].join('; ');
  }
}
