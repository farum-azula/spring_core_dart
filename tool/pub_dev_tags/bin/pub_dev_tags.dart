// Every package of the repository works on the six platforms and as
// WebAssembly, and pub.dev says so: it has the tags of the platforms and
// `is:wasm-ready`. What a package does not support is named, with the
// reason, in lib/exceptions.dart.
//
// pub.dev reads the tags from the imports and the pubspec, not from what
// compiles: a `dart:isolate` without a conditional import, a plugin that
// names some platforms only, or a dependency with an old `dart.library.html`
// condition takes a tag from the package and from every package over it,
// while tool/check_wasm.dart still compiles them all. This runs pub.dev's
// own tagger and fails on a missing tag, with the path of imports that
// costs it.
//
// The packages are the directories of framework/, so a new one is checked
// without being listed; the ones frozen at their last release
// (tool/version.dart) will not be published again. The Flutter ones need a Flutter SDK (`flutter pub
// get` is run in each), the Dart ones the workspace's `dart pub get`.
//
//   cd tool/pub_dev_tags && dart pub get
//   dart run bin/pub_dev_tags.dart                          # every package
//   dart run bin/pub_dev_tags.dart spring_boot_starter_ai   # some of them
import 'dart:io';

import 'package:pana/src/tag/tagger.dart';
import 'package:pub_dev_tags/exceptions.dart';
import 'package:pub_dev_tags/tag_check.dart';

import '../../package_dirs.dart';
import '../../version.dart' show frozen;

Future<void> main(List<String> arguments) async {
  final root = File.fromUri(Platform.script).parent.parent.parent.parent.path;
  final directories = packageDirs(root: root);
  final problems = unknownPackages(
    exceptions.keys,
    packages: directories.keys.toSet(),
  );
  final maintained = directories.keys.where(
    (package) => !frozen.contains(directories[package]),
  );
  for (final package in arguments.isEmpty ? maintained : arguments) {
    final directory = '$root/${packageDir(package, root: root)}';
    if (_usesFlutter(directory)) {
      await _resolve(directory);
    }
    problems.addAll(_check(package, directory));
  }
  if (problems.isNotEmpty) {
    stderr.writeln('\n${problems.join('\n\n')}');
    exit(1);
  }
}

/// Prints what [package] supports, and returns what is wrong with it.
List<String> _check(String package, String directory) {
  final tags = <String>[];
  final explanations = <Explanation>[];
  Tagger(
      directory,
      dartSdkPath: File(Platform.resolvedExecutable).parent.parent.path,
    )
    ..platformTags(tags, explanations)
    ..wasmReadyTag(tags, explanations);
  final excepted = exceptions[package] ?? const {};
  final problems = problemsOf(
    package,
    tags: tags.toSet(),
    excepted: excepted,
    whyMissing: (tag) => _whyMissing(tag, explanations),
  );
  stdout.writeln('${problems.isEmpty ? '✓' : '✗'} $package');
  for (final MapEntry(key: tag, value: reason) in excepted.entries) {
    stdout.writeln('    no $tag: $reason');
  }
  return problems;
}

String _whyMissing(String tag, List<Explanation> explanations) {
  final why = explanations.where((why) => why.tag == tag).firstOrNull;
  return why == null ? '' : '${why.finding}\n${why.explanation ?? ''}'.trim();
}

bool _usesFlutter(String directory) =>
    File('$directory/pubspec.yaml').readAsStringSync().contains('sdk: flutter');

Future<void> _resolve(String directory) async {
  final result = await Process.run(
    'flutter',
    ['pub', 'get'],
    workingDirectory: directory,
    runInShell: Platform.isWindows,
  );
  if (result.exitCode != 0) {
    stderr.writeln('flutter pub get in $directory:\n${result.stderr}');
    exit(1);
  }
}
