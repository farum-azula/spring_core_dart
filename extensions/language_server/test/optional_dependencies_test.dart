// A starter's optional dependencies (`spring: optional_dependencies:` in
// its pubspec.yaml) are not followed, as the generator does not follow
// them: the metadata of a package the application reaches only through
// one (its beans, its properties) is not the application's, unless the
// application or another dependency that does not mark it optional
// depends on it.
import 'dart:convert';
import 'dart:io';

import 'package:dart_spring_language_server/src/metadata.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;

  void write(String path, String content) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  void metadata(String package, String property) => write(
    '$package/$metadataFile',
    jsonEncode({
      'version': 1,
      'package': package,
      'properties': [
        {'name': property, 'type': 'String', 'description': 'A key.'},
      ],
    }),
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('lsp_optional_');
    write(
      'store/pubspec.yaml',
      'name: store\n'
          'dependencies:\n  ai: any\n  spring_core_dart: any\n'
          'spring:\n  optional_dependencies:\n    - ai\n',
    );
    write(
      'ai/pubspec.yaml',
      'name: ai\ndependencies:\n  spring_core_dart: any\n',
    );
    write(
      'chat/pubspec.yaml',
      'name: chat\ndependencies:\n  ai: any\n  spring_core_dart: any\n',
    );
    write('spring_core_dart/pubspec.yaml', 'name: spring_core_dart\n');
    metadata('store', 'store.table');
    metadata('ai', 'ai.model');
    metadata('chat', 'chat.room');
    metadata('spring_core_dart', 'spring.profiles.active');
    write(
      'app/.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          for (final name in ['app', 'store', 'ai', 'chat', 'spring_core_dart'])
            {'name': name, 'rootUri': '../../$name', 'packageUri': 'lib/'},
        ],
      }),
    );
  });
  tearDown(() => root.deleteSync(recursive: true));

  Set<String> packagesOf(List<String> dependencies) {
    write(
      'app/pubspec.yaml',
      'name: app\ndependencies:\n'
          '${[for (final name in dependencies) '  $name: any\n'].join()}',
    );
    final view = MetadataStore().viewFor('${root.path}/app');
    return {for (final metadata in view.metadata) metadata.package};
  }

  test('a package reached only through an optional dependency is not the '
      "application's", () {
    expect(packagesOf(['store']), {'store', 'spring_core_dart'});
  });

  test('a direct dependency on it brings it', () {
    expect(packagesOf(['store', 'ai']), containsAll(['store', 'ai']));
  });

  test('a dependency that does not mark it optional brings it', () {
    expect(packagesOf(['store', 'chat']), containsAll(['store', 'chat', 'ai']));
  });
}
