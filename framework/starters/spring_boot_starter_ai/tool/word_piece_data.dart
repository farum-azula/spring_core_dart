// Writes the data of BERT's uncased WordPiece encoding (bert_base_uncased,
// the tokenizer of gte-small) as Dart libraries the tokenizer reads: the
// vocabulary, from its vocab.txt, and the character tables of BERT's
// normalizer and pre-tokenizer, from the Unicode Character Database:
//
//   curl -o /tmp/word_piece/vocab.txt \
//     https://huggingface.co/google-bert/bert-base-uncased/resolve/main/vocab.txt
//   curl -o /tmp/word_piece/UnicodeData.txt \
//     https://www.unicode.org/Public/13.0.0/ucd/UnicodeData.txt
//   dart run tool/word_piece_data.dart /tmp/word_piece/vocab.txt \
//     /tmp/word_piece/UnicodeData.txt
//
// The vocab.txt of thenlper/gte-small and of Supabase/gte-small is the same
// file. A file whose SHA-256 is not the one below is refused.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;

const _vocabularyHash =
    '07eced375cec144d27c900241f3e339478dec958f92fddbc551f295c992038a3';

const _unicodeVersion = '13.0.0';

const _unicodeDataHash =
    'bdbffbbfc8ad4d3a6d01b5891510458f3d36f7170422af4ea2bed3211a73e8bb';

const _lineLength = 72;

void main(List<String> arguments) {
  if (arguments.length != 2) {
    stderr.writeln(
      'usage: dart run tool/word_piece_data.dart <vocab.txt> '
      '<UnicodeData.txt>',
    );
    exitCode = 64;
    return;
  }
  final vocabulary = _checked(arguments[0], _vocabularyHash);
  final unicodeData = _checked(arguments[1], _unicodeDataHash);
  if (vocabulary == null || unicodeData == null) {
    exitCode = 1;
    return;
  }
  final tokens = const LineSplitter().convert(utf8.decode(vocabulary));
  if (tokens.length != 30522) {
    stderr.writeln('${arguments[0]}: ${tokens.length} tokens, not 30522');
    exitCode = 1;
    return;
  }
  _write(
    'lib/src/tokenizer/data/bert_base_uncased.dart',
    _vocabularyLibrary(utf8.encode(tokens.join('\n'))),
  );
  _write(
    'lib/src/tokenizer/data/bert_characters.dart',
    _charactersLibrary(_Characters.read(latin1.decode(unicodeData))),
  );
}

Uint8List? _checked(String path, String expected) {
  final bytes = File(path).readAsBytesSync();
  final hash = Sha256.hex(Sha256.digest(bytes));
  if (hash != expected) {
    stderr.writeln('$path: SHA-256 $hash, expected $expected');
    return null;
  }
  return bytes;
}

void _write(String path, String library) {
  final out = File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(library);
  stdout.writeln('${out.path}: ${library.length} characters');
}

/// A constant [name] of [data] in base64, its lines as the formatter
/// leaves them: on the declaration's line when it fits there.
String _constant(String name, List<int> data) {
  final text = base64Encode(data);
  if ("const $name = '$text';".length <= 80) {
    return "const $name = '$text';";
  }
  final lines = [
    for (var i = 0; i < text.length; i += _lineLength)
      "    '${text.substring(i, (i + _lineLength).clamp(0, text.length))}'",
  ];
  return 'const $name =\n${lines.join('\n')};';
}

String _vocabularyLibrary(List<int> data) =>
    '''
// The vocabulary of BERT's uncased models (google-research/bert, Apache
// License 2.0), which gte-small's tokenizer reads too: the 30,522 tokens
// in id order, one a line, in UTF-8; in base64.
// Written by tool/word_piece_data.dart from vocab.txt (SHA-256
// $_vocabularyHash).
// Do not edit.

/// The tokens of `bert_base_uncased`, read by `TokenEncoding`.
${_constant('bertBaseUncasedTokens', data)}
''';

String _charactersLibrary(_Characters characters) =>
    '''
// The characters BERT's normalizer and pre-tokenizer treat apart, from the
// Unicode Character Database $_unicodeVersion (UnicodeData.txt, SHA-256
// $_unicodeDataHash;
// Unicode License V3). Each table is unsigned LEB128 numbers in base64:
// ranges as the distance from the end of the one before and the length
// less one; mappings as the distance from the character before, then the
// characters it becomes.
// Written by tool/word_piece_data.dart. Do not edit.

/// The characters removed: categories Cc, Cf and Co but tab, new line
/// and carriage return.
${_constant('bertRemovedCharacters', _ranges(characters.removed))}

/// The characters read as a space: categories Zs, Zl and Zp, tab, new
/// line and carriage return.
${_constant('bertWhitespace', _ranges(characters.whitespace))}

/// The punctuation: categories Pc, Pd, Pe, Pf, Pi, Po and Ps, and every
/// ASCII character that is neither a letter, a digit nor a space.
${_constant('bertPunctuation', _ranges(characters.punctuation))}

/// The nonspacing marks (category Mn), which the stripping of accents
/// removes.
${_constant('bertNonspacingMarks', _ranges(characters.nonspacingMarks))}

/// Each character with a canonical decomposition (Hangul syllables
/// apart), and what is left of its full decomposition without the
/// nonspacing marks.
${_constant('bertDecompositions', _mapping(characters.decompositions))}

/// Each character with a lowercase mapping, and that character.
${_constant('bertLowercase', _mapping(characters.lowercase))}
''';

