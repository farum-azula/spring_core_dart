import 'dart:typed_data';

/// Where an encoding's pattern ends the piece of a text that starts at an
/// index: tiktoken's regular expression written out by hand, as fast as a
/// scan (a Dart `RegExp` of the same pattern is about thirty times slower
/// in a compiled application).
abstract interface class PieceCutter {
  /// The end of the piece of [text] that starts at [start].
  int pieceEnd(String text, int start);
}

/// `cl100k_base`'s pattern: `'(?i:[sdmt]|ll|ve|re)`,
/// `[^\r\n\p{L}\p{N}]?+\p{L}++`, `\p{N}{1,3}+`,
/// ` ?[^\s\p{L}\p{N}]++[\r\n]*+`, `\s++$`, `\s*[\r\n]`, `\s+(?!\S)`, `\s`.
final class Cl100kPieces implements PieceCutter {
  /// The cutter.
  const Cl100kPieces();

  @override
  int pieceEnd(String text, int start) {
    final first = _codePointAt(text, start);
    final kind = _Categories.of(first);
    if (first == _apostrophe) {
      final end = _contraction(text, start);
      if (end > 0) {
        return end;
      }
    }
    final next = start + _widthOf(first);
    if (_isPrefix(first, kind) &&
        next < text.length &&
        _Categories.of(_codePointAt(text, next)) & _letter != 0) {
      return _run(text, next, _letter);
    }
    if (kind & _letter != 0) {
      return _run(text, start, _letter);
    }
    if (kind & _number != 0) {
      return _run(text, start, _number, most: 3);
    }
    final punctuation = _punctuationStart(text, start, first, kind);
    if (punctuation >= 0) {
      return _newLinesAfter(text, _punctuationEnd(text, punctuation));
    }
    final spaceEnd = _run(text, start, _space);
    if (spaceEnd == text.length) {
      return spaceEnd;
    }
    final newLine = _lastNewLine(text, start, spaceEnd);
    if (newLine >= 0) {
      return newLine + 1;
    }
    return spaceEnd - start >= 2 ? spaceEnd - 1 : start + 1;
  }

  /// `'(?i:[sdmt]|ll|ve|re)`: its end, or 0.
  static int _contraction(String text, int start) {
    if (start + 1 >= text.length) {
      return 0;
    }
    final second = text.codeUnitAt(start + 1);
    if (_isOneLetterContraction(second)) {
      return start + 2;
    }
    return start + 2 < text.length &&
            _isTwoLetterContraction(second, text.codeUnitAt(start + 2))
        ? start + 3
        : 0;
  }
}

/// `o200k_base`'s pattern:
/// `[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]*[\p{Ll}\p{Lm}\p{Lo}\p{M}]+`
/// and `[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]+[\p{Ll}\p{Lm}\p{Lo}\p{M}]*`
/// (each with `(?i:'s|'t|'re|'ve|'m|'ll|'d)?`), `\p{N}{1,3}`,
/// ` ?[^\s\p{L}\p{N}]+[\r\n/]*`, `\s*[\r\n]+`, `\s+(?!\S)`, `\s+`.
final class O200kPieces implements PieceCutter {
  /// The cutter.
  const O200kPieces();

  @override
  int pieceEnd(String text, int start) {
    final first = _codePointAt(text, start);
    final kind = _Categories.of(first);
    final next = start + _widthOf(first);
    final prefixed = _isPrefix(first, kind) && next < text.length;
    for (final words in const [_lowerAfterUpper, _upperBeforeLower]) {
      var end = prefixed ? words(text, next) : -1;
      if (end < 0) {
        end = words(text, start);
      }
      if (end >= 0) {
        return _contraction(text, end);
      }
    }
    if (kind & _number != 0) {
      return _run(text, start, _number, most: 3);
    }
    final punctuation = _punctuationStart(text, start, first, kind);
    if (punctuation >= 0) {
      return _newLinesAfter(
        text,
        _punctuationEnd(text, punctuation),
        slash: true,
      );
    }
    final spaceEnd = _run(text, start, _space);
    final newLine = _lastNewLine(text, start, spaceEnd);
    if (newLine >= 0) {
      return newLine + 1;
    }
    if (spaceEnd < text.length && spaceEnd - start >= 2) {
      return spaceEnd - 1;
    }
    return spaceEnd;
  }

