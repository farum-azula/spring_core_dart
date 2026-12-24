// What the starter's main library imports, all the way down: pub.dev takes
// the package's platforms and its WebAssembly tag from there, so the two
// libraries that would cost them (A2UI's agent package with antlr4, the
// video player's plugin) are behind the other libraries alone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _starter = 'package:spring_boot_starter_flutter_ai';

/// Where each package's `lib/` is, from the package configuration.
final Map<String, Uri> _libraries = () {
  final config = File('.dart_tool/package_config.json').absolute;
  final json = jsonDecode(config.readAsStringSync()) as Map<String, Object?>;
  return {
    for (final package
        in (json['packages']! as List<Object?>).cast<Map<String, Object?>>())
      package['name']! as String: config.uri
          .resolve('${package['rootUri']}/')
          .resolve('${package['packageUri'] ?? 'lib/'}'),
  };
}();

// An import, an export or a part, up to its semicolon: every branch of a
// conditional one counts, so the answer holds for each platform.
final _directive = RegExp(
  r'''^(?:import|export|part)\s+(?!of\b)['"][^;]*;''',
  multiLine: true,
);
final _uri = RegExp(r'''['"]([^'"]+)['"]''');

/// The packages the library [entry] imports, directly or not. Flutter's own
/// are not walked.
Set<String> _packagesBehind(String entry) {
  final packages = <String>{};
  final seen = <Uri>{};
  final waiting = [Uri.parse(entry)];
  while (waiting.isNotEmpty) {
    final library = waiting.removeLast();
    if (!library.isScheme('package') || !seen.add(library)) {
      continue;
    }
    final package = library.pathSegments.first;
    packages.add(package);
    if (package == 'flutter') {
      continue;
    }
    final file = File.fromUri(
      _libraries[package]!.resolve(library.pathSegments.skip(1).join('/')),
    );
    for (final directive in _directive.allMatches(file.readAsStringSync())) {
      for (final uri in _uri.allMatches(directive[0]!)) {
        waiting.add(library.resolve(uri[1]!));
      }
    }
  }
  return packages;
}

void main() {
  const costly = ['a2ui_agent', 'antlr4', 'video_player'];

  test('the main library has neither the agent package nor the player', () {
    final packages = _packagesBehind(
      '$_starter/spring_boot_starter_flutter_ai.dart',
    );
    expect(packages, containsAll(['a2ui_core', 'a2ui_flutter']));
    expect(packages.intersection(costly.toSet()), isEmpty);
  });

  test('the other libraries have what each is for', () {
    expect(
      _packagesBehind('$_starter/a2ui_agent.dart'),
      containsAll(['a2ui_agent', 'antlr4']),
    );
    expect(
      _packagesBehind('$_starter/a2ui_basic_widgets.dart'),
      contains('video_player'),
    );
    expect(
      _packagesBehind('$_starter/spring_auto_configuration.dart'),
      containsAll(costly),
    );
  });
}
