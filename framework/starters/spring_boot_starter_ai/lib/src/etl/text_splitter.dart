import 'dart:math' as math;

import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/etl/etl.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// Splits documents into pieces a model and a vector store take.
///
/// Each piece keeps its document's metadata (without the `null` values),
/// score and, when [copyContentFormatter], content formatter, and has the
/// metadata [parentDocumentId], [chunkIndex] and [totalChunks].
///
/// Spring AI (Java): `TextSplitter` (`splitText`,
/// `copyContentFormatter`).
abstract class TextSplitter implements DocumentTransformer {
  /// A splitter.
  const TextSplitter({this.copyContentFormatter = true});

  /// The metadata key of the id of the document a piece is of.
  static const parentDocumentId = 'parent_document_id';

  /// The metadata key of a piece's place, from 0.
  static const chunkIndex = 'chunk_index';

  /// The metadata key of how many pieces its document has.
  static const totalChunks = 'total_chunks';

  /// Whether the pieces are written as their document is.
  final bool copyContentFormatter;

  /// The pieces of [text].
  List<String> splitText(String text);

  @override
  Future<List<Document>> transform(List<Document> documents) async => [
    for (final document in documents) ..._pieces(document),
  ];

  Iterable<Document> _pieces(Document document) sync* {
    final pieces = splitText(document.text);
    for (final (index, piece) in pieces.indexed) {
      yield Document(
        piece,
        metadata: {
          for (final MapEntry(:key, :value) in document.metadata.entries)
            key: ?value,
          parentDocumentId: document.id,
          chunkIndex: index,
          totalChunks: pieces.length,
        },
        score: document.score,
        contentFormatter: copyContentFormatter
            ? document.contentFormatter
            : Document.defaultContentFormatter,
      );
    }
  }
}

/// Splits documents into pieces of [chunkSize] tokens, each cut after its
/// last [punctuationMarks] past [minChunkSizeChars], the next starting
/// [chunkOverlap] tokens before its end; pieces of [minChunkLengthToEmbed]
/// characters or fewer are left out; after [maxNumChunks] pieces the rest
/// is one more piece.
///
/// The tokens are [tokenizer]'s, such as `TokenEncoding.cl100kBase`
/// (Spring AI's encoding) or the `Tokenizer` bean of
/// `spring.ai.tokenizer.encoding`. A piece is its tokens decoded; with an
/// [OffsetTokenizer] (`TokenEncoding.bertBaseUncased`, whose decoded text
/// is lower-case and without accents) it is cut from the text itself,
/// between two words, so it keeps the text as it was written.
///
/// ```dart
/// Future<List<Document>> split(List<Document> documents) => TokenTextSplitter(
///   tokenizer: TokenEncoding.cl100kBase,
///   chunkOverlap: 40,
/// ).transform(documents);
/// ```
///
/// Spring AI (Java): `TokenTextSplitter` (`chunkSize` 800, `chunkOverlap`
/// 0, `minChunkSizeChars` 350, `minChunkLengthToEmbed` 5, `maxNumChunks`
/// 10000, `keepSeparator` true, `punctuationMarks` `. ? ! \n`, the
/// `CL100K_BASE` encoding). The tokenizer is given here, so an
/// encoding's data is only in the builds that name it.
final class TokenTextSplitter extends TextSplitter {
  /// The splitter, with Spring AI's defaults, counting with [tokenizer].
  const TokenTextSplitter({
    required this.tokenizer,
    this.chunkSize = 800,
    this.chunkOverlap = 0,
    this.minChunkSizeChars = 350,
    this.minChunkLengthToEmbed = 5,
    this.maxNumChunks = 10000,
    this.keepSeparator = true,
    this.punctuationMarks = const ['.', '?', '!', '\n'],
    super.copyContentFormatter,
  });

  /// What counts the tokens.
  final Tokenizer tokenizer;

  /// The tokens of a piece.
  final int chunkSize;

  /// The tokens a piece shares with the one before it.
  final int chunkOverlap;

  /// The characters a piece has at least before it may be cut.
  final int minChunkSizeChars;

  /// The characters a piece has more than, to be kept.
  final int minChunkLengthToEmbed;

  /// The most pieces of one document before the rest is one more.
  final int maxNumChunks;

  /// Whether the new lines stay in the pieces.
  final bool keepSeparator;

  /// Where a piece may be cut, after the last of them.
  final List<String> punctuationMarks;

