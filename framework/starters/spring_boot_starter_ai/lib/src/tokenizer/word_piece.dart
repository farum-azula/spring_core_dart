import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/tokenizer/data/bert_characters.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// BERT's WordPiece tokenizer on a vocabulary, as Hugging Face's
/// tokenizers runs it for an uncased model (`BertNormalizer`,
/// `BertPreTokenizer`, `WordPiece`): the text cleaned (control and format
/// characters dropped, every space a space), each CJK character a word of
/// its own, accents stripped (the canonical decomposition without its
/// nonspacing marks; a Hangul syllable becomes its jamo), lower-cased; cut
/// into words at the spaces, each punctuation character a word; each word
/// the longest pieces of the vocabulary it starts with, the later ones
/// marked `##`, or `[UNK]` when no pieces make it or it is over 100
/// characters.
///
/// The characters are those of Unicode 13.0 (`bert_characters.dart`).
/// Not exported: `TokenEncoding.bertBaseUncased` is the encoding.
final class WordPiece {
  /// The tokenizer [name] of a vocabulary given as its tokens in id order,
  /// one a line, UTF-8 in base64; its unknown word is [unknown].
  WordPiece(this.name, this._data, {this.unknown = '[UNK]'});

  /// The longest word read by pieces; a longer one is [unknown].
  static const maxWordLength = 100;

  /// The encoding's name, in errors.
  final String name;

  /// The token of a word no pieces make.
  final String unknown;

  final String _data;

  late final _Vocabulary _vocabulary = _Vocabulary.of(
    _data,
    unknown: unknown,
  );

  /// The tokens of [text].
  List<int> encode(String text) => [
    for (final token in encodeWithOffsets(text)) token.token,
  ];

  /// The tokens of [text], each with where it was read from.
  List<TokenOffset> encodeWithOffsets(String text) {
    final normalized = _Normalized.of(text);
    final vocabulary = _vocabulary;
    final tokens = <TokenOffset>[];
    var word = 0;
    for (final (start, end) in normalized.words()) {
      vocabulary.addPieces(normalized, start, end, word++, tokens);
    }
    return tokens;
  }

  /// The text of [tokens]: the pieces of a word joined, the words apart,
  /// and the spaces before punctuation and contractions taken out, as
  /// transformers' `decode` cleans them up.
  String decode(List<int> tokens) {
    final words = _vocabulary.tokens;
    final text = StringBuffer();
    for (final (index, id) in tokens.indexed) {
      if (id < 0 || id >= words.length) {
        throw ArgumentError.value(id, 'tokens', 'not a token of $name');
      }
      final token = words[id];
      if (index == 0) {
        text.write(token);
      } else if (token.startsWith('##')) {
        text.write(token.substring(2));
      } else {
        text
          ..write(' ')
          ..write(token);
      }
    }
    var result = '$text';
    for (final (dirty, clean) in _cleanUp) {
      result = result.replaceAll(dirty, clean);
    }
    return result;
  }

  static const _cleanUp = [
    (' .', '.'),
    (' ?', '?'),
    (' !', '!'),
    (' ,', ','),
    (" ' ", "'"),
    (" n't", "n't"),
    (" 'm", "'m"),
    (" 's", "'s"),
    (" 've", "'ve"),
    (" 're", "'re"),
  ];
}

/// The tokens of a vocabulary and their ids.
final class _Vocabulary {
  _Vocabulary(this.tokens, this._ids, this._unknown, this._longest);

  factory _Vocabulary.of(String data, {required String unknown}) {
    final tokens = utf8.decode(base64Decode(data)).split('\n');
    final ids = <String, int>{};
    var longest = 0;
    for (final (id, token) in tokens.indexed) {
      ids[token] = id;
      final length = token.runes.length - (token.startsWith('##') ? 2 : 0);
      if (length > longest) {
        longest = length;
      }
    }
    return _Vocabulary(tokens, ids, ids[unknown]!, longest);
  }

  final List<String> tokens;
  final Map<String, int> _ids;
  final int _unknown;