  /// `[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]*[\p{Ll}\p{Lm}\p{Lo}\p{M}]+` from
  /// [start]: its end, or -1. The first run gives back what the second
  /// needs, from its end, as a regular expression backtracks.
  static int _lowerAfterUpper(String text, int start) {
    if (start >= text.length) {
      return -1;
    }
    var at = _run(text, start, _cased);
    while (true) {
      if (at < text.length &&
          _Categories.of(_codePointAt(text, at)) & _uncased != 0) {
        return _run(text, at, _uncased);
      }
      if (at == start) {
        return -1;
      }
      at = _previous(text, at);
    }
  }

  /// `[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]+[\p{Ll}\p{Lm}\p{Lo}\p{M}]*` from
  /// [start]: its end, or -1.
  static int _upperBeforeLower(String text, int start) {
    if (start >= text.length) {
      return -1;
    }
    final cased = _run(text, start, _cased);
    return cased == start ? -1 : _run(text, cased, _uncased);
  }

  /// [end] with `(?i:'s|'t|'re|'ve|'m|'ll|'d)` after it, when there is
  /// one.
  static int _contraction(String text, int end) {
    if (end + 1 >= text.length || text.codeUnitAt(end) != _apostrophe) {
      return end;
    }
    final second = text.codeUnitAt(end + 1);
    if (_isOneLetterContraction(second)) {
      return end + 2;
    }
    return end + 2 < text.length &&
            _isTwoLetterContraction(second, text.codeUnitAt(end + 2))
        ? end + 3
        : end;
  }
}

// The Unicode categories of a code point, as bits.
const _upper = 1; // Lu
const _lower = 2; // Ll
const _title = 4; // Lt
const _modifier = 8; // Lm
const _otherLetter = 16; // Lo
const _mark = 32; // M
const _number = 64; // N
const _space = 128; // White_Space
const int _letter = _upper | _lower | _title | _modifier | _otherLetter;
const int _cased = _upper | _title | _modifier | _otherLetter | _mark;
const int _uncased = _lower | _modifier | _otherLetter | _mark;

const _apostrophe = 0x27;
const _cr = 0x0D;
const _lf = 0x0A;
const _slash = 0x2F;
const _longS = 0x017F;

/// The categories of code points: a table for ASCII, the others read once
/// from Dart's Unicode data (a `RegExp` of the category) and kept.
abstract final class _Categories {
  static final Uint8List _ascii = () {
    final table = Uint8List(0x80);
    for (var c = 0; c < 0x80; c++) {
      table[c] = switch (c) {
        >= 0x09 && <= 0x0D || 0x20 => _space,
        >= 0x30 && <= 0x39 => _number,
        >= 0x41 && <= 0x5A => _upper,
        >= 0x61 && <= 0x7A => _lower,
        _ => 0,
      };
    }
    return table;
  }();

  static final _known = <int, int>{};

  static final List<(RegExp, int)> _tests = [
    for (final (category, bit) in const [
      ('Lu', _upper),
      ('Ll', _lower),
      ('Lt', _title),
      ('Lm', _modifier),
      ('Lo', _otherLetter),
      ('M', _mark),
      ('N', _number),
    ])
      (RegExp('^\\p{$category}\$', unicode: true), bit),
  ];

  static int of(int codePoint) => codePoint < 0x80
      ? _ascii[codePoint]
      : _known[codePoint] ??= _read(codePoint);

  static int _read(int codePoint) {
    final char = String.fromCharCode(codePoint);
    var bits = _isWhiteSpace(codePoint) ? _space : 0;
    for (final (test, bit) in _tests) {
      if (test.hasMatch(char)) {
        bits |= bit;
      }
    }
    return bits;
  }

