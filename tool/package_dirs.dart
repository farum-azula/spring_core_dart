// Where each package of the repository is: the libraries in
// framework/core/, the starters in framework/starters/<group>/
// (framework/starters/web, ...). The tools name a package by its name and
// find its directory here, from the pubspecs: no second list to keep.
import 'dart:io';

/// The folders that hold packages, relative to the repository's root:
/// `framework/core` and every group of `framework/starters`.
List<String> packageGroups({String root = '.'}) => [
  'framework/core',
  if (Directory('$root/framework/starters').existsSync())
    for (final group in Directory(
      '$root/framework/starters',
    ).listSync().whereType<Directory>())
      'framework/starters/${_lastSegment(group.path)}',
]..sort();

final _byRoot = <String, Map<String, String>>{};

/// The directory of the package [name], relative to [root] (the
/// repository's root): `framework/core/spring_core_dart`. A name that is no package
/// of a group (`example/server_guide`, a path already) is returned as it
/// is.
String packageDir(String name, {String root = '.'}) =>
    packageDirs(root: root)[name] ?? name;

/// Every package of a group, by name: `spring_core_dart` →
/// `framework/core/spring_core_dart`, `spring_boot_starter_web` →
/// `framework/starters/web/spring_boot_starter_web`.
Map<String, String> packageDirs({String root = '.'}) => _byRoot[root] ??= {
  for (final group in packageGroups(root: root))
    if (Directory('$root/$group').existsSync())
      for (final entity in Directory('$root/$group').listSync())
        if (entity is Directory &&
            File('${entity.path}/pubspec.yaml').existsSync())
          _lastSegment(entity.path): '$group/${_lastSegment(entity.path)}',
};

/// The package a directory of the repository is ([path] relative to the
/// root, `framework/core/spring_core_dart`): its name for a package of a group, else
/// [path] itself.
String packageOf(String path, {String root = '.'}) {
  for (final MapEntry(:key, :value) in packageDirs(root: root).entries) {
    if (path == value) {
      return key;
    }
  }
  return path;
}

String _lastSegment(String path) =>
    path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;