  // The characters of the longest token, `##` left out: no piece is
  // longer.
  final int _longest;

  /// Adds the pieces of the word of [normalized]'s characters [start] to
  /// [end] (exclusive), the [word]th, to [out].
  void addPieces(
    _Normalized normalized,
    int start,
    int end,
    int word,
    List<TokenOffset> out,
  ) {
    final characters = normalized.characters;
    if (end - start > WordPiece.maxWordLength) {
      out.add(normalized.offset(_unknown, start, end, word));
      return;
    }
    final first = out.length;
    for (var at = start; at < end;) {
      int? found;
      var pieceEnd = end - at > _longest ? at + _longest : end;
      for (; pieceEnd > at; pieceEnd--) {
        final piece = String.fromCharCodes(characters, at, pieceEnd);
        if (_ids[at == start ? piece : '##$piece'] case final id?) {
          found = id;
          break;
        }
      }
      if (found == null) {
        out
          ..removeRange(first, out.length)
          ..add(normalized.offset(_unknown, start, end, word));
        return;
      }
      out.add(normalized.offset(found, at, pieceEnd, word));
      at = pieceEnd;
    }
  }
}

/// A text as BERT's normalizer writes it: its characters (code points),
/// and where in the text each was read from.
final class _Normalized {
  _Normalized(this.characters, this._starts, this._ends);

  factory _Normalized.of(String text) {
    final characters = <int>[];
    final starts = <int>[];
    final ends = <int>[];
    void add(int character, int start, int end) {
      characters.add(character);
      starts.add(start);
      ends.add(end);
    }

    for (var at = 0; at < text.length;) {
      final start = at;
      var character = text.codeUnitAt(at++);
      if (character < 0x80) {
        if (character >= 0x41 && character <= 0x5A) {
          add(character + 0x20, start, at);
        } else if (character == 0x09 ||
            character == 0x0A ||
            character == 0x0D ||
            character == 0x20) {
          add(_space, start, at);
        } else if (character >= 0x20 && character != 0x7F) {
          add(character, start, at);
        }
        continue;
      }
      if (character >= 0xD800 && character <= 0xDBFF && at < text.length) {
        final low = text.codeUnitAt(at);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          character = 0x10000 + ((character - 0xD800) << 10) + (low - 0xDC00);
          at++;
        }
      }
      // A lone surrogate is no character: the reference reads text that
      // has none (Rust's strings), its replacement being dropped too.
      if ((character >= 0xD800 && character <= 0xDFFF) ||
          character == 0xFFFD ||
          _removed.contains(character)) {
        continue;
      }
      if (_whitespace.contains(character)) {
        add(_space, start, at);
      } else if (_isCjk(character)) {
        add(_space, start, at);
        _addStripped(character, start, at, add);
        add(_space, start, at);
      } else {
        _addStripped(character, start, at, add);
      }
    }
    return _Normalized(characters, starts, ends);
  }

  static const _space = 0x20;

  final List<int> characters;
  final List<int> _starts;
  final List<int> _ends;

  /// The words: the runs of characters between spaces, each punctuation
  /// character a word of its own; each as its first character and the
  /// one after its last.
  Iterable<(int, int)> words() sync* {
    var start = -1;
    for (var at = 0; at < characters.length; at++) {
      final character = characters[at];
      if (character == _space) {
        if (start >= 0) {
          yield (start, at);
          start = -1;
        }
      } else if (_isPunctuation(character)) {
        if (start >= 0) {
          yield (start, at);
          start = -1;
        }
        yield (at, at + 1);
      } else if (start < 0) {
        start = at;
      }
    }
    if (start >= 0) {
      yield (start, characters.length);
    }
  }

  /// [token] of the characters [start] to [end] (exclusive), a piece of
  /// [word], with the place in the text they were read from.
  TokenOffset offset(int token, int start, int end, int word) =>
      TokenOffset(token, _starts[start], _ends[end - 1], word: word);

  // Adds [character] without its accents, lower-cased: its canonical
  // decomposition (a Hangul syllable's jamo) without the nonspacing marks.
  static void _addStripped(
    int character,
    int start,
    int end,
    void Function(int character, int start, int end) add,
  ) {
    if (character >= _hangulFirst && character <= _hangulLast) {
      final index = character - _hangulFirst;
      add(0x1100 + index ~/ 588, start, end);
      add(0x1161 + (index % 588) ~/ 28, start, end);
      if (index % 28 != 0) {
        add(0x11A7 + index % 28, start, end);
      }
      return;
    }
    if (_decompositions[character] case final parts?) {
      for (final part in parts) {
        add(_lowercase[part] ?? part, start, end);
      }
    } else if (!_nonspacingMarks.contains(character)) {
      add(_lowercase[character] ?? character, start, end);
    }
  }

  static const _hangulFirst = 0xAC00;
  static const _hangulLast = 0xD7A3;

  // BERT's CJK characters (Hugging Face tokenizers' `is_chinese_char`).
  static bool _isCjk(int c) =>
      (c >= 0x4E00 && c <= 0x9FFF) ||
      (c >= 0x3400 && c <= 0x4DBF) ||
      (c >= 0x20000 && c <= 0x2A6DF) ||
      (c >= 0x2A700 && c <= 0x2B73F) ||
      (c >= 0x2B740 && c <= 0x2B81F) ||
      (c >= 0x2B920 && c <= 0x2CEAF) ||
      (c >= 0xF900 && c <= 0xFAFF) ||
      (c >= 0x2F800 && c <= 0x2FA1F);

  static bool _isPunctuation(int c) => c < 0x80
      ? (c >= 33 && c <= 47) ||
            (c >= 58 && c <= 64) ||
            (c >= 91 && c <= 96) ||
            (c >= 123 && c <= 126)
      : _punctuation.contains(c);
}

