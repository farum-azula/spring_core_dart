// The beans the starters register, known by name to the SpEL the build
// compiles: their `spring_metadata.json` gives each bean's type and
// conditions. A mapper's expression and a @Cacheable key call them with
// their own types; one registered under a condition is looked up when the
// expression runs; an unknown name is a build error that suggests the
// names it may mean.
import 'package:build/build.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _pubspec = '''
name: pkg
publish_to: none
environment:
  sdk: ^3.13.0
dependencies:
  spring_core_dart: any
  spring_boot_dart: any
  spring_boot_starter_cache: any
''';

const _cacheImport =
    "import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';";

const _models = '''
class Note {
  Note(this.title);
  final String title;
}

class NoteView {
  NoteView(this.title, {this.label, this.json});
  final String title;
  final String? label;
  final String? json;
}
''';

Future<({bool succeeded, String errors, String code})> _build(
  String source,
) async {
  final result = await buildPackage({
    'pubspec.yaml': _pubspec,
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$coreImport\n$_cacheImport\n$_models\n$source',
  }, proxyMode: ProxyMode.all);
  return (
    succeeded: result.succeeded,
    errors: result.errors.join('\n'),
    code: result.succeeded
        ? normalize(
            moduleText(
              result,
              AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
            ),
          )
        : '',
  );
}

void main() {
  group("a mapper's expression", () {
    test('calls an unconditional bean of the context through a field of its '
        'type, and a conditional bean of a starter through a provider looked '
        'up at the call', () async {
      final build = await _build('''
@Mapper()
abstract class NoteMapper {
  @PropertyMapping(
    target: 'label',
    expression: "@environment.getProperty('notes.label')",
  )
  @PropertyMapping(
    target: 'json',
    expression: '@jacksonJsonMapper.writeValueAsString(#note.title)',
  )
  NoteView toView(Note note);
}
''');
      expect(build.errors, isEmpty);
      expect(
        build.code,
        allOf([
          hasCode('final Environment _environment;'),
          hasCode('final ObjectProvider<ObjectMapper> _jacksonJsonMapper;'),
          hasCode("_environment.getProperty('notes.label')"),
          hasCode(
            '(_jacksonJsonMapper.getIfAvailable() ?? '
            '(throw NoSuchBeanDefinitionException.conditional( '
            "r'jacksonJsonMapper', "
            "r'@ConditionalOnMissingBean(ObjectMapper)'))) "
            '.writeValueAsString(note.title)',
          ),
          hasCode("r.dependency<Environment>(qualifier: r'environment')"),
          hasCode("r.provider<ObjectMapper>(qualifier: r'jacksonJsonMapper')"),
        ]),
      );
    });

    test('an unknown name is a build error suggesting the bean it may '
        'mean', () async {
      final build = await _build('''
@Mapper()
abstract class NoteMapper {
  @PropertyMapping(
    target: 'json',
    expression: '@jacksonJsonMaper.writeValueAsString(#note.title)',
  )
  NoteView toView(Note note);
}
''');
      expect(build.succeeded, isFalse);
      expect(
        build.errors,
        contains(
          "No bean named 'jacksonJsonMaper'; did you mean "
          "'jacksonJsonMapper'?",
        ),
      );
    });
  });

  group('the key of @Cacheable', () {
    test('calls a bean of a starter with its own type', () async {
      final build = await _build('''
@Service()
class Notes {
  @Cacheable('notes', key: '@jacksonJsonMapper.writeValueAsString(#id)')
  String find(String id) => id;

  @Cacheable('notes', key: "@environment.getProperty('notes.region')")
  String inRegion(String id) => id;
}
''');
      expect(build.errors, isEmpty);
      expect(
        build.code,
        allOf([
          hasCode(
            "(input.bean(r'jacksonJsonMapper', condition: "
            "r'@ConditionalOnMissingBean(ObjectMapper)') as ObjectMapper) "
            '.writeValueAsString(',
          ),
          hasCode(
            "(input.beans!.getBeanByName(r'environment') as Environment) "
            ".getProperty('notes.region')",
          ),
        ]),
      );
    });
  });
}
