// OpenAI's encodings against jtokkit's reference files (the tokens
// tiktoken gives for each text; jtokkit is Spring AI's tokenizer, MIT
// License): every text encoded to the same tokens and decoded back.
import 'dart:io';
import 'dart:math';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/token_encoding.dart'
    show encodeWithMergePath;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/package_files.dart';

/// The rows of a CSV text (RFC 4180: quoted fields may hold commas,
/// quotes doubled and new lines).
List<List<String>> _csv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"' && i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add('$field');
      field.clear();
    } else if (c == '\n') {
      row.add('$field');
      field.clear();
      rows.add(row);
      row = <String>[];
    } else if (c != '\r') {
      field.write(c);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) {
    rows.add([...row, '$field']);
  }
  return rows;
}

List<int> _tokens(String list) => [
  for (final token in list.replaceAll(RegExp(r'[\[\]\s]'), '').split(','))
    if (token.isNotEmpty) int.parse(token),
];

void main() {
  for (final (encoding, file) in [
    (TokenEncoding.cl100kBase, 'cl100k_base_encodings.csv'),
    (TokenEncoding.o200kBase, 'o200k_base_encodings.csv'),
  ]) {
    test('${encoding.name}: the reference tokens of every text', () {
      final rows = _csv(
        File(inPackage('test/tokenizer/$file')).readAsStringSync(),
      ).skip(1).toList();
      expect(rows, hasLength(greaterThan(400)));
      for (final [input, output, ...] in rows) {
        final expected = _tokens(output);
        expect(encoding.encode(input), expected, reason: input);
        expect(encoding.decode(expected), input, reason: input);
      }
    });
  }

  test('the merge of long pieces gives the tokens of the merge of short '
      'ones: the reference texts and long pieces of letters, of other '
      'scripts and of spaces', () {
    final random = Random(7);
    String letters(int length, String alphabet) => String.fromCharCodes([
      for (var i = 0; i < length; i++)
        alphabet.codeUnitAt(random.nextInt(alphabet.length)),
    ]);
    final texts = [
      letters(3000, 'abcdefghijklmnopqrstuvwxyz'),
      letters(2000, 'eeeeetaoinshrdlu'),
      letters(1500, 'абвгдежзийклмнопрстуфхцчшщ'),
      letters(1200, 'éèêëàâäôöûüçñ'),
      letters(900, '的一是不了人我在有他这中大来上'),
      ' ' * 2000,
      'a' * 4000,
      'ab' * 1500,
      'Dune ${letters(1000, 'xyz')} and ${letters(800, 'qwerty')}.',
    ];
    for (final encoding in [
      TokenEncoding.cl100kBase,
      TokenEncoding.o200kBase,
    ]) {
      final rows = _csv(
        File(inPackage('test/tokenizer/${encoding.name}_encodings.csv'))
            .readAsStringSync(),
      ).skip(1);
      for (final [input, output, ...] in rows) {
        expect(
          encodeWithMergePath(encoding, input, large: true),
          _tokens(output),
          reason: input,
        );
      }
      for (final text in texts) {
        final small = encodeWithMergePath(encoding, text, large: false);
        expect(
          encodeWithMergePath(encoding, text, large: true),
          small,
          reason: '${encoding.name}: ${text.substring(0, 20)}...',
        );
        expect(encoding.encode(text), small);
        expect(encoding.decode(small), text);
      }
    }
  });

  test('a long piece takes time in proportion to its length, not its '
      'square', () {
    final random = Random(1);
    final text = String.fromCharCodes([
      for (var i = 0; i < 320000; i++) 97 + random.nextInt(26),
    ]);
    final encoding = TokenEncoding.cl100kBase..encode('warm up');
    final watch = Stopwatch()..start();
    final tokens = encoding.encode(text);
    watch.stop();
    expect(encoding.decode(tokens), text);
    // About 19 s with the merge of short pieces.
    expect(watch.elapsed, lessThan(const Duration(seconds: 4)));
  });

  test('special tokens are text when encoded, their text when decoded', () {
    const encoding = 'Hello<|endoftext|>';
    final tokens = TokenEncoding.cl100kBase.encode(encoding);
    expect(tokens, isNot(contains(100257)));
    expect(TokenEncoding.cl100kBase.decode(tokens), encoding);
    expect(TokenEncoding.cl100kBase.decode([9906, 100257]), encoding);
    expect(
      () => TokenEncoding.cl100kBase.decode([100261]),
      throwsArgumentError,
    );
  });

  test('a token cut in a character decodes to the replacement', () {
    final tokens = TokenEncoding.cl100kBase.encode('☃');
    expect(tokens, hasLength(greaterThan(1)));
    expect(TokenEncoding.cl100kBase.decode(tokens.sublist(0, 1)), '�');
  });

  test('the estimator counts the text and the files of messages', () {
    final estimator = TokenizerTokenCountEstimator(TokenEncoding.cl100kBase);
    expect(estimator.estimate(null), 0);
    expect(estimator.estimate('Hello world!'), 3);
    final message = UserMessage(
      'Hello world!',
      media: [Media.uri('image/png', Uri.parse('https://x.test/a.png'))],
    );
    expect(
      estimator.estimateMessage(message),
      3 +
          estimator.estimate('image/png') +
          estimator.estimate('https://x.test/a.png'),
    );
    expect(
      estimator.estimateMessages([message, message]),
      2 * estimator.estimateMessage(message),
    );
  });

  test(
    'spring.ai.tokenizer.encoding gives the beans, nothing without it',
    () async {
      final runner = const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(
            springBootStarterAiCl100kTokenizerAutoConfiguration,
          )
          .withAutoConfiguration(
            springBootStarterAiO200kTokenizerAutoConfiguration,
          );
      await runner
          .withPropertyValues(['spring.ai.tokenizer.encoding=o200k_base'])
          .runAsync((context) async {
            expect(context.getBean<Tokenizer>(), same(TokenEncoding.o200kBase));
            expect(context.getBean<TokenCountEstimator>().estimate('Hi'), 1);
          });
      await runner.runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<Tokenizer>(), isEmpty);
        expect(context.getBeanNamesForType<TokenCountEstimator>(), isEmpty);
      });
    },
  );
}
