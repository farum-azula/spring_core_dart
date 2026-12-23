// lib/spring_gen/spring_metadata.json: properties, beans, profiles, hints.
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';

import 'package:test/test.dart';

import '../support/spring_metadata.dart';

void main() {
  group('properties', () {
    late Map<String, Object?> json;

    setUpAll(() async {
      json = (await runMetadataBuilder({'lib/shop.dart': shopProperties}))
          .json!;
    });

    test('names are kebab case under the prefix, with type and docs', () {
      final property = namedEntry(json, 'properties', 'app.shop.display-name');
      expect(property['type'], 'String');
      expect(property['description'], 'The name shown in the title bar.');
      expect(property['default'], 'Shop');
      expect(property['deprecated'], isNull);
      expect(property['source'], 'package:pkg/shop.dart');
      expect(property['class'], 'ShopProperties');
      expect(property['line'], isA<int>());
    });

    test('literal defaults', () {
      Object? default_(String name) =>
          namedEntry(json, 'properties', 'app.shop.$name')['default'];
      expect(default_('max-items'), 10);
      expect(default_('rate'), 1.5);
      expect(default_('open'), true);
      expect(default_('timeout'), '3s');
      expect(default_('mode'), 'fast-mode');
      expect(default_('tags'), <Object?>[]);
    });

    test('defaults of named constants and of a product of integers; an '
        "enum constant's trailing _ left out", () {
      Object? default_(String name) =>
          namedEntry(json, 'properties', 'app.shop.$name')['default'];
      expect(default_('batch'), 25);
      expect(default_('calls'), 40);
      expect(default_('own-limit'), 7);
      expect(default_('wait'), '2m');
      expect(default_('idle'), '0s');
      expect(default_('catalog'), 'books');
      expect(default_('max-request-size'), 16777216);
      expect(default_('unknown'), isNull);
      expect(default_('on-limit'), 'throw');
      expect(namedEntry(json, 'hints', 'app.shop.on-limit')['values'], [
        {'value': 'throw', 'description': 'Ends the loop.'},
        {'value': 'return-error', 'description': null},
      ]);
    });

    test('@Deprecated gives the message', () {
      expect(
        namedEntry(json, 'properties', 'app.shop.title')['deprecated'],
        'Use displayName.',
      );
    });

    test('nested classes, lists and maps', () {
      final names = [for (final p in entriesOf(json, 'properties')) p['name']];
      expect(
        names,
        containsAll([
          'app.shop.pool.size',
          'app.shop.pool.mode',
          'app.shop.routes[*].path',
          'app.shop.by-host.*.path',
          'app.shop.tags',
          'app.shop.labels.*',
        ]),
      );
      // A map of plain values is described by its entries; a list of plain
      // values stays one property (a comma list binds there).
      expect(
        namedEntry(json, 'properties', 'app.shop.labels.*')['type'],
        'String',
      );
      expect(names, isNot(contains('app.shop.labels')));
      expect(
        namedEntry(json, 'properties', 'app.shop.tags')['type'],
        'List<String>',
      );
      // Final fields are not bound.
      expect(names, isNot(contains('app.shop.fixed')));
    });

    test('a nested value of several constructors: its unnamed '
        "constructor's parameters", () {
      final type = namedEntry(json, 'properties', 'app.shop.format.type');
      expect(type['type'], 'String');
      expect(type['description'], '`text` or `json`.');
      expect(
        [for (final p in entriesOf(json, 'properties')) p['name']],
        contains('app.shop.format.schema-name'),
      );
    });

    test('a value class of the same package with nothing to bind is one '
        'property', () {
      final heaviest = namedEntry(json, 'properties', 'app.shop.heaviest');
      expect(heaviest['type'], 'Weight');
      expect(heaviest['description'], 'The heaviest parcel.');
      expect(
        [for (final p in entriesOf(json, 'properties')) p['name']],
        isNot(contains(startsWith('app.shop.heaviest.'))),
      );
    });

    test('constructor binding reads the parameters', () {
      final url = namedEntry(json, 'properties', 'db.url');
      expect(url['description'], 'The URL of the database.');
      expect(namedEntry(json, 'properties', 'db.max-size')['default'], 10);
    });

    test('enum properties get hints with the constants', () {
      final hint = namedEntry(json, 'hints', 'app.shop.mode');
      expect(hint['values'], [
        {'value': 'fast-mode', 'description': 'Fast and loose.'},
        {'value': 'slow', 'description': null},
      ]);
      expect(
        entriesOf(json, 'hints').map((h) => h['name']),
        contains('app.shop.pool.mode'),
      );
    });

    test('properties are sorted by name', () {
      final names = [
        for (final p in entriesOf(json, 'properties')) '${p['name']}',
      ];
      expect(names, [...names]..sort());
    });
  });

  test('the locations are listed with the class that reads them', () async {
    final run = await runMetadataBuilder({
      'lib/shop.dart':
          '''
$metadataHeader
class ModelProperties implements ResourceLocation {
  @override
  String location = '';

  @override
  String? sha256;

  Duration timeout = const Duration(seconds: 1);
}

class Catalogs {
  List<ResourceLocation> remote = [];
}

@ConfigurationProperties('app.shop')
class ShopProperties {
  ResourceLocation? logo;
  Map<String, ModelProperties> models = {};
  Catalogs catalogs = Catalogs();
  String location = '';
}
''',
    });
    expect(run.json!['locations'], [
      {'name': 'app.shop.catalogs.remote[*]', 'class': 'ShopProperties'},
      {'name': 'app.shop.logo', 'class': 'ShopProperties'},
      {'name': 'app.shop.models.*', 'class': 'ShopProperties'},
    ]);
  });

  test('an immutable class with a final collection has the parameters of its '
      'constructor', () async {
    final run = await runMetadataBuilder({
      'lib/shop.dart':
          '''
$metadataHeader
class Server {
  const Server({this.host = 'localhost', this.port = 80, this.tags = const []});
  const Server.local() : this(host: 'localhost');
  final String host;
  final int port;
  final List<String> tags;
}

@ConfigurationProperties('app.shop')
class ShopProperties {
  Server server = const Server();
}
''',
    });
    expect(
      [
        for (final property in entriesOf(run.json!, 'properties'))
          property['name'],
      ],
      ['app.shop.server.host', 'app.shop.server.port', 'app.shop.server.tags'],
    );
  });

  test('a final collection is a property: the binder fills it', () async {
    final run = await runMetadataBuilder({
      'lib/shop.dart':
          '''
$metadataHeader
class Registry {
  final Map<String, String> entries = {};
  final List<String> names = [];
  final String id = 'x';
}

@ConfigurationProperties('app.shop')
class ShopProperties {
  Registry registry = Registry();
  final Set<String> tags = {};
  final int size = 1;
}
''',
    });
    expect(
      [
        for (final property in entriesOf(run.json!, 'properties'))
          property['name'],
      ],
      [
        'app.shop.registry.entries.*',
        'app.shop.registry.names',
        'app.shop.tags',
      ],
    );
  });

  group('beans', () {
    const beans =
        '''
$metadataHeader
abstract class Catalog {}

@Service()
class DbCatalog implements Catalog {
  final List<String> titles = [];
  double get total => 0;
  void add(String title, {int count = 1}) {}
  void drop([int? index]) {}
  String _hidden() => '';
}

@Component()
@Primary()
@Profile(['!test', 'dev'])
@Scope('prototype')
@Qualifier('main')
@ConditionalOnProperty('app.basket.enabled')
class Basket {
  Basket(this.catalog, @Qualifier('special') this.other);
  final Catalog catalog;
  final Catalog other;
}

@Configuration()
class Config {
  @Bean()
  @Profile(['prod'])
  Clock clock() => Clock();
}

class Clock {}
''';

    late Map<String, Object?> json;

    setUpAll(() async {
      json = (await runMetadataBuilder({'lib/beans.dart': beans})).json!;
    });

    test('a component lists its types, scope, profiles and conditions', () {
      final bean = namedEntry(json, 'beans', 'basket');
      expect(bean['type'], 'Basket');
      expect(bean['types'], ['Basket']);
      expect(bean['scope'], 'prototype');
      expect(bean['primary'], true);
      expect(bean['qualifiers'], ['main']);
      expect(bean['profiles'], ['!test', 'dev']);
      expect(bean['conditions'], [
        "@ConditionalOnProperty('app.basket.enabled')",
      ]);
      expect(bean['source'], 'package:pkg/beans.dart');
      expect(bean['line'], isA<int>());
    });

    test('all assignable types', () {
      expect(namedEntry(json, 'beans', 'dbCatalog')['types'], [
        'DbCatalog',
        'Catalog',
      ]);
    });

    test('injection points', () {
      expect(namedEntry(json, 'beans', 'basket')['injects'], [
        {'parameter': 'catalog', 'type': 'Catalog', 'qualifier': null},
        {'parameter': 'other', 'type': 'Catalog', 'qualifier': 'special'},
      ]);
    });

    test('a @Bean method is a bean', () {
      final bean = namedEntry(json, 'beans', 'clock');
      expect(bean['type'], 'Clock');
      expect(bean['profiles'], ['prod']);
    });

    test('members: getters, fields and methods with parameters', () {
      final members = {
        for (final m in entriesOf(
          namedEntry(json, 'beans', 'dbCatalog'),
          'members',
        ))
          m['name']: m,
      };
      expect(members['total'], {
        'name': 'total',
        'kind': 'getter',
        'type': 'double',
      });
      expect(members['titles']!['kind'], 'field');
      expect(members['add'], {
        'name': 'add',
        'kind': 'method',
        'type': 'void',
        'parameters': ['String title', '{int count}'],
      });
      expect(members['drop']!['parameters'], ['[int? index]']);
      expect(members, isNot(contains('_hidden')));
      expect(members, isNot(contains('hashCode')));
    });

    test('profiles are collected from the beans', () {
      expect(json['profiles'], ['dev', 'prod', 'test']);
    });
  });

  group('profiles from files', () {
    test('application-<profile> files name profiles', () async {
      final result = await runMetadataBuilder({
        'lib/a.dart': '$metadataHeader\n@Component()\nclass A {}\n',
        'lib/resources/application.yml': 'a: 1',
        'lib/resources/application-cloud.yml': 'a: 2',
        'lib/resources/application-local.properties': 'a=3',
      });
      expect(result.json!['profiles'], ['cloud', 'local']);
    });
  });

  group('hand-written BeanDefinitions', () {
    test('an auto-configuration is read with types and conditions', () async {
      final result = await runMetadataBuilder({
        'lib/auto.dart': '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

abstract class Engine {}
class Diesel implements Engine {}

const _on = [
  ConditionGroup('pkg#Auto', [
    ConditionalOnProperty('engine.enabled', matchIfMissing: true),
  ]),
];

final auto = <BeanDefinition<Object>>[
  BeanDefinition<Diesel>(
    name: 'diesel',
    source: 'pkg#Auto',
    primary: true,
    qualifiers: {'main'},
    conditions: _on,
    create: (_) => Diesel(),
  ),
];
''',
      });
      final bean = namedEntry(result.json!, 'beans', 'diesel');
      expect(bean['types'], ['Diesel', 'Engine']);
      expect(bean['primary'], true);
      expect(bean['qualifiers'], ['main']);
      expect(bean['scope'], 'singleton');
      expect(bean['conditions'], [
        "@ConditionalOnProperty('engine.enabled', matchIfMissing: true)",
      ]);
      expect(bean['source'], 'package:pkg/auto.dart');
    });
  });

  group('auto-configuration modules', () {
    group("a starter's beans name the modules they are in", () {
      late Map<String, Object?> json;

      setUpAll(() async {
        json = (await runMetadataBuilder(_weatherStarter('pkg'))).json!;
      });

      List<Object?>? modulesOf(String bean) =>
          namedEntry(json, 'beans', bean)['modules'] as List<Object?>?;

      test('a hand-written BeanDefinition of a module', () {
        expect(modulesOf('forecast'), ['weatherAutoConfiguration']);
      });

      test('one a function the module calls returns', () {
        expect(modulesOf('alert'), ['weatherAutoConfiguration']);
      });

      test('the beans of a scan the module imports, a nested scan too', () {
        expect(modulesOf('sunnyWeather'), ['sunAutoConfiguration']);
        expect(modulesOf('sunConfiguration'), ['sunAutoConfiguration']);
        expect(modulesOf('uvIndex'), ['sunAutoConfiguration']);
      });

      test('a scan two modules reach, one through a variable it reads', () {
        expect(modulesOf('rainyWeather'), [
          'rainAutoConfiguration',
          'stormAutoConfiguration',
        ]);
      });

      test('a bean no module holds has no modules key', () {
        expect(
          namedEntry(json, 'beans', 'clock').containsKey('modules'),
          false,
        );
      });

      test('modules comes after conditions', () {
        final keys = namedEntry(json, 'beans', 'sunnyWeather').keys.toList();
        expect(keys.indexOf('modules'), keys.indexOf('conditions') + 1);
      });

      test('a package without @SpringBootApplication lists no build', () {
        expect(json.containsKey('autoConfigurations'), false);
      });
    });

    group("an application lists its dependencies' modules in its build", () {
      Future<Object?> built(String? configuration) async {
        final result = await runMetadataBuilder(
          {
            'pubspec.yaml': 'name: app\ndependencies:\n  weather: any\n',
            'lib/main.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
''',
            'lib/resources/application.yml': ?configuration,
          },
          package: 'app',
          dependencies: {'weather': _weatherStarter('weather')},
        );
        return result.json!['autoConfigurations'];
      }

      test('by the build switches of the configuration', () async {
        expect(await built('weather:\n  kind: sun\n'), [
          'radarAutoConfiguration',
          'sunAutoConfiguration',
          'weatherAutoConfiguration',
        ]);
      });

      test('a list of names', () async {
        expect(
          await built(
            'weather:\n  kind: [rain, storm]\n  radar:\n    enabled: false\n',
          ),
          [
            'rainAutoConfiguration',
            'stormAutoConfiguration',
            'weatherAutoConfiguration',
          ],
        );
      });

      test(
        'nothing set: the modules always built and those of debug builds',
        () async {
          expect(await built(null), [
            'radarAutoConfiguration',
            'weatherAutoConfiguration',
          ]);
        },
      );

      test('none without a starter, after the profiles', () async {
        final result = await runMetadataBuilder({
          'pubspec.yaml': 'name: pkg\n',
          'lib/main.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
''',
        });
        expect(result.json!['autoConfigurations'], isEmpty);
        final keys = result.json!.keys.toList();
        expect(
          keys.indexOf('autoConfigurations'),
          keys.indexOf('profiles') + 1,
        );
      });
    });
  });

  group('annotations', () {
    test('@Range, @WarnValues and @PropertyValues make hint parts', () async {
      final result = await runMetadataBuilder({
        'lib/tls.dart':
            '''
$metadataHeader
enum Tls {
  /// Checks certificates.
  verify,

  /// Skips the checks.
  insecureMode,
}

@ConfigurationProperties('net')
class NetProperties {
  /// The port.
  @Range(0, 65535)
  @WarnValues([22, 25], 'Blocked by browsers.')
  int port = 80;

  Tls tls = Tls.verify;

  /// A pattern flavour.
  @PropertyValues(['plain', 'json'])
  String format = 'plain';

  @WarnValues([Tls.insecureMode], 'No certificate checks.')
  Tls fallback = Tls.verify;

  Map<String, Tls> perHost = {};

  @Range(1, 9)
  List<int> levels = [];
}
''',
      });
      final json = result.json!;
      expect(namedEntry(json, 'hints', 'net.port'), {
        'name': 'net.port',
        'range': [0, 65535],
        'warn': [
          {
            'values': [22, 25],
            'message': 'Blocked by browsers.',
          },
        ],
      });
      expect(namedEntry(json, 'hints', 'net.tls')['values'], [
        {'value': 'verify', 'description': 'Checks certificates.'},
        {'value': 'insecure-mode', 'description': 'Skips the checks.'},
      ]);
      expect(namedEntry(json, 'hints', 'net.format')['values'], [
        {'value': 'plain', 'description': null},
        {'value': 'json', 'description': null},
      ]);
      expect(namedEntry(json, 'hints', 'net.fallback')['warn'], [
        {
          'values': ['insecure-mode'],
          'message': 'No certificate checks.',
        },
      ]);
      expect(
        namedEntry(json, 'hints', 'net.per-host.*')['values'],
        hasLength(2),
      );
      expect(namedEntry(json, 'hints', 'net.levels[*]')['range'], [1, 9]);
    });

    test('a hand-written additional file is not read', () async {
      final result = await runMetadataBuilder({
        'lib/shop.dart': shopProperties,
        'spring_metadata_additional.json': jsonEncode({
          'properties': [
            {'name': 'by.hand', 'type': 'String'},
          ],
        }),
      });
      final names = [
        for (final p in entriesOf(result.json!, 'properties')) p['name'],
      ];
      expect(names, isNot(contains('by.hand')));
    });
  });

  group('format', () {
    test('nothing is written for a package without Spring code', () async {
      final result = await runMetadataBuilder({'lib/a.dart': 'class A {}'});
      expect(result.json, isNull);
    });

    test(
      'top-level keys in order, version 1, pretty and deterministic',
      () async {
        final sources = {'lib/shop.dart': shopProperties};
        final first = await runMetadataBuilder(sources);
        final second = await runMetadataBuilder(sources);
        expect(first.text, second.text);
        expect(first.json!.keys, [
          'version',
          'package',
          'properties',
          'hints',
          'beans',
          'profiles',
        ]);
        expect(first.json!['version'], 1);
        expect(first.json!['package'], 'pkg');
        expect(
          first.text,
          startsWith('{\n  "version": 1,\n  "package": "pkg",'),
        );
        expect(first.text, endsWith('}\n'));
      },
    );

    test('a property has the keys of the contract in order', () async {
      final result = await runMetadataBuilder({
        'lib/shop.dart': shopProperties,
      });
      expect(entriesOf(result.json!, 'properties').first.keys, [
        'name',
        'type',
        'description',
        'default',
        'deprecated',
        'source',
        'line',
        'class',
      ]);
    });
  });

  group('keys read without @ConfigurationProperties', () {
    const source =
        '''
$metadataHeader
/// The shop's mailer.
@Component()
class Mailer {
  Mailer(@Value(r'\${mail.host:localhost}') String host);

  /// The sender shown on mails.
  @Value(r'\${mail.sender}')
  late String sender;
}

/// Sends the newsletter.
@Component()
@ConditionalOnProperty('shop.newsletter.enabled')
class Newsletter {}

@Component()
@ConditionalOnBooleanProperty.names(['a', 'b'], prefix: 'shop.flags')
class Flags {}

@ConfigurationProperties('mail')
class MailProperties {
  /// Bound by the class, so this description wins.
  String host = 'smtp';
}
''';

    late Map<String, Object?> json;

    setUpAll(() async {
      json = (await runMetadataBuilder({'lib/mail.dart': source})).json!;
    });

    test('@Value placeholders become String properties', () {
      final sender = namedEntry(json, 'properties', 'mail.sender');
      expect(sender['type'], 'String');
      expect(sender['description'], isNull);
      expect(sender['class'], 'Mailer');
    });

    test('a key bound by a class keeps the class description', () {
      final names = [for (final p in entriesOf(json, 'properties')) p['name']];
      expect(names, contains('mail.host'));
      // `mail.host` is bound by MailProperties, which wins.
      expect(
        namedEntry(json, 'properties', 'mail.host')['description'],
        'Bound by the class, so this description wins.',
      );
    });

    test('@ConditionalOnProperty names, without a description', () {
      final property = namedEntry(
        json,
        'properties',
        'shop.newsletter.enabled',
      );
      expect(property['type'], 'String');
      expect(property['description'], isNull);
    });

    test('the boolean condition gives bool and applies the prefix', () {
      expect(namedEntry(json, 'properties', 'shop.flags.a')['type'], 'bool');
      expect(namedEntry(json, 'properties', 'shop.flags.b')['type'], 'bool');
    });
  });
}

// A weather starter [package]: a module of every build with hand-written
// beans (one from a function), a module per kind of weather on
// `weather.kind` importing the scan of its folder (the sun's with a nested
// scan, the storm's reaching the rain's through a variable), a radar in
// debug builds unless switched off, and a bean of no module. The scans'
// generated modules are not built.
Map<String, String> _weatherStarter(String package) {
  String scan(String name) =>
      '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:$package/spring_gen/src/$name.spring.dart';

@ComponentScan()
final BeanModule ${name.split('/').last}Beans = \$${name.split('/').last}Beans;
''';
  String kind(String name) =>
      '''
@AutoConfigurationModule(
  build: AutoConfigurationBuild.named(
    'weather.kind',
    '$name',
    whenMissing: BuildInclusion.never,
  ),
)''';
  return {
    'pubspec.yaml': 'name: $package\n',
    'lib/spring_auto_configuration.dart':
        '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:$package/src/forecast.dart';
import 'package:$package/src/radar/radar.dart';
import 'package:$package/src/rain/rain.dart';
import 'package:$package/src/sun/sun.dart';

const _source = 'package:$package/spring_auto_configuration.dart';

@AutoConfigurationModule()
final BeanModule weatherAutoConfiguration = BeanModule(
  'weatherAutoConfiguration',
  [
    BeanDefinition<Forecast>(
      name: 'forecast',
      source: _source,
      create: (r) => Forecast(),
    ),
    ..._alerts(),
  ],
);

List<BeanDefinition<Object>> _alerts() => [
  BeanDefinition<Alert>(name: 'alert', source: _source, create: (r) => Alert()),
];

${kind('sun')}
final BeanModule sunAutoConfiguration = BeanModule(
  'sunAutoConfiguration',
  const [],
  imports: [sunBeans],
);

${kind('rain')}
final BeanModule rainAutoConfiguration = BeanModule(
  'rainAutoConfiguration',
  const [],
  imports: [rainBeans],
);

${kind('storm')}
final BeanModule stormAutoConfiguration = BeanModule(
  'stormAutoConfiguration',
  const [],
  imports: [_storms],
);

final BeanModule _storms = BeanModule('storms', const [], imports: [rainBeans]);

@AutoConfigurationModule(
  build: AutoConfigurationBuild('weather.radar.enabled'),
)
final BeanModule radarAutoConfiguration = BeanModule(
  'radarAutoConfiguration',
  const [],
  imports: [radarBeans],
);
''',
    'lib/src/forecast.dart':
        '''
$metadataHeader
abstract class Weather {}

class Forecast {}

class Alert {}

@Component()
class Clock {}
''',
    'lib/src/sun/sun.dart': scan('sun/sun'),
    'lib/src/sun/sun_configuration.dart':
        '''
$metadataHeader
import 'package:$package/src/forecast.dart';

class SunnyWeather implements Weather {}

@Configuration()
class SunConfiguration {
  @Bean()
  @ConditionalOnMissingBean()
  Weather sunnyWeather() => SunnyWeather();
}
''',
    'lib/src/sun/uv/uv.dart': scan('sun/uv/uv'),
    'lib/src/sun/uv/uv_index.dart':
        '$metadataHeader\n@Component()\nclass UvIndex {}\n',
    'lib/src/rain/rain.dart': scan('rain/rain'),
    'lib/src/rain/rain_configuration.dart':
        '''
$metadataHeader
import 'package:$package/src/forecast.dart';

class RainyWeather implements Weather {}

@Configuration()
class RainConfiguration {
  @Bean()
  @ConditionalOnMissingBean()
  Weather rainyWeather() => RainyWeather();
}
''',
    'lib/src/radar/radar.dart': scan('radar/radar'),
    'lib/src/radar/radar_map.dart':
        '$metadataHeader\n@Component()\nclass RadarMap {}\n',
  };
}
