// A package of this repository, by name, for tests that read a starter's
// real sources: the libraries are in framework/core/, the starters in
// framework/starters/<group>/, and the tests run from the generator's folder or from
// the repository's root (the workspace run).
import 'dart:io';

/// The directory of the package [name] (`spring_boot_starter_flutter`);
/// throws when neither the generator's folder nor the working directory
/// leads to it.
Directory repositoryPackage(String name) {
  for (final root in ['../../..', '.']) {
    final folders = [
      Directory('$root/framework/core'),
      if (Directory('$root/framework/starters').existsSync())
        ...Directory('$root/framework/starters')
            .listSync()
            .whereType<Directory>(),
    ];
    for (final folder in folders) {
      final package = Directory('${folder.path}/$name');
      if (File('${package.path}/pubspec.yaml').existsSync()) {
        return package;
      }
    }
  }
  throw StateError('$name not found in this repository');
}