  @override
  List<String> splitText(String text) {
    _check();
    if (text.trim().isEmpty) {
      return const [];
    }
    final tokens = _TextTokens.of(tokenizer, text);
    if (tokens.length <= chunkSize) {
      final piece = _formatted(text);
      return piece.length > minChunkLengthToEmbed ? [piece] : const [];
    }
    final pieces = <String>[];
    var position = 0;
    var made = 0;
    while (position < tokens.length && made < maxNumChunks) {
      final end = tokens.endBefore(
        position,
        math.min(position + chunkSize, tokens.length),
      );
      final text = tokens.textOf(position, end);
      if (text.trim().isEmpty) {
        position = end;
        continue;
      }
      final piece = end < tokens.length ? _cut(text) : text;
      final count = tokens.countOf(piece, position);
      final pieceEnd = position + count;
      final remaining = tokens.length - pieceEnd;
      final reachedEnd =
          remaining <= 0 ||
          (remaining <= chunkSize && tokens.textFrom(pieceEnd).trim().isEmpty);
      position = reachedEnd
          ? tokens.length
          : tokens.startAfter(
              position + math.max(1, count - chunkOverlap),
              pieceEnd,
            );
      final formatted = _formatted(piece);
      if (formatted.length > minChunkLengthToEmbed) {
        pieces.add(formatted);
      }
      made++;
    }
    if (position < tokens.length) {
      final rest = tokens.textFrom(position).replaceAll('\n', ' ').trim();
      if (rest.length > minChunkLengthToEmbed) {
        pieces.add(rest);
      }
    }
    return pieces;
  }

  String _formatted(String piece) =>
      keepSeparator ? piece.trim() : piece.replaceAll('\n', ' ').trim();

  String _cut(String text) {
    if (text.length <= minChunkSizeChars) {
      return text;
    }
    final last = punctuationMarks.map(text.lastIndexOf).reduce(math.max);
    return last != -1 && last > minChunkSizeChars
        ? text.substring(0, last + 1)
        : text;
  }

  void _check() {
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be above 0');
    }
    if (chunkOverlap < 0 || chunkOverlap >= chunkSize) {
      throw ArgumentError.value(
        chunkOverlap,
        'chunkOverlap',
        'must be from 0 to below chunkSize',
      );
    }
    if (maxNumChunks <= 0) {
      throw ArgumentError.value(
        maxNumChunks,
        'maxNumChunks',
        'must be above 0',
      );
    }
    if (minChunkSizeChars < 0 || minChunkLengthToEmbed < 0) {
      throw ArgumentError('the minimum sizes must not be negative');
    }
    if (punctuationMarks.isEmpty) {
      throw ArgumentError.value(
        punctuationMarks,
        'punctuationMarks',
        'must not be empty',
      );
    }
  }
}

/// A text's tokens and the text of a run of them, for [TokenTextSplitter].
sealed class _TextTokens {
  _TextTokens();

  /// The tokens of [text] by [tokenizer]: cut from the text where the
  /// tokenizer says where each was read from, decoded otherwise.
  factory _TextTokens.of(Tokenizer tokenizer, String text) =>
      switch (tokenizer) {
        final OffsetTokenizer tokenizer => _TextOffsets(
          text,
          tokenizer.encodeWithOffsets(text),
        ),
        _ => _DecodedTokens(tokenizer, tokenizer.encode(text)),
      };

  /// How many tokens there are.
  int get length;

  /// The text of the tokens [start] to [end].
  String textOf(int start, int end);

  /// The text from the token [start] on.
  String textFrom(int start);

  /// The tokens of [piece], the text of some tokens from [start] on.
  int countOf(String piece, int start);

  /// Where a piece from [start] ends: [end], or before it where a piece
  /// may end.
  int endBefore(int start, int end) => end;

  /// Where the next piece starts: [next], or after it where a piece may
  /// start, [limit] at most.
  int startAfter(int next, int limit) => next;
}

/// Tokens whose pieces are decoded.
final class _DecodedTokens extends _TextTokens {
  _DecodedTokens(this._tokenizer, this._tokens);

  final Tokenizer _tokenizer;
  final List<int> _tokens;

  @override
  int get length => _tokens.length;

  @override
  String textOf(int start, int end) =>
      _tokenizer.decode(_tokens.sublist(start, end));

  @override
  String textFrom(int start) => _tokenizer.decode(_tokens.sublist(start));

  @override
  int countOf(String piece, int start) => _tokenizer.encode(piece).length;
}

/// Tokens whose pieces are cut from the text, between two words: a token
/// owns the text from the end of the one before it to its own end.
final class _TextOffsets extends _TextTokens {
  _TextOffsets(this._text, this._offsets);

  final String _text;
  final List<TokenOffset> _offsets;

  @override
  int get length => _offsets.length;

  int _boundary(int index) => switch (index) {
    0 => 0,
    _ when index == _offsets.length => _text.length,
    _ => _offsets[index - 1].end,
  };

  bool _betweenWords(int index) =>
      index == 0 ||
      index == _offsets.length ||
      _offsets[index].word != _offsets[index - 1].word;

  @override
  String textOf(int start, int end) =>
      _text.substring(_boundary(start), _boundary(end));

  @override
  String textFrom(int start) => _text.substring(_boundary(start));

  @override
  int countOf(String piece, int start) {
    final pieceEnd = _boundary(start) + piece.length;
    var end = start;
    while (end < _offsets.length && _offsets[end].end <= pieceEnd) {
      end++;
    }
    return end - start;
  }

  // A word of more than a piece's tokens is cut between its own pieces.
  @override
  int endBefore(int start, int end) {
    for (var index = end; index > start; index--) {
      if (_betweenWords(index)) {
        return index;
      }
    }
    return end;
  }

  @override
  int startAfter(int next, int limit) {
    var index = next;
    while (index < limit && !_betweenWords(index)) {
      index++;
    }
    return index;
  }
}
