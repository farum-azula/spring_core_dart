import 'dart:isolate';

/// The file at [path] in this package (`lib/...`, `test/...`), wherever the
/// tests run from: the package's own folder or the workspace's root.
String inPackage(String path) => Isolate.resolvePackageUriSync(
  Uri.parse('package:spring_boot_starter_ai/'),
)!.resolve('../$path').toFilePath();
