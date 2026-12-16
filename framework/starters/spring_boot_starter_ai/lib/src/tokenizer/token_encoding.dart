import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/tokenizer/data/bert_base_uncased.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/data/cl100k_base.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/data/o200k_base.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/pieces.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/word_piece.dart';

/// A model's encoding: OpenAI's byte-pair encodings and BERT's WordPiece,
/// each a [Tokenizer] with its [name] and its [special] tokens.
///
/// Only the encodings an application names are in its build: each is
/// about 1 MB (`cl100k_base`), 2 MB (`o200k_base`) or 340 KB
/// (`bert_base_uncased`) of data, read on the first [encode] or [decode].
///
/// A special token's text (`<|endoftext|>`, `[SEP]`) is read as text;
/// [decode] writes a special token's id as its text.
///
/// ```dart
/// // 'Hello world!' again.
/// String roundTrip(String text) {
///   final tokens = TokenEncoding.o200kBase.encode(text);
///   return TokenEncoding.o200kBase.decode(tokens);
/// }
/// ```
///
/// Spring AI (Java): jtokkit's `Encoding` of `EncodingType.CL100K_BASE`
/// and `O200K_BASE`, which throws on a special token's text; jtokkit has
/// no WordPiece.
sealed class TokenEncoding implements Tokenizer {
  TokenEncoding._(this.name, this.special);

  /// `cl100k_base`: GPT-4's and GPT-3.5's encoding, and Spring AI's
  /// default. The same tokens as tiktoken's for every text of jtokkit's
  /// reference files.
  static final TokenEncoding cl100kBase = _BytePairEncoding(
    'cl100k_base',
    const Cl100kPieces(),
    cl100kBaseTokens,
    const {
      '<|endoftext|>': 100257,
      '<|fim_prefix|>': 100258,
      '<|fim_middle|>': 100259,
      '<|fim_suffix|>': 100260,
      '<|endofprompt|>': 100276,
    },
  );

  /// `o200k_base`: the encoding of GPT-4o and the models after it. The
  /// same tokens as tiktoken's for every text of jtokkit's reference
  /// files.
  static final TokenEncoding o200kBase = _BytePairEncoding(
    'o200k_base',
    const O200kPieces(),
    o200kBaseTokens,
    const {'<|endoftext|>': 199999, '<|endofprompt|>': 200018},
  );

  /// `bert_base_uncased`: the WordPiece encoding of BERT's uncased
  /// vocabulary (30,522 tokens), which gte-small reads, the Supabase Edge
  /// Runtime's embedding model, and other BERT models of that vocabulary.
  /// The text is cleaned, its CJK characters made words of their own,
  /// its accents stripped and its letters lower-cased, then cut into
  /// words at spaces and punctuation; a word is the longest pieces of the
  /// vocabulary it starts with (`una`, `##ffa`, `##ble`), or `[UNK]`.
  /// Its tokens are those of Hugging Face's tokenizers without the
  /// `[CLS]` and `[SEP]` a model adds, with the characters of Unicode
  /// 13.0. [decode] cannot give the text back (it is lower-case, without
  /// accents, its spaces made one); the encoding is an [OffsetTokenizer],
  /// so `TokenTextSplitter` cuts the text itself.
  static final TokenEncoding bertBaseUncased = _WordPieceEncoding(
    WordPiece('bert_base_uncased', bertBaseUncasedTokens),
    const {
      '[PAD]': 0,
      '[UNK]': 100,
      '[CLS]': 101,
      '[SEP]': 102,
      '[MASK]': 103,
    },
  );

  /// The encoding's name, such as `cl100k_base`.
  final String name;

  /// The special tokens' texts and ids.
  final Map<String, int> special;

  @override
  String toString() => 'TokenEncoding($name)';
}

/// One of OpenAI's byte-pair encodings, as tiktoken reads it: the text cut
/// into pieces by the encoding's pattern, each piece's UTF-8 bytes merged
/// by the ranks of its tokens.
final class _BytePairEncoding extends TokenEncoding {
  _BytePairEncoding(super.name, this._pieces, this._data, super.special)
    : super._();

  final PieceCutter _pieces;
  final String _data;

