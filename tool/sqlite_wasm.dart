// SQLite as a WebAssembly module, for the browser tests: downloads
// `sqlite3.wasm` from the GitHub release of the `sqlite3` package and puts
// it where a page of the tests finds it, beside itself. The files are not
// committed (.gitignore).
//
//   dart run tool/sqlite_wasm.dart             # to every place of [places]
//   dart run tool/sqlite_wasm.dart web/        # to a directory of your own
//
// The module and the Dart code of a release belong together, so both the
// release and the SHA-256 the file must have come from the `sqlite3` package
// itself, as the packages at the directory resolved it: it lists the hashes
// of the files of its release, which its own build hook downloads. A file
// with the right hash is left alone; nothing is ever taken in its place.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// The directories with a page that opens a SQLite database.
const places = [
  'framework/starters/spring_boot_starter_data/test/sqlite/web',
  'tool/signals_checks/web',
];

const _file = 'sqlite3.wasm';

Future<void> main(List<String> args) async {
  final downloaded = <String, List<int>>{};
  for (final place in args.isEmpty ? places : args) {
    final (:release, :hash) = _module(place);
    final target = File(p.join(place, _file));
    if (target.existsSync() && _hash(target.readAsBytesSync()) == hash) {
      stdout.writeln('${target.path} is the one of $release.');
      continue;
    }
    final bytes = downloaded[hash] ??= await _download(release, hash);
    target
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    stdout.writeln('${target.path}: $release, ${bytes.length} bytes.');
  }
}

// The release of the sqlite3 package the packages at [place] use, and the
// SHA-256 of its module.
({String release, String hash}) _module(String place) {
  final hashes = File.fromUri(
    _sqlite3(place).resolve('lib/src/hook/asset_hashes.dart'),
  );
  final text = hashes.existsSync() ? hashes.readAsStringSync() : '';
  final release = RegExp("releaseTag = '([^']+)'").firstMatch(text)?[1];
  final hash = RegExp(
    "'${RegExp.escape(_file)}':\\s*'([0-9a-f]{64})'",
  ).firstMatch(text)?[1];
  if (release == null || hash == null) {
    _fail(
      '${hashes.path} does not name the release of sqlite3 and the SHA-256 '
      'of its $_file any more: see how the package lists them now.',
    );
  }
  return (release: release, hash: hash);
}

// The directory of the sqlite3 package, as the package config nearest to
// [place] says.
Uri _sqlite3(String place) {
  var directory = Directory(place).absolute;
  while (true) {
    final config = File(
      p.join(directory.path, '.dart_tool', 'package_config.json'),
    );
    if (config.existsSync()) {
      final packages =
          (jsonDecode(config.readAsStringSync()) as Map)['packages'] as List;
      for (final package in packages) {
        if (package case {
          'name': 'sqlite3',
          'rootUri': final String root,
        }) {
          return config.uri.resolve(root.endsWith('/') ? root : '$root/');
        }
      }
    }
    if (directory.path == directory.parent.path) {
      _fail(
        'No package config above $place has sqlite3: run dart pub get first.',
      );
    }
    directory = directory.parent;
  }
}

Future<List<int>> _download(String release, String hash) async {
  final address = Uri.https(
    'github.com',
    '/simolus3/sqlite3.dart/releases/download/$release/$_file',
  );
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  try {
    final request = await client.getUrl(address);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      _fail('$address answered ${response.statusCode}.');
    }
    final bytes = [await for (final chunk in response) ...chunk];
    final actual = _hash(bytes);
    if (actual != hash) {
      _fail('$address has the SHA-256 $actual, not $hash: it is not used.');
    }
    return bytes;
  } finally {
    client.close();
  }
}

String _hash(List<int> bytes) => '${sha256.convert(bytes)}';

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