/// The ranges of the sorted characters [set], as unsigned LEB128 numbers:
/// the distance of each range's start from the end of the one before and
/// its length less one.
List<int> _ranges(List<int> set) {
  final out = BytesBuilder(copy: false);
  var previousEnd = 0;
  for (var i = 0; i < set.length;) {
    final start = set[i];
    var end = start;
    while (i + 1 < set.length && set[i + 1] == end + 1) {
      i++;
      end++;
    }
    i++;
    _leb128(out, start - previousEnd);
    _leb128(out, end - start);
    previousEnd = end;
  }
  return out.takeBytes();
}

/// [mapping] by its sorted keys, as unsigned LEB128 numbers: the distance
/// of each key from the one before, how many characters it becomes, and
/// those characters.
List<int> _mapping(Map<int, List<int>> mapping) {
  final out = BytesBuilder(copy: false);
  var previous = 0;
  for (final key in mapping.keys.toList()..sort()) {
    final value = mapping[key]!;
    _leb128(out, key - previous);
    _leb128(out, value.length);
    for (final character in value) {
      _leb128(out, character);
    }
    previous = key;
  }
  return out.takeBytes();
}

void _leb128(BytesBuilder out, int value) {
  if (value < 0) {
    throw ArgumentError.value(value, 'value', 'must not be negative');
  }
  var rest = value;
  while (rest >= 0x80) {
    out.addByte((rest & 0x7F) | 0x80);
    rest >>= 7;
  }
  out.addByte(rest);
}

/// The tables of UnicodeData.txt.
final class _Characters {
  _Characters._(
    this.removed,
    this.whitespace,
    this.punctuation,
    this.nonspacingMarks,
    this.decompositions,
    this.lowercase,
  );

  factory _Characters.read(String unicodeData) {
    final categories = <int, String>{};
    final decompositionOf = <int, List<int>>{};
    final lowercase = <int, List<int>>{};
    int? rangeStart;
    for (final line in const LineSplitter().convert(unicodeData)) {
      if (line.isEmpty) {
        continue;
      }
      final fields = line.split(';');
      final code = int.parse(fields[0], radix: 16);
      final name = fields[1];
      final category = fields[2];
      if (name.endsWith(', First>')) {
        rangeStart = code;
        continue;
      }
      if (name.endsWith(', Last>')) {
        for (var c = rangeStart!; c <= code; c++) {
          categories[c] = category;
        }
        rangeStart = null;
        continue;
      }
      categories[code] = category;
      final decomposition = fields[5];
      if (decomposition.isNotEmpty && !decomposition.startsWith('<')) {
        decompositionOf[code] = [
          for (final part in decomposition.split(' '))
            int.parse(part, radix: 16),
        ];
      }
      if (fields[13].isNotEmpty) {
        lowercase[code] = [int.parse(fields[13], radix: 16)];
      }
    }
    bool isAsciiPunctuation(int c) =>
        (c >= 33 && c <= 47) ||
        (c >= 58 && c <= 64) ||
        (c >= 91 && c <= 96) ||
        (c >= 123 && c <= 126);
    final codes = categories.keys.toList()..sort();
    List<int> where(bool Function(int code, String category) test) => [
      for (final code in codes)
        if (test(code, categories[code]!)) code,
    ];
    List<int> full(int code) => [
      for (final part in decompositionOf[code] ?? [code])
        ...(decompositionOf.containsKey(part) && part != code
            ? full(part)
            : [part]),
    ];
    return _Characters._(
      where(
        (code, category) =>
            code != 0x09 &&
            code != 0x0A &&
            code != 0x0D &&
            (category == 'Cc' || category == 'Cf' || category == 'Co'),
      ),
      where(
        (code, category) =>
            code == 0x09 ||
            code == 0x0A ||
            code == 0x0D ||
            category == 'Zs' ||
            category == 'Zl' ||
            category == 'Zp',
      ),
      where(
        (code, category) =>
            isAsciiPunctuation(code) ||
            (category.startsWith('P') && category.length == 2),
      ),
      where((code, category) => category == 'Mn'),
      {
        for (final code in decompositionOf.keys)
          code: [
            for (final part in full(code))
              if (categories[part] != 'Mn') part,
          ],
      },
      lowercase,
    );
  }

  final List<int> removed;
  final List<int> whitespace;
  final List<int> punctuation;
  final List<int> nonspacingMarks;
  final Map<int, List<int>> decompositions;
  final Map<int, List<int>> lowercase;
}
