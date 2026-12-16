import 'dart:convert';

import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';

/// Turns a text into a model's tokens and back.
///
/// `TokenEncoding.cl100kBase` and `TokenEncoding.o200kBase` are OpenAI's
/// encodings, `TokenEncoding.bertBaseUncased` BERT's (gte-small's); an
/// application may give its own model's (a local model's tokenizer, for
/// one).
///
/// Spring AI (Java): jtokkit's `Encoding` (`encode`, `decode`).
abstract interface class Tokenizer {
  /// The tokens of [text].
  List<int> encode(String text);

  /// The text of [tokens].
  String decode(List<int> tokens);
}

/// A [Tokenizer] that tells where in a text each of its tokens was read
/// from, and which word each is a piece of.
///
/// For a tokenizer whose [decode] does not give the text back, as BERT's
/// WordPiece, which lower-cases the text, strips its accents and drops its
/// spaces (`TokenEncoding.bertBaseUncased`): `TokenTextSplitter` then cuts
/// the text itself at the tokens' places, between words, so its pieces
/// keep the text as it was written.
///
/// ```dart
/// // 'naïve' (from 3 to 8), as the token 'naive'.
/// List<TokenOffset> offsets(OffsetTokenizer tokenizer) =>
///     tokenizer.encodeWithOffsets('A, naïve sentence.');
/// ```
///
/// Spring AI (Java): no counterpart; Hugging Face's tokenizers give
/// `offsets` and `word_ids`.
abstract interface class OffsetTokenizer implements Tokenizer {
  /// The tokens of [text], those of [encode], each with where it was read
  /// from.
  List<TokenOffset> encodeWithOffsets(String text);
}

/// A token of a text and where it was read from: the code units [start]
/// to [end] (exclusive) of the text, a piece of the text's [word].
///
/// Spring AI (Java): no counterpart.
final class TokenOffset {
  /// The [token] read from [start] to [end], a piece of [word].
  const TokenOffset(
    this.token,
    this.start,
    this.end, {
    required this.word,
  });

  /// The token's id.
  final int token;

  /// Where in the text it starts, in UTF-16 code units.
  final int start;

  /// Where in the text it ends (exclusive), in UTF-16 code units.
  final int end;

  /// The word of the text it is a piece of, counted from 0: the tokens of
  /// one word share it (`allen`, `##nl`, `##p` of `AllenNLP`). A text cut
  /// between two words is read as the same tokens again; cut between the
  /// pieces of a word, it may not be.
  final int word;

  @override
  bool operator ==(Object other) =>
      other is TokenOffset &&
      other.token == token &&
      other.start == start &&
      other.end == end &&
      other.word == word;

  @override
  int get hashCode => Object.hash(token, start, end, word);

  @override
  String toString() => 'TokenOffset($token, $start, $end, word: $word)';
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
/// With `spring.ai.tokenizer.encoding` (`cl100k_base`, `o200k_base` or
/// `bert_base_uncased`) the starter gives a `Tokenizer` and a
/// `TokenCountEstimator` bean of that encoding.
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