final _removed = _Ranges.of(bertRemovedCharacters);
final _whitespace = _Ranges.of(bertWhitespace);
final _punctuation = _Ranges.of(bertPunctuation);
final _nonspacingMarks = _Ranges.of(bertNonspacingMarks);
final Map<int, List<int>> _decompositions = _mapping(bertDecompositions);
final Map<int, int> _lowercase = {
  for (final MapEntry(:key, :value) in _mapping(bertLowercase).entries)
    key: value.single,
};

/// Ranges of characters, each its first and its last, in order.
final class _Ranges {
  _Ranges(this._bounds);

  factory _Ranges.of(String data) {
    final numbers = _Leb128(base64Decode(data));
    final bounds = <int>[];
    var end = 0;
    while (numbers.hasMore) {
      final start = end + numbers.next();
      end = start + numbers.next();
      bounds
        ..add(start)
        ..add(end);
    }
    return _Ranges(Int32List.fromList(bounds));
  }

  final Int32List _bounds;

  bool contains(int character) {
    var low = 0;
    var high = _bounds.length ~/ 2 - 1;
    while (low <= high) {
      final middle = (low + high) >> 1;
      if (character < _bounds[2 * middle]) {
        high = middle - 1;
      } else if (character > _bounds[2 * middle + 1]) {
        low = middle + 1;
      } else {
        return true;
      }
    }
    return false;
  }
}

Map<int, List<int>> _mapping(String data) {
  final numbers = _Leb128(base64Decode(data));
  final mapping = <int, List<int>>{};
  var key = 0;
  while (numbers.hasMore) {
    key += numbers.next();
    mapping[key] = List.generate(numbers.next(), (_) => numbers.next());
  }
  return mapping;
}

/// Unsigned LEB128 numbers.
final class _Leb128 {
  _Leb128(this._bytes);

  final Uint8List _bytes;
  var _at = 0;

  bool get hasMore => _at < _bytes.length;

  int next() {
    var value = 0;
    var shift = 0;
    while (true) {
      final byte = _bytes[_at++];
      value |= (byte & 0x7F) << shift;
      if (byte < 0x80) {
        return value;
      }
      shift += 7;
    }
  }
}
