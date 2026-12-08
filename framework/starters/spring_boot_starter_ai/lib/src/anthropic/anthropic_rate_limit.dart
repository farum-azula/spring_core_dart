import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show HttpHeaders;

/// Anthropic's rate limits, read from the `anthropic-ratelimit-*` headers
/// of an answer: the requests and tokens allowed, left, and the time
/// until each window resets, and the same for the input and the output
/// tokens on their own.
///
/// Anthropic writes a reset as the moment it happens (RFC 3339, such as
/// `2026-11-29T12:00:30Z`); it is read as the time from now until then,
/// zero when it has passed. A count that is not a number, and a moment
/// that is not one, is not read.
///
/// ```dart
/// Future<int?> outputTokensLeft(AnthropicChatModel model) async {
///   final response = await model.call(Prompt.text('Summarize my notes'));
///   return switch (response.metadata.rateLimit) {
///     final AnthropicRateLimit limit => limit.outputTokensRemaining,
///     _ => null,
///   };
/// }
/// ```
///
/// Spring AI (Java): `AnthropicRateLimit`.
final class AnthropicRateLimit extends AiRateLimit {
  /// The limits with these values.
  const AnthropicRateLimit({
    super.requestsLimit,
    super.requestsRemaining,
    super.requestsReset,
    super.tokensLimit,
    super.tokensRemaining,
    super.tokensReset,
    this.inputTokensLimit,
    this.inputTokensRemaining,
    this.inputTokensReset,
    this.outputTokensLimit,
    this.outputTokensRemaining,
    this.outputTokensReset,
  });

  /// The header of the most requests in the window.
  static const requestsLimitHeader = 'anthropic-ratelimit-requests-limit';

  /// The header of the requests left in the window.
  static const requestsRemainingHeader =
      'anthropic-ratelimit-requests-remaining';

  /// The header of the moment the requests' window resets.
  static const requestsResetHeader = 'anthropic-ratelimit-requests-reset';

  /// The header of the most tokens in the window.
  static const tokensLimitHeader = 'anthropic-ratelimit-tokens-limit';

  /// The header of the tokens left in the window.
  static const tokensRemainingHeader = 'anthropic-ratelimit-tokens-remaining';

  /// The header of the moment the tokens' window resets.
  static const tokensResetHeader = 'anthropic-ratelimit-tokens-reset';

  /// The header of the most input tokens in the window.
  static const inputTokensLimitHeader =
      'anthropic-ratelimit-input-tokens-limit';

  /// The header of the input tokens left in the window.
  static const inputTokensRemainingHeader =
      'anthropic-ratelimit-input-tokens-remaining';

  /// The header of the moment the input tokens' window resets.
  static const inputTokensResetHeader =
      'anthropic-ratelimit-input-tokens-reset';

  /// The header of the most output tokens in the window.
  static const outputTokensLimitHeader =
      'anthropic-ratelimit-output-tokens-limit';

  /// The header of the output tokens left in the window.
  static const outputTokensRemainingHeader =
      'anthropic-ratelimit-output-tokens-remaining';

  /// The header of the moment the output tokens' window resets.
  static const outputTokensResetHeader =
      'anthropic-ratelimit-output-tokens-reset';

  /// The most input tokens allowed in the window.
  ///
  /// Spring AI (Java): `getInputTokensLimit()`.
  final int? inputTokensLimit;

  /// The input tokens left in the window.
  ///
  /// Spring AI (Java): `getInputTokensRemaining()`.
  final int? inputTokensRemaining;

  /// The time until the input tokens' window resets.
  ///
  /// Spring AI (Java): `getInputTokensReset()`.
  final Duration? inputTokensReset;

  /// The most output tokens allowed in the window.
  ///
  /// Spring AI (Java): `getOutputTokensLimit()`.
  final int? outputTokensLimit;

  /// The output tokens left in the window.
  ///
  /// Spring AI (Java): `getOutputTokensRemaining()`.
  final int? outputTokensRemaining;

  /// The time until the output tokens' window resets.
  ///
  /// Spring AI (Java): `getOutputTokensReset()`.
  final Duration? outputTokensReset;

  /// The limits of [headers], [AiRateLimit.empty] when they report none;
  /// the resets counted from [now] (the current time unless given).
  ///
  /// Spring AI (Java): `AnthropicRateLimit.from(Headers)`.
  static AiRateLimit from(HttpHeaders headers, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final limit = AnthropicRateLimit(
      requestsLimit: _count(headers[requestsLimitHeader]),
      requestsRemaining: _count(headers[requestsRemainingHeader]),
      requestsReset: _reset(headers[requestsResetHeader], at),
      tokensLimit: _count(headers[tokensLimitHeader]),
      tokensRemaining: _count(headers[tokensRemainingHeader]),
      tokensReset: _reset(headers[tokensResetHeader], at),
      inputTokensLimit: _count(headers[inputTokensLimitHeader]),
      inputTokensRemaining: _count(headers[inputTokensRemainingHeader]),
      inputTokensReset: _reset(headers[inputTokensResetHeader], at),
      outputTokensLimit: _count(headers[outputTokensLimitHeader]),
      outputTokensRemaining: _count(headers[outputTokensRemainingHeader]),
      outputTokensReset: _reset(headers[outputTokensResetHeader], at),
    );
    return limit.isEmpty ? AiRateLimit.empty : limit;
  }

  @override
  bool get isEmpty =>
      super.isEmpty &&
      inputTokensLimit == null &&
      inputTokensRemaining == null &&
      inputTokensReset == null &&
      outputTokensLimit == null &&
      outputTokensRemaining == null &&
      outputTokensReset == null;

  @override
  String toString() =>
      'AnthropicRateLimit(requests: $requestsRemaining/$requestsLimit, '
      'reset $requestsReset; tokens: $tokensRemaining/$tokensLimit, reset '
      '$tokensReset; input tokens: $inputTokensRemaining/$inputTokensLimit, '
      'reset $inputTokensReset; output tokens: '
      '$outputTokensRemaining/$outputTokensLimit, reset $outputTokensReset)';

  static int? _count(String? value) =>
      value == null ? null : int.tryParse(value.trim());

  static Duration? _reset(String? value, DateTime now) {
    final moment = value == null ? null : DateTime.tryParse(value.trim());
    if (moment == null) {
      return null;
    }
    final remaining = moment.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }
}