  late final _Ranks _ranks = _Ranks.of(base64Decode(_data));
  late final Map<int, String> _specialTexts = {
    for (final MapEntry(:key, :value) in special.entries) value: key,
  };

  @override
  List<int> encode(String text) => _encode(text, null);

  // The tokens of [text], each piece merged by the path of long pieces
  // (large: true), of short ones (false), or of its length (null).
  List<int> _encode(String text, bool? large) {
    final ranks = _ranks;
    final tokens = <int>[];
    for (var start = 0; start < text.length;) {
      final end = _pieces.pieceEnd(text, start);
      final piece = _bytesOf(text.substring(start, end));
      start = end;
      if (ranks.rankOf(piece) case final rank?) {
        tokens.add(rank);
      } else if (large ?? piece.length > _Ranks.largePiece) {
        ranks.mergeLarge(piece, tokens);
      } else {
        ranks.merge(piece, tokens);
      }
    }
    return tokens;
  }

  @override
  String decode(List<int> tokens) {
    final ranks = _ranks;
    final bytes = BytesBuilder(copy: false);
    for (final token in tokens) {
      if (token >= 0 && token < ranks.tokens.length) {
        bytes.add(ranks.tokens[token].codeUnits);
      } else if (_specialTexts[token] case final text?) {
        bytes.add(utf8.encode(text));
      } else {
        throw ArgumentError.value(token, 'tokens', 'not a token of $name');
      }
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  }

  /// [text]'s UTF-8 bytes as a string of one character a byte.
  static String _bytesOf(String text) {
    for (var i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) > 0x7F) {
        return String.fromCharCodes(utf8.encode(text));
      }
    }
    return text;
  }
}

/// The tokens of [text] in [encoding], every piece merged by the path of
/// long pieces when [large], of short ones otherwise, whatever its length.
/// Both give the same tokens; the tests check it. Not exported.
List<int> encodeWithMergePath(
  TokenEncoding encoding,
  String text, {
  required bool large,
}) => (encoding as _BytePairEncoding)._encode(text, large);

/// BERT's WordPiece encoding of a vocabulary.
final class _WordPieceEncoding extends TokenEncoding
    implements OffsetTokenizer {
  _WordPieceEncoding(this._wordPiece, Map<String, int> special)
    : super._(_wordPiece.name, special);

  final WordPiece _wordPiece;

  @override
  List<int> encode(String text) => _wordPiece.encode(text);

  @override
  List<TokenOffset> encodeWithOffsets(String text) =>
      _wordPiece.encodeWithOffsets(text);

  @override
  String decode(List<int> tokens) => _wordPiece.decode(tokens);
}

/// The tokens of an encoding, each a string of one character a byte, and
/// their ranks.
final class _Ranks {
  _Ranks(this.tokens, this._ranks);

  factory _Ranks.of(Uint8List data) {
    final tokens = <String>[];
    final ranks = <String, int>{};
    for (var at = 0; at < data.length;) {
      final end = at + 1 + data[at];
      final token = String.fromCharCodes(data, at + 1, end);
      ranks[token] = tokens.length;
      tokens.add(token);
      at = end;
    }
    return _Ranks(tokens, ranks);
  }

  static const _none = 0x7FFFFFFF;

  /// The length in bytes over which a piece is merged by [mergeLarge]
  /// (jtokkit's `TokenEncoderLarge` takes over at 500 bytes too).
  static const largePiece = 500;

  // A heap key's rank is above this factor, its part's start below it
  // (exact in a JavaScript number: ranks are under 2^18).
  static const _keyFactor = 0x100000000;

  final List<String> tokens;
  final Map<String, int> _ranks;

  int? rankOf(String bytes) => _ranks[bytes];