  /// Unicode's White_Space beyond ASCII (Rust's `\s`, which tiktoken's
  /// pattern means).
  static bool _isWhiteSpace(int c) =>
      c == 0x85 ||
      c == 0xA0 ||
      c == 0x1680 ||
      (c >= 0x2000 && c <= 0x200A) ||
      c == 0x2028 ||
      c == 0x2029 ||
      c == 0x202F ||
      c == 0x205F ||
      c == 0x3000;
}

int _codePointAt(String text, int at) {
  final unit = text.codeUnitAt(at);
  if (unit & 0xFC00 == 0xD800 && at + 1 < text.length) {
    final low = text.codeUnitAt(at + 1);
    if (low & 0xFC00 == 0xDC00) {
      return 0x10000 + ((unit & 0x3FF) << 10) + (low & 0x3FF);
    }
  }
  return unit;
}

int _widthOf(int codePoint) => codePoint > 0xFFFF ? 2 : 1;

int _previous(String text, int at) =>
    at >= 2 &&
        text.codeUnitAt(at - 1) & 0xFC00 == 0xDC00 &&
        text.codeUnitAt(at - 2) & 0xFC00 == 0xD800
    ? at - 2
    : at - 1;

/// `[^\r\n\p{L}\p{N}]`: what may come before a word.
bool _isPrefix(int codePoint, int kind) =>
    kind & (_letter | _number) == 0 && codePoint != _cr && codePoint != _lf;

/// `[^\s\p{L}\p{N}]`.
bool _isPunctuation(int kind) => kind & (_letter | _number | _space) == 0;

/// The end of the run from [start] of the code points of [kinds], at most
/// [most] of them (-1: no limit).
int _run(String text, int start, int kinds, {int most = -1}) {
  var at = start;
  var count = 0;
  while (at < text.length && count != most) {
    final unit = text.codeUnitAt(at);
    final codePoint = unit < 0x80 ? unit : _codePointAt(text, at);
    if (_Categories.of(codePoint) & kinds == 0) {
      break;
    }
    at += _widthOf(codePoint);
    count++;
  }
  return at;
}

/// The end of the run of `[^\s\p{L}\p{N}]` from [start].
int _punctuationEnd(String text, int start) {
  var at = start;
  while (at < text.length) {
    final codePoint = _codePointAt(text, at);
    if (!_isPunctuation(_Categories.of(codePoint))) {
      break;
    }
    at += _widthOf(codePoint);
  }
  return at;
}

/// ` ?[^\s\p{L}\p{N}]`: where the punctuation starts, or -1.
int _punctuationStart(String text, int start, int first, int kind) {
  if (_isPunctuation(kind)) {
    return start;
  }
  if (first == 0x20 &&
      start + 1 < text.length &&
      _isPunctuation(_Categories.of(_codePointAt(text, start + 1)))) {
    return start + 1;
  }
  return -1;
}

/// [at] after the `\r` and `\n` (and `/` when [slash]) that follow it.
int _newLinesAfter(String text, int at, {bool slash = false}) {
  var end = at;
  while (end < text.length) {
    final unit = text.codeUnitAt(end);
    if (unit != _cr && unit != _lf && !(slash && unit == _slash)) {
      break;
    }
    end++;
  }
  return end;
}

/// The last `\r` or `\n` from [start] to before [end], or -1.
int _lastNewLine(String text, int start, int end) {
  for (var at = end - 1; at >= start; at--) {
    final unit = text.codeUnitAt(at);
    if (unit == _cr || unit == _lf) {
      return at;
    }
  }
  return -1;
}

/// `s`, `d`, `m`, `t` in any case (and U+017F, the long s, which folds
/// to `s`).
bool _isOneLetterContraction(int unit) => switch (unit | 0x20) {
  0x73 || 0x64 || 0x6D || 0x74 => unit < 0x80,
  _ => unit == _longS,
};

/// `ll`, `ve`, `re` in any case.
bool _isTwoLetterContraction(int second, int third) {
  if (second >= 0x80 || third >= 0x80) {
    return false;
  }
  final last = third | 0x20;
  return switch (second | 0x20) {
    0x6C => last == 0x6C,
    0x76 || 0x72 => last == 0x65,
    _ => false,
  };
}
