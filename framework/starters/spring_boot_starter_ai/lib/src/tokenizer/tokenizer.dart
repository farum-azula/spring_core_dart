import 'dart:convert';

import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';

/// Turns a text into a model's tokens and back.
///
/// `TokenEncoding.cl100kBase` and `TokenEncoding.o200kBase` are OpenAI's
/// encodings; an application may give its own model's (a local model's
/// tokenizer, for one).
///
/// Spring AI (Java): jtokkit's `Encoding` (`encode`, `decode`).
abstract interface class Tokenizer {
  /// The tokens of [text].
  List<int> encode(String text);

  /// The text of [tokens].
  String decode(List<int> tokens);
}

/// Estimates how many tokens a text or a message is.
///
/// Spring AI (Java): `TokenCountEstimator` (`estimate(String)`,
/// `estimate(MediaContent)`, `estimate(Iterable<MediaContent>)`).
abstract interface class TokenCountEstimator {
  /// The tokens of [text]; 0 for `null`.
  int estimate(String? text);

  /// The tokens of [message]: its text and its files.
  int estimateMessage(Message message);

  /// The tokens of every one of [messages].
  int estimateMessages(Iterable<Message> messages);
}

/// Counts with [tokenizer]: a message's text, and each file's MIME type
/// and content (its URI, or its bytes in base64).
///
/// ```dart
/// int countTokens(String text) =>
///     TokenizerTokenCountEstimator(TokenEncoding.o200kBase).estimate(text);
/// ```
///
/// With `spring.ai.tokenizer.encoding` (`cl100k_base` or `o200k_base`)
/// the starter gives a `Tokenizer` and a `TokenCountEstimator` bean of
/// that encoding.
///
/// Spring AI (Java): `JTokkitTokenCountEstimator` (`CL100K_BASE` unless
/// given).
final class TokenizerTokenCountEstimator implements TokenCountEstimator {
  /// The estimator counting with [tokenizer].
  const TokenizerTokenCountEstimator(this.tokenizer);

  /// What counts.
  final Tokenizer tokenizer;

  @override
  int estimate(String? text) =>
      text == null ? 0 : tokenizer.encode(text).length;

  @override
  int estimateMessage(Message message) {
    var count = estimate(message.text);
    for (final media in message.media) {
      count += estimate(media.mimeType);
      if (media.uri case final uri?) {
        count += estimate('$uri');
      } else if (media.bytes case final bytes?) {
        count += estimate(base64Encode(bytes));
      }
    }
    return count;
  }

  @override
  int estimateMessages(Iterable<Message> messages) =>
      messages.fold(0, (count, message) => count + estimateMessage(message));
}