  /// Adds the tokens of [piece] to [out], its bytes merged pair by pair,
  /// the lowest rank first (tiktoken's `byte_pair_encode`).
  void merge(String piece, List<int> out) {
    final length = piece.length;
    if (length == 1) {
      out.add(_ranks[piece]!);
      return;
    }
    final starts = Int32List(length + 1);
    final ranks = Int32List(length + 1);
    var parts = length + 1;
    var lowest = _none;
    var lowestAt = -1;
    for (var i = 0; i < length - 1; i++) {
      final rank = _ranks[piece.substring(i, i + 2)] ?? _none;
      if (rank < lowest) {
        lowest = rank;
        lowestAt = i;
      }
      starts[i] = i;
      ranks[i] = rank;
    }
    starts[length - 1] = length - 1;
    ranks[length - 1] = _none;
    starts[length] = length;
    ranks[length] = _none;

    int rankAfterMerge(int i) => i + 3 < parts
        ? _ranks[piece.substring(starts[i], starts[i + 3])] ?? _none
        : _none;

    while (lowest != _none) {
      final i = lowestAt;
      if (i > 0) {
        ranks[i - 1] = rankAfterMerge(i - 1);
      }
      ranks[i] = rankAfterMerge(i);
      starts.setRange(i + 1, parts - 1, starts, i + 2);
      ranks.setRange(i + 1, parts - 1, ranks, i + 2);
      parts--;
      lowest = _none;
      for (var j = 0; j < parts - 1; j++) {
        if (ranks[j] < lowest) {
          lowest = ranks[j];
          lowestAt = j;
        }
      }
    }
    for (var j = 0; j < parts - 1; j++) {
      out.add(_ranks[piece.substring(starts[j], starts[j + 1])]!);
    }
  }

  /// The tokens [merge] gives, in time in proportion to the piece's
  /// length times its logarithm, for a long piece: the parts are a linked
  /// list, the ranks of their pairs in a heap ordered by rank, then by
  /// place (the lowest rank, the leftmost first, as [merge] picks), and a
  /// pair that a merge changed is pushed again, its old entry skipped
  /// when it comes out.
  void mergeLarge(String piece, List<int> out) {
    final length = piece.length;
    // By the start of each part: where the next part starts (length for
    // the last, -1 once merged into the part before), where the previous
    // one starts, and the rank of the pair the part starts.
    final next = Int32List(length);
    final previous = Int32List(length);
    final ranks = Int32List(length);
    final heap = _KeyHeap();
    for (var i = 0; i < length; i++) {
      next[i] = i + 1;
      previous[i] = i - 1;
    }
    for (var i = 0; i < length - 1; i++) {
      final rank = ranks[i] = _ranks[piece.substring(i, i + 2)] ?? _none;
      if (rank != _none) {
        heap.push(rank * _keyFactor + i);
      }
    }
    ranks[length - 1] = _none;
    while (heap.isNotEmpty) {
      final key = heap.pop();
      final rank = key ~/ _keyFactor;
      final i = key - rank * _keyFactor;
      if (next[i] < 0 || ranks[i] != rank) {
        continue;
      }
      final merged = next[i];
      final after = next[merged];
      next[i] = after;
      next[merged] = -1;
      if (after < length) {
        previous[after] = i;
        final pair = ranks[i] =
            _ranks[piece.substring(i, next[after])] ?? _none;
        if (pair != _none) {
          heap.push(pair * _keyFactor + i);
        }
      } else {
        ranks[i] = _none;
      }
      if (i > 0) {
        final before = previous[i];
        final pair = ranks[before] =
            _ranks[piece.substring(before, after)] ?? _none;
        if (pair != _none) {
          heap.push(pair * _keyFactor + before);
        }
      }
    }
    for (var i = 0; i < length; i = next[i]) {
      out.add(_ranks[piece.substring(i, next[i])]!);
    }
  }
}

/// A binary min-heap of integer keys.
final class _KeyHeap {
  final _keys = <int>[];

  bool get isNotEmpty => _keys.isNotEmpty;

  void push(int key) {
    final keys = _keys..add(key);
    var at = keys.length - 1;
    while (at > 0) {
      final parent = (at - 1) >> 1;
      if (keys[parent] <= key) {
        break;
      }
      keys[at] = keys[parent];
      at = parent;
    }
    keys[at] = key;
  }

  int pop() {
    final keys = _keys;
    final top = keys.first;
    final last = keys.removeLast();
    final length = keys.length;
    if (length > 0) {
      var at = 0;
      while (true) {
        var child = 2 * at + 1;
        if (child >= length) {
          break;
        }
        if (child + 1 < length && keys[child + 1] < keys[child]) {
          child++;
        }
        if (keys[child] >= last) {
          break;
        }
        keys[at] = keys[child];
        at = child;
      }
      keys[at] = last;
    }
    return top;
  }
}
