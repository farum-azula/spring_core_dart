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
/// `spring.ai.tokenizer.encoding`.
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
    final tokens = tokenizer.encode(text);
    if (tokens.length <= chunkSize) {
      final piece = _formatted(text);
      return piece.length > minChunkLengthToEmbed ? [piece] : const [];
    }
    final pieces = <String>[];
    var position = 0;
    var made = 0;
    while (position < tokens.length && made < maxNumChunks) {
      final end = math.min(position + chunkSize, tokens.length);
      final text = tokenizer.decode(tokens.sublist(position, end));
      if (text.trim().isEmpty) {
        position = end;
        continue;
      }
      final piece = end < tokens.length ? _cut(text) : text;
      final count = tokenizer.encode(piece).length;
      final pieceEnd = position + count;
      final remaining = tokens.length - pieceEnd;
      final reachedEnd =
          remaining <= 0 ||
          (remaining <= chunkSize &&
              tokenizer.decode(tokens.sublist(pieceEnd)).trim().isEmpty);
      position = reachedEnd
          ? tokens.length
          : position + math.max(1, count - chunkOverlap);
      final formatted = _formatted(piece);
      if (formatted.length > minChunkLengthToEmbed) {
        pieces.add(formatted);
      }
      made++;
    }
    if (position < tokens.length) {
      final rest = tokenizer
          .decode(tokens.sublist(position))
          .replaceAll('\n', ' ')
          .trim();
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
