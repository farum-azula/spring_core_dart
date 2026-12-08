// A package of this repository, by name, for tests that read a starter's
// real sources: the libraries are in framework/core/, the starters in
// framework/starters/, and the tests run from the generator's folder or from
// the repository's root (the workspace run).
import 'dart:io';

/// The directory of the package [name] (`spring_boot_starter_flutter`);
/// throws when neither the generator's folder nor the working directory
/// leads to it.
Directory repositoryPackage(String name) {
  for (final root in ['../../..', '.']) {
    for (final folder in ['framework/core', 'framework/starters']) {
      final package = Directory('$root/$folder/$name');
      if (File('${package.path}/pubspec.yaml').existsSync()) {
        return package;
      }
    }
  }
  throw StateError('$name not found in this repository');
}
