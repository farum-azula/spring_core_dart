// BERT's uncased WordPiece encoding (bert_base_uncased), the tokenizer of
// gte-small, the Supabase Edge Runtime's embedding model.
//
// bert_base_uncased_encodings.csv has the tokens of each of its texts as a
// Python transcription of Hugging Face tokenizers' BertNormalizer,
// BertPreTokenizer and WordPiece (the pipeline of gte-small's
// tokenizer.json) writes them, with Python's unicodedata 13.0: English,
// accented Latin, 20 other scripts, CJK, emoji, spaces, controls and
// marks, and random texts over those blocks. The other cases are checked
// by hand against the vocabulary (an id is its line in vocab.txt, from 0)
// and against transformers' own BERT tests.
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/build_switch.dart';
import '../support/csv.dart';
import '../support/package_files.dart';

void main() {
  final encoding = TokenEncoding.bertBaseUncased;

  test('bert_base_uncased: the tokens of every text of the reference file', () {
    expect(encoding.name, 'bert_base_uncased');
    final rows = csvRows(
      File(
        inPackage('test/tokenizer/bert_base_uncased_encodings.csv'),
      ).readAsStringSync(),
    ).skip(1).toList();
    expect(rows, hasLength(greaterThan(290)));
    for (final [input, output, ...] in rows) {
      expect(encoding.encode(input), csvTokens(output), reason: input);
    }
  });

  test('a word of the vocabulary is one token, lower-cased; punctuation is '
      'a token of its own', () {
    // hello , my dog is cute
    expect(encoding.encode('Hello, my dog is cute'), [
      7592,
      1010,
      2026,
      3899,
      2003,
      10140,
    ]);
    // hello , world ! ?
    expect(encoding.encode('Hello,world!?'), [7592, 1010, 2088, 999, 1029]);
    // $ 3 . 14 + 2 (ASCII symbols are punctuation to BERT)
    expect(encoding.encode(r'$3.14 + 2'), [1002, 1017, 1012, 2403, 1009, 1016]);
  });

  test('accents are stripped', () {
    // hello naive cafe
    expect(encoding.encode('Héllo naïve Café'), [7592, 15743, 7668]);
    // istanbul
    expect(encoding.encode('İstanbul'), [9960]);
  });

  test('a word out of the vocabulary is the longest pieces it starts with, '
      'the later ones marked ##', () {
    // allen ##nl ##p
    expect(encoding.encode('AllenNLP'), [5297, 20554, 2361]);
    // una ##ffa ##ble
    expect(encoding.encode('unaffable'), [14477, 20961, 3468]);
  });

  test('a CJK character is a word of its own; Hangul is read as its jamo', () {
    // ah 博 [UNK] z ##z: 推 is not in the vocabulary
    expect(encoding.encode('ah博推zz'), [6289, 1786, 100, 1062, 2480]);
    // 東 京 タ ##ワ ##ー
    expect(encoding.encode('東京タワー'), [1879, 1755, 1709, 30262, 30265]);
    // ᄒ ##ᅡ ##ᆫ ##ᄀ ##ᅮ ##ᆨ ##ᄋ ##ᅥ
    expect(encoding.encode('한국어'), [
      1469,
      30006,
      30021,
      29991,
      30014,
      30020,
      29999,
      30008,
    ]);
  });

  test('a word that no pieces make, or of over 100 characters, is [UNK]', () {
    expect(encoding.encode('x😀y'), [100]);
    expect(encoding.encode('a' * 101), [100]);
    expect(encoding.encode('a' * 100), isNot(contains(100)));
  });

  test('control and format characters are dropped; every space separates', () {
    // ab
    expect(encoding.encode('a​b'), [11113]);
    expect(encoding.encode('a\uD800b'), [11113]);
    // naive ##ly
    expect(encoding.encode('naïve­ly'), [15743, 2135]);
    // a b c d e
    expect(encoding.encode('a b\tc\nd\re'), [1037, 1038, 1039, 1040, 1041]);
    expect(encoding.encode('\u0000�\u0007'), isEmpty);
    expect(encoding.encode(''), isEmpty);
  });

  test("a special token's text is read as text; decode writes a special "
      'token as its text', () {
    // [ cl ##s ] [ sep ]
    expect(encoding.encode('[CLS] [SEP]'), [
      1031,
      18856,
      2015,
      1033,
      1031,
      19802,
      1033,
    ]);
    expect(encoding.special, {
      '[PAD]': 0,
      '[UNK]': 100,
      '[CLS]': 101,
      '[SEP]': 102,
      '[MASK]': 103,
    });
    expect(encoding.decode([101, 7592, 102]), '[CLS] hello [SEP]');
  });

  test('decode joins the pieces of a word and writes the text as '
      "transformers' decode cleans it", () {
    expect(
      encoding.decode(encoding.encode('Hello, my dog is cute!')),
      'hello, my dog is cute!',
    );
    expect(
      encoding.decode(encoding.encode("It's a dog, isn't it?")),
      "it's a dog, isn't it?",
    );
    expect(encoding.decode([5297, 20554, 2361]), 'allennlp');
    expect(() => encoding.decode([30522]), throwsArgumentError);
    expect(() => encoding.decode([-1]), throwsArgumentError);
  });

  test('each token with the characters it was read from and the word it is '
      'a piece of', () {
    final tokens = (encoding as OffsetTokenizer).encodeWithOffsets(
      'A, naïve AllenNLP sentence.',
    );
    expect(
      [for (final token in tokens) token.token],
      [1037, 1010, 15743, 5297, 20554, 2361, 6251, 1012],
    );
    expect(
      [for (final token in tokens) (token.start, token.end)],
      [(0, 1), (1, 2), (3, 8), (9, 14), (14, 16), (16, 17), (18, 26), (26, 27)],
    );
    expect([for (final token in tokens) token.word], [0, 1, 2, 3, 3, 3, 4, 5]);

    final wide = (encoding as OffsetTokenizer).encodeWithOffsets(
      'x\u{20000}y 한',
    );
    expect(
      [for (final token in wide) (token.start, token.end, token.word)],
      [(0, 1, 0), (1, 3, 1), (3, 4, 2), (5, 6, 3), (5, 6, 3), (5, 6, 3)],
    );
  });

  test('the estimator counts with it', () {
    final estimator = TokenizerTokenCountEstimator(encoding);
    expect(estimator.estimate('Hello, my dog is cute'), 6);
    expect(estimator.estimate(null), 0);
  });

  group('TokenTextSplitter on it', () {
    test('keeps the text as written and cuts between words: each piece at '
        'most chunkSize tokens, no token lost', () {
      final text = [
        for (var i = 0; i < 40; i++)
          'Ünïcode Café number $i is unaffable, naïvely AllenNLP-ish!\nNext',
      ].join(' ');
      final pieces = TokenTextSplitter(
        tokenizer: encoding,
        chunkSize: 32,
        minChunkSizeChars: 20,
        minChunkLengthToEmbed: 0,
      ).splitText(text);
      expect(pieces.length, greaterThan(5));
      for (final piece in pieces) {
        expect(text, contains(piece));
        expect(encoding.encode(piece).length, lessThanOrEqualTo(32));
      }
      expect(
        pieces.fold(0, (count, piece) => count + encoding.encode(piece).length),
        encoding.encode(text).length,
      );
    });

    test('never cuts a word between its pieces', () {
      final text = List.filled(200, 'unaffable').join(' ');
      final pieces = TokenTextSplitter(
        tokenizer: encoding,
        chunkSize: 10,
      ).splitText(text);
      expect(pieces, hasLength(67));
      expect(pieces.first, 'unaffable unaffable unaffable');
      for (final piece in pieces) {
        expect(text, contains(piece));
        expect(piece, startsWith('unaffable'));
        expect(piece, endsWith('unaffable'));
      }
    });

    test('with an overlap, a piece starts at a word too', () {
      final text = List.filled(60, 'unaffable').join(' ');
      final pieces = TokenTextSplitter(
        tokenizer: encoding,
        chunkSize: 10,
        chunkOverlap: 4,
      ).splitText(text);
      expect(pieces.length, greaterThan(20));
      for (final piece in pieces) {
        expect(piece, startsWith('unaffable'));
        expect(encoding.encode(piece).length, lessThanOrEqualTo(10));
      }
    });
  });

  test('spring.ai.tokenizer.encoding: bert_base_uncased gives the beans; the '
      'module is in the build only then', () async {
    expectBuildSwitch(
      'springBootStarterAiBertBaseUncasedTokenizerAutoConfiguration',
      'spring.ai.tokenizer.encoding',
      'bert_base_uncased',
    );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiBertBaseUncasedTokenizerAutoConfiguration,
        )
        .withPropertyValues(['spring.ai.tokenizer.encoding=bert_base_uncased'])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(context.getBean<Tokenizer>(), same(encoding));
          expect(
            context.getBean<TokenCountEstimator>().estimate(
              'Hello, my dog is cute',
            ),
            6,
          );
        });
  });
}
