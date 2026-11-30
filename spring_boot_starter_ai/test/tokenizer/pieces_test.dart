// The hand-written cutters against tiktoken's patterns as Dart regular
// expressions (`\s` spelt as Unicode's White_Space, `(?i:...)` spelt
// out), on texts of the characters where they could differ: marks,
// modifier and title-case letters, other scripts' digits, the white space
// outside ASCII, apostrophes, slashes, characters outside the BMP.
import 'dart:math';

import 'package:spring_boot_starter_ai/src/tokenizer/pieces.dart';
import 'package:test/test.dart';

const _whiteSpace =
    r'\t-\r \x85\xA0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000';
const _space = '[$_whiteSpace]';
const _notSpace = '[^$_whiteSpace]';
const _punctuation = '[^$_whiteSpace\\p{L}\\p{N}]';
const _contraction =
    r"(?:'[sS\u017F]|'[tT]|'[rR][eE]|'[vV][eE]|'[mM]|'[lL][lL]|'[dD])?";

final _cl100k = RegExp(
  [
    r"'(?:[sdmtSDMT\u017F]|[lL][lL]|[vV][eE]|[rR][eE])",
    r'[^\r\n\p{L}\p{N}]?\p{L}+',
    r'\p{N}{1,3}',
    ' ?$_punctuation+[\\r\\n]*',
    '$_space+\$',
    '$_space*[\\r\\n]',
    '$_space+(?!$_notSpace)',
    _space,
  ].join('|'),
  unicode: true,
);

const _lowerAfterUpper =
    r'[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]*'
    '[\\p{Ll}\\p{Lm}\\p{Lo}\\p{M}]+$_contraction';
const _upperBeforeLower =
    r'[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]+'
    '[\\p{Ll}\\p{Lm}\\p{Lo}\\p{M}]*$_contraction';

final _o200k = RegExp(
  [
    _lowerAfterUpper,
    _upperBeforeLower,
    r'\p{N}{1,3}',
    ' ?$_punctuation+[\\r\\n/]*',
    '$_space*[\\r\\n]+',
    '$_space+(?!$_notSpace)',
    '$_space+',
  ].join('|'),
  unicode: true,
);

/// Letters of every case kind, marks, digits of other scripts, white
/// space in and outside ASCII, contractions' letters, punctuation, and
/// characters of two code units.
const _alphabet = [
  0x61, 0x5A, 0xE9, 0xDF, 0x0301, 0x02B0, 0x01C5, 0x4E2D, 0x0663, 0xB2, //
  0x216B, 0x20, 0x09, 0x0A, 0x0D, 0xA0, 0x85, 0x2003, 0x3000, 0xFEFF, //
  0x27, 0x73, 0x74, 0x6C, 0x4C, 0x76, 0x65, 0x72, 0x52, 0x45, 0x017F, //
  0x21, 0x2F, 0x2E, 0x1F600, 0x1D400, 0x31, 0x32, 0x33, 0x34, 0x0915, //
  0x093F, 0x0410, 0x0430,
];

List<(int, int)> _byPattern(RegExp pattern, String text) => [
  for (final match in pattern.allMatches(text)) (match.start, match.end),
];

List<(int, int)> _byCutter(PieceCutter cutter, String text) {
  final pieces = <(int, int)>[];
  for (var start = 0; start < text.length;) {
    final end = cutter.pieceEnd(text, start);
    pieces.add((start, end));
    start = end;
  }
  return pieces;
}

void main() {
  for (final (name, cutter, pattern) in [
    ('cl100k_base', const Cl100kPieces() as PieceCutter, _cl100k),
    ('o200k_base', const O200kPieces() as PieceCutter, _o200k),
  ]) {
    test('$name: the same pieces as the pattern', () {
      final random = Random(2026);
      for (var round = 0; round < 20000; round++) {
        final text = String.fromCharCodes([
          for (var i = random.nextInt(24) + 1; i > 0; i--)
            _alphabet[random.nextInt(_alphabet.length)],
        ]);
        expect(
          _byCutter(cutter, text),
          _byPattern(pattern, text),
          reason: '${text.runes.map((r) => r.toRadixString(16)).toList()}',
        );
      }
    });
  }
}
