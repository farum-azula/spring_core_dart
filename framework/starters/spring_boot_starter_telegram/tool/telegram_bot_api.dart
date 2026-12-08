// The Bot API model of the starter, written from Telegram's page:
//
//   dart run tool/telegram_bot_api.dart fetch      # the page -> the snapshot
//   dart run tool/telegram_bot_api.dart generate   # the snapshot -> lib/spring_gen/telegram_bot_api/
//
// `fetch` reads https://core.telegram.org/bots/api (or `--html <file>`)
// into tool/telegram_bot_api/telegram_bot_api_<version>.json, kept in the
// repository so a new version of the API is a diff of it. `generate`
// writes the model from the newest snapshot.
import 'dart:convert';
import 'dart:io';

import 'src/telegram_bot_api_page.dart';
import 'src/telegram_bot_api_schema.dart';
import 'src/telegram_bot_api_writer.dart';

const _page = 'https://core.telegram.org/bots/api';

Future<void> main(List<String> args) async {
  final package = File.fromUri(Platform.script).parent.parent;
  final snapshots = Directory('${package.path}/tool/telegram_bot_api');
  switch (args) {
    case ['fetch', ...final rest]:
      final page = switch (rest) {
        ['--html', final path] => File(path).readAsStringSync(),
        [] => await _download(Uri.parse(_page)),
        _ => throw ArgumentError('fetch [--html <file>]'),
      };
      final schema = parseBotApiPage(page);
      snapshots.createSync(recursive: true);
      final file =
          File(
            '${snapshots.path}/telegram_bot_api_${schema.version}.json',
          )..writeAsStringSync(
            '${const JsonEncoder.withIndent('  ').convert(schema.toJson())}\n',
          );
      stdout.writeln(
        'Bot API ${schema.version} (${schema.date}): '
        '${schema.types.length} types, ${schema.methods.length} methods '
        '-> ${file.path}',
      );
    case ['generate']:
      final schema = newestSnapshot(snapshots);
      final out = Directory('${package.path}/lib/spring_gen/telegram_bot_api');
      final files = writeBotApiModel(schema);
      if (out.existsSync()) {
        out.deleteSync(recursive: true);
      }
      out.createSync(recursive: true);
      for (final MapEntry(:key, :value) in files.entries) {
        File('${out.path}/$key').writeAsStringSync(value);
      }
      stdout.writeln(
        'Bot API ${schema.version}: ${files.length} files -> ${out.path}',
      );
    default:
      stderr.writeln(
        'Usage: dart run tool/telegram_bot_api.dart fetch|generate',
      );
      exitCode = 64;
  }
}

/// The snapshot of the newest version in [snapshots].
BotApiSchema newestSnapshot(Directory snapshots) {
  final files = [
    for (final file in snapshots.listSync())
      if (file is File && file.path.endsWith('.json')) file,
  ];
  if (files.isEmpty) {
    throw StateError('No snapshot in ${snapshots.path}: run fetch first');
  }
  List<int> version(File file) => [
    for (final part in RegExp(
      r'_(\d+(?:\.\d+)*)\.json$',
    ).firstMatch(file.path)![1]!.split('.'))
      int.parse(part),
  ];
  int compare(List<int> a, List<int> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return a.length.compareTo(b.length);
  }

  files.sort((a, b) => compare(version(a), version(b)));
  return BotApiSchema.fromJson(
    jsonDecode(files.last.readAsStringSync()) as Map<String, Object?>,
  );
}

Future<String> _download(Uri uri) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('${response.statusCode} for $uri', uri: uri);
    }
    return await utf8.decodeStream(response);
  } finally {
    client.close();
  }
}
