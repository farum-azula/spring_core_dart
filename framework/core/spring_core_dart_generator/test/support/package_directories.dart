// Packages the builders find on disk: what they read outside the inputs of
// build_runner (another package's pubspec.yaml, an asset the build does not
// see).
import 'dart:convert';
import 'dart:io';

import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:test/test.dart';

/// The directories of [packages], each by its name with its files by path,
/// and the package config that lists them: written to a temporary directory
/// that is gone after the test.
PackageDirectories packagesOnDisk(Map<String, Map<String, String>> packages) {
  final root = Directory.systemTemp.createTempSync('packages_on_disk_');
  addTearDown(() => root.deleteSync(recursive: true));
  for (final MapEntry(key: name, value: files) in packages.entries) {
    for (final MapEntry(key: path, value: text) in files.entries) {
      File('${root.path}/$name/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
  }
  File('${root.path}/.dart_tool/package_config.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        'configVersion': 2,
        'packages': [
          for (final name in packages.keys)
            {'name': name, 'rootUri': '../$name/', 'packageUri': 'lib/'},
        ],
      }),
    );
  return PackageDirectories(workingDirectory: root);
}
