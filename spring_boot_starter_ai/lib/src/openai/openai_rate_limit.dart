import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show HttpHeaders;

/// OpenAI's rate limits, read from the `x-ratelimit-*` headers of an
/// answer: the requests and tokens allowed, left, and the time until each
/// window resets.
///
/// A reset is written as OpenAI writes it, a run of amounts with a unit
/// (`1s`, `6m0s`, `20ms`, `1h2m3.5s`; `ns`, `µs`, `us`, `ms`, `s`, `m`,
/// `h`, `d`), or as whole seconds (`30`). A value that is neither, and a
/// count that is not a number, is not read.
///
/// ```dart
/// Future<void> printTokensLeft(OpenAiChatModel model) async {
///   final response = await model.call(Prompt.text('Summarize my notes'));
///   final limit = response.metadata.rateLimit;
///   print('${limit.tokensRemaining} tokens left for ${limit.tokensReset}');
/// }
/// ```
///
/// Spring AI (Java): `OpenAiRateLimit`.
abstract final class OpenAiRateLimit {
  /// The header of the most requests in the window.
  static const requestsLimitHeader = 'x-ratelimit-limit-requests';

  /// The header of the requests left in the window.
  static const requestsRemainingHeader = 'x-ratelimit-remaining-requests';

  /// The header of the time until the requests' window resets.
  static const requestsResetHeader = 'x-ratelimit-reset-requests';

  /// The header of the most tokens in the window.
  static const tokensLimitHeader = 'x-ratelimit-limit-tokens';

  /// The header of the tokens left in the window.
  static const tokensRemainingHeader = 'x-ratelimit-remaining-tokens';

  /// The header of the time until the tokens' window resets.
  static const tokensResetHeader = 'x-ratelimit-reset-tokens';

  static final _component = RegExp(r'(\d+(?:\.\d+)?)(ns|µs|us|ms|s|m|h|d)');

  static final _reset = RegExp(r'^(?:(\d+(?:\.\d+)?)(ns|µs|us|ms|s|m|h|d))+$');

  /// The limits of [headers], [AiRateLimit.empty] when they report none.
  ///
  /// Spring AI (Java): `OpenAiRateLimit.from(Headers)`.
  static AiRateLimit from(HttpHeaders headers) {
    final limit = AiRateLimit(
      requestsLimit: _count(headers[requestsLimitHeader]),
      requestsRemaining: _count(headers[requestsRemainingHeader]),
      requestsReset: _duration(headers[requestsResetHeader]),
      tokensLimit: _count(headers[tokensLimitHeader]),
      tokensRemaining: _count(headers[tokensRemainingHeader]),
      tokensReset: _duration(headers[tokensResetHeader]),
    );
    return limit.isEmpty ? AiRateLimit.empty : limit;
  }

  static int? _count(String? value) =>
      value == null ? null : int.tryParse(value.trim());

  static Duration? _duration(String? value) {
    final text = value?.trim();
    if (text == null) {
      return null;
    }
    if (!_reset.hasMatch(text)) {
      return switch (int.tryParse(text)) {
        final seconds? => Duration(seconds: seconds),
        null => null,
      };
    }
    var microseconds = 0.0;
    for (final match in _component.allMatches(text)) {
      microseconds += double.parse(match[1]!) * _microsecondsOf(match[2]!);
    }
    return Duration(microseconds: microseconds.round());
  }

  static double _microsecondsOf(String unit) => switch (unit) {
    'ns' => 0.001,
    'µs' || 'us' => 1,
    'ms' => 1e3,
    's' => 1e6,
    'm' => 6e7,
    'h' => 3.6e9,
    _ => 8.64e10,
  };
}
