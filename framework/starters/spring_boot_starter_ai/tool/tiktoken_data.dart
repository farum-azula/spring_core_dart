// Writes the data of OpenAI's encodings (cl100k_base, o200k_base) as Dart
// libraries the tokenizer reads, from their `.tiktoken` files:
//
//   curl -o /tmp/tiktoken/cl100k_base.tiktoken \
//     https://openaipublic.blob.core.windows.net/encodings/cl100k_base.tiktoken
//   dart run tool/tiktoken_data.dart /tmp/tiktoken/cl100k_base.tiktoken
//
// A file whose SHA-256 is not tiktoken's is refused.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;

/// The SHA-256 of each encoding's file, as tiktoken checks it
/// (`tiktoken_ext/openai_public.py`).
const _hashes = {
  'cl100k_base':
      '223921b76ee99bde995b7ff738513eef100fb51d18c93597a113bcffe865b2a7',
  'o200k_base':
      '446a9538cb6c348e3516120d7c08b09f57c36495e2acfffe59a5bf8b0cfb1a2d',
};

const _lineLength = 72;

void main(List<String> arguments) {
  if (arguments.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/tiktoken_data.dart <name>.tiktoken ...',
    );
    exitCode = 64;
    return;
  }
  for (final path in arguments) {
    final file = File(path);
    final name = file.uri.pathSegments.last.replaceFirst('.tiktoken', '');
    final expected = _hashes[name];
    if (expected == null) {
      stderr.writeln('$name: not one of ${_hashes.keys.join(', ')}');
      exitCode = 1;
      return;
    }
    final bytes = file.readAsBytesSync();
    final hash = Sha256.hex(Sha256.digest(bytes));
    if (hash != expected) {
      stderr.writeln('$name: SHA-256 $hash, tiktoken has $expected');
      exitCode = 1;
      return;
    }
    final data = _data(name, bytes);
    final out = File('lib/src/tokenizer/data/$name.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(_library(name, hash, data));
    stdout.writeln('${out.path}: ${data.length} bytes of tokens');
  }
}

/// The tokens in rank order, each its length in one byte, then its bytes.
Uint8List _data(String name, Uint8List file) {
  final out = BytesBuilder(copy: false);
  var next = 0;
  for (final line in const LineSplitter().convert(latin1.decode(file))) {
    if (line.trim().isEmpty) {
      continue;
    }
    final [token, rank] = line.split(' ');
    if (int.parse(rank) != next++) {
      throw FormatException('$name: rank $rank is out of order');
    }
    final bytes = base64Decode(token);
    if (bytes.isEmpty || bytes.length > 255) {
      throw FormatException('$name: token $rank is ${bytes.length} bytes');
    }
    out
      ..addByte(bytes.length)
      ..add(bytes);
  }
  return out.takeBytes();
}

String _library(String name, String hash, Uint8List data) {
  final camel = name.replaceAllMapped(
    RegExp('_([a-z])'),
    (m) => m[1]!.toUpperCase(),
  );
  final text = base64Encode(data);
  final lines = [
    for (var i = 0; i < text.length; i += _lineLength)
      "    '${text.substring(i, (i + _lineLength).clamp(0, text.length))}'",
  ];
  return '''
// The tokens of OpenAI's $name encoding (tiktoken, MIT License), in
// rank order: each its length in one byte, then its bytes; in base64.
// Written by tool/tiktoken_data.dart from $name.tiktoken (SHA-256
// $hash).
// Do not edit.

/// The tokens of `$name`, read by `TokenEncoding`.
const ${camel}Tokens =
${lines.join('\n')};
''';
}
