// The packages written in the framework's style (docs/framework-style.md):
// those whose analysis_options.yaml includes the style's file. The tools
// that keep the style (tool/trailing_commas.dart, tool/api_docs.dart) find
// their sources here.
import 'dart:io';

import 'package_dirs.dart';

/// The analysis file a package written in the framework's style includes.
const frameworkStyle = 'docs/framework-style/analysis_options.yaml';

/// The packages of [root] written in the framework's style: those whose
/// `analysis_options.yaml` includes [frameworkStyle].
List<String> styledPackageDirs({String root = '.'}) => [
  for (final dir in packageDirs(root: root).values)
    if (_includesFrameworkStyle(File('$root/$dir/analysis_options.yaml'))) dir,
];

bool _includesFrameworkStyle(File options) =>
    options.existsSync() &&
    options.readAsLinesSync().any(
      (line) => line.startsWith('include:') && line.endsWith(frameworkStyle),
    );

/// The hand-written Dart sources of [styledPackageDirs]; with [under], only
/// those of that directory of each package (`lib`).
List<File> styledSources({String root = '.', String? under}) => [
  for (final dir in styledPackageDirs(root: root))
    if (Directory(_sourceRoot(root, dir, under)).existsSync())
      for (final entity in Directory(
        _sourceRoot(root, dir, under),
      ).listSync(recursive: true))
        if (entity is File && _isHandWritten(entity.path)) entity,
]..sort((a, b) => a.path.compareTo(b.path));

String _sourceRoot(String root, String dir, String? under) =>
    under == null ? '$root/$dir' : '$root/$dir/$under';

bool _isHandWritten(String path) =>
    path.endsWith('.dart') &&
    !path.endsWith('.spring.dart') &&
    !RegExp(r'[/\\](\.dart_tool|build|spring_gen)[/\\]').hasMatch(path);
