import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/tokenizer/data/cl100k_base.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/data/o200k_base.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/pieces.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// One of OpenAI's byte-pair encodings, as tiktoken reads it: the text cut
/// into pieces by the encoding's pattern, each piece's UTF-8 bytes merged
/// by the ranks of its tokens. The same tokens as tiktoken's for every
/// text of jtokkit's reference files.
///
/// Only the encodings an application names are in its build: each is
/// about 1 MB (`cl100k_base`) or 2 MB (`o200k_base`) of data, read on the
/// first [encode] or [decode].
///
/// A special token's text (`<|endoftext|>`) is read as text; [decode]
/// writes a special token's id as its text.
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
/// and `O200K_BASE`, which throws on a special token's text.
final class TokenEncoding implements Tokenizer {
  TokenEncoding._(this.name, this._pieces, this._data, this.special);

  /// `cl100k_base`: GPT-4's and GPT-3.5's encoding, and Spring AI's
  /// default.
  static final cl100kBase = TokenEncoding._(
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

  /// `o200k_base`: the encoding of GPT-4o and the models after it.
  static final o200kBase = TokenEncoding._(
    'o200k_base',
    const O200kPieces(),
    o200kBaseTokens,
    const {'<|endoftext|>': 199999, '<|endofprompt|>': 200018},
  );

  /// The encoding's name, such as `cl100k_base`.
  final String name;

  /// The special tokens' texts and ids.
  final Map<String, int> special;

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

  @override
  String toString() => 'TokenEncoding($name)';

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
}) => encoding._encode(text, large);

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
