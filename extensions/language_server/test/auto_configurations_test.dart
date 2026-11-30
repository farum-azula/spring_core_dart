// The auto-configuration modules of the metadata: a starter names the
// modules each of its beans is in (`modules`), an application the modules
// of its dependencies its build keeps (`autoConfigurations`). An injection
// point of the application has only the dependencies' beans of the kept
// modules; without the application's list, every bean, as before.
import 'dart:io';

import 'package:dart_spring_language_server/src/workspace.dart';
import 'package:test/test.dart';

import 'support/editor_fixture.dart';

const _forecast = '''
import 'package:spring_core_dart/spring_core_dart.dart';

abstract class Weather {}
abstract class Climate {}

@Service()
class Forecast {
  Forecast(this._weather, this._climate);

  final Weather _weather;
  final Climate _climate;
}
''';

// A bean of the starter that backs off, as an auto-configuration's does.
Map<String, Object?> _bean(String name, String type, {String? module}) => {
  'name': name,
  'type': type,
  'types': [type],
  'scope': 'singleton',
  'primary': false,
  'qualifiers': <String>[],
  'profiles': <String>[],
  'conditions': ['@ConditionalOnMissingBean()'],
  'modules': ?(module == null ? null : [module]),
  'source': 'package:starter/src/$name.dart',
  'line': 3,
  'injects': <Object?>[],
  'members': <Object?>[],
};

final List<Map<String, Object?>> _starterBeans = [
  _bean('sunnyWeather', 'Weather', module: 'sunAutoConfiguration'),
  _bean('rainyWeather', 'Weather', module: 'rainAutoConfiguration'),
  _bean('climate', 'Climate'),
];

void main() {
  late EditorFixture fixture;

  // The fixture with the application's list [kept] (`null`: none).
  String open(List<String>? kept) {
    fixture = EditorFixture.create(
      starterBeans: _starterBeans,
      appMetadata: {'autoConfigurations': ?kept},
    );
    return fixture.open('lib/forecast.dart', _forecast);
  }

  tearDown(() => fixture.dispose());

  List<String> beanProblems(String path) => [
    for (final problem in fixture.workspace.problems(path))
      if (problem.message.contains('Weather') ||
          problem.message.contains('Climate'))
        problem.message,
  ];

  test('one module in the build: its bean only, no ambiguity', () {
    final path = open(['sunAutoConfiguration']);
    expect(beanProblems(path), isEmpty);
    final ranges = fixture.workspace.definition(
      path,
      at(_forecast, 'final Weath|er _weather'),
    );
    expect(
      [for (final r in ranges) r.path.split('/').last],
      [
        'sunnyWeather.dart',
      ],
    );
  });

  test('both modules in the build: the warning names both', () {
    final path = open(['rainAutoConfiguration', 'sunAutoConfiguration']);
    final found = beanProblems(path);
    expect(found, hasLength(1));
    expect(found.single, startsWith('Several beans of type Weather'));
    expect(found.single, contains('sunnyWeather'));
    expect(found.single, contains('rainyWeather'));
  });

  test('no list (an application not built since): as before', () {
    final path = open(null);
    final found = beanProblems(path);
    expect(found, hasLength(1));
    expect(found.single, startsWith('Several beans of type Weather'));
  });

  test('no module of the type in the build: no bean; a bean of no module '
      'stays', () {
    final path = open(const []);
    expect(beanProblems(path), [
      startsWith('No bean of type Weather'),
    ]);
  });

  // Zed opens the repository: the starter's sources are in the workspace,
  // and its beans are found there; its metadata still tells their modules.
  test('the beans of a starter whose sources are open', () {
    final path = open(['sunAutoConfiguration']);
    final root = fixture.root.path;
    for (final kind in ['sunny', 'rainy']) {
      File('$root/starter/lib/src/${kind}Weather.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('''
import 'package:spring_core_dart/spring_core_dart.dart';

@Configuration()
class ${kind}Configuration {
  @Bean()
  @ConditionalOnMissingBean()
  Weather ${kind}Weather() => throw UnimplementedError();
}
''');
    }
    final workspace = SpringWorkspace(['$root/app', '$root/starter'])
      ..refresh(force: true);
    expect(
      [for (final bean in workspace.beansNamed('rainyWeather')) bean.path],
      [endsWith('starter/lib/src/rainyWeather.dart')],
    );
    expect([
      for (final problem in workspace.problems(path))
        if (problem.message.contains('Weather')) problem.message,
    ], isEmpty);
  });
}
