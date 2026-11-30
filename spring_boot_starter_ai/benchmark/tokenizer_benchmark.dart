// How fast OpenAI's encodings are: the first use (the data read) and
// encoding a text of about 1 MB of English, code and other scripts.
//
//   dart compile exe benchmark/tokenizer_benchmark.dart -o /tmp/tokenizer
//   /tmp/tokenizer
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

void main() {
  final sample = File(
    'test/tokenizer/cl100k_base_encodings.csv',
  ).readAsStringSync();
  final text = StringBuffer();
  while (text.length < 1 << 20) {
    text.write(sample);
  }
  final input = '$text';
  for (final encoding in [TokenEncoding.cl100kBase, TokenEncoding.o200kBase]) {
    final load = Stopwatch()..start();
    encoding.encode('x');
    load.stop();
    var tokens = 0;
    final encode = Stopwatch()..start();
    for (var round = 0; round < 5; round++) {
      tokens = encoding.encode(input).length;
    }
    encode.stop();
    final perRound = encode.elapsedMicroseconds / 5;
    final mbPerSecond = input.length / perRound;
    final decode = Stopwatch()..start();
    final tokenList = encoding.encode(input);
    encode.reset();
    decode
      ..reset()
      ..start();
    encoding.decode(tokenList);
    decode.stop();
    stdout.writeln(
      '${encoding.name}: first use ${load.elapsedMilliseconds} ms; '
      '${input.length ~/ 1024} KB -> $tokens tokens in '
      '${(perRound / 1000).toStringAsFixed(1)} ms '
      '(${mbPerSecond.toStringAsFixed(1)} MB/s); '
      'decode ${decode.elapsedMilliseconds} ms',
    );
  }
}
