// The inventory's parts without the network: a BOM's managed artifacts,
// the extractor's lines, the port's exported API (show and hide, parts,
// supertypes, extensions, the Spring names its documentation gives), the
// scope's rules and the comparison of names, members, properties and
// defaults.
import 'dart:io';

import 'package:spring_inventory/src/dart_api.dart';
import 'package:spring_inventory/src/inventory.dart';
import 'package:spring_inventory/src/java_api.dart';
import 'package:spring_inventory/src/maven.dart';
import 'package:spring_inventory/src/scope.dart';
import 'package:test/test.dart';

const _bom = r'''
<project>
  <parent><groupId>org.example</groupId><artifactId>parent</artifactId><version>1.0</version></parent>
  <properties><lib.version>2.5.0</lib.version></properties>
  <dependencyManagement>
    <dependencies>
      <dependency><groupId>org.example</groupId><artifactId>core</artifactId><version>${project.version}</version></dependency>
      <dependency><groupId>org.example</groupId><artifactId>lib</artifactId><version>${lib.version}</version></dependency>
      <dependency><groupId>org.example</groupId><artifactId>core</artifactId><version>${project.version}</version><classifier>sources</classifier></dependency>
      <dependency><groupId>org.example</groupId><artifactId>other-bom</artifactId><version>1</version><type>pom</type><scope>import</scope></dependency>
      <dependency><groupId>com.thirdparty</groupId><artifactId>x</artifactId><version>9</version></dependency>
      <dependency><groupId>org.example</groupId><artifactId>inherited</artifactId><version>${parent.lib}</version></dependency>
    </dependencies>
  </dependencyManagement>
</project>
''';

const _scope = r'''
projects:
  example:
    title: Example
    bom: org.example:example-bom:3.0.0
    groups: [org.example]
dart_packages: [example]
artifacts:
  - match: org.example:example-starter*
    out: A starter.
    fact: true
  - match: org.example:core
    in: true
  - match: org.example:*
    out: Not ported.
    kind: integration
packages:
  - match: org.example.internal
    out: Internal.
    kind: internal
  - match: org.example.internal.api
    in: true
names:
  org.example.Schema$*: Example*
''';

const _part = '''
types:
  - match: org.example.Legacy*
    out: Legacy.
    kind: differs
    decided: docs/example.md
  - match: org.example.Planned*
    gap: roadmap/example.md
properties:
  - match: example.pool
    out: A pool.
    kind: jvm
  - match: example.session
    renamed: example.web.session
  - match: example.later
    gap: roadmap/example.md
defaults:
  - match: example.enabled
    reason: Off until asked for.
names:
  org.example.Renamed: Other
  org.example.NotOurs: none
''';

void main() {
  group('maven', () {
    test('a BOM: its jars of the groups asked for, versions resolved with '
        'its own and inherited properties', () {
      final artifacts = managedArtifacts(
        _bom,
        bom: const Coordinates('org.example', 'example-bom', '3.0.0'),
        groups: {'org.example'},
        inheritedProperties: {'parent.lib': '7.0'},
      );
      expect(
        [for (final a in artifacts) '$a'],
        [
          'org.example:core:3.0.0',
          'org.example:inherited:7.0',
          'org.example:lib:2.5.0',
        ],
      );
      expect(parentOf(_bom), const Coordinates('org.example', 'parent', '1.0'));
      expect(pomProperties(_bom), {'lib.version': '2.5.0'});
    });

    test('coordinates', () {
      final c = Coordinates.parse('org.example:core:1.2');
      expect(c.key, 'org.example:core');
      expect(
        '${c.jarUri(mavenCentral)}',
        'https://repo1.maven.org/maven2/org/example/core/1.2/core-1.2.jar',
      );
      expect(
        () => Coordinates.parse('org.example:core'),
        throwsFormatException,
      );
    });
  });

  group('java api', () {
    test('the extractor lines: types with their members', () {
      final types = readApi(
        [
          [
            'C',
            r'org.example.Outer$Inner',
            'class',
            'final,deprecated',
            'java.lang.Object',
            '',
          ].join('\t'),
          [
            'C',
            'org.example.Shelf',
            'interface',
            '',
            'java.lang.Object',
            'org.example.A,org.example.B',
          ].join('\t'),
          'M\torg.example.Shelf\tgetName\t()Ljava/lang/String;\tabstract',
          'F\torg.example.Shelf\tDEFAULT_SIZE\tI\tstatic,final',
        ].join('\n'),
      );
      expect([for (final t in types) t.displayName], ['Outer.Inner', 'Shelf']);
      expect(types.first.deprecated, isTrue);
      expect(types.last.interfaces, ['org.example.A', 'org.example.B']);
      expect(
        [for (final m in types.last.members) m.name],
        [
          'getName',
          'DEFAULT_SIZE',
        ],
      );
      expect(types.last.members.last.isField, isTrue);
    });

    test('configuration metadata', () {
      final properties = readMetadata('''
{"properties": [
  {"name": "example.size", "type": "java.lang.Integer", "defaultValue": 10},
  {"name": "example.old", "type": "java.lang.String", "deprecation": {"level": "error"}},
  {"name": "example.headers", "type": "java.util.Map<java.lang.String,java.lang.String>"}
]}''');
      expect(
        [for (final p in properties) p.name],
        [
          'example.size',
          'example.old',
          'example.headers',
        ],
      );
      expect(properties[0].defaultValue, 10);
      expect(properties[1].deprecated, isTrue);
      expect(properties[2].isMap, isTrue);
    });
  });

  group('dart api', () {
    late Directory package;

    setUp(() {
      package = Directory.systemTemp.createTempSync('spring_inventory');
      File('${package.path}/pubspec.yaml').writeAsStringSync('name: example\n');
      _write(package, 'lib/example.dart', '''
export 'src/shelf.dart' show Shelf, Book, ShelfX;
export 'src/hidden.dart' hide Hidden;
export 'package:example/src/more.dart';
''');
      _write(package, 'lib/src/shelf.dart', '''
part 'shelf_part.dart';

/// A shelf.
///
/// Spring (Java): `org.example.ShelfManager`, `Outer.Inner#run`.
class Shelf extends Base {
  Shelf.empty();
  final int size = 0;
  bool get isFull => false;
  void _private() {}
}

class Base {
  void put() {}
}

class NotExported {}

extension ShelfX on Shelf {
  void dust() {}
}
''');
      _write(package, 'lib/src/shelf_part.dart', '''
part of 'shelf.dart';

enum Book { dune, solaris }
''');
      _write(package, 'lib/src/hidden.dart', '''
class Hidden {}
class Visible {}
class _Private {}
''');
      _write(package, 'lib/src/more.dart', '''
mixin Tidy {}
typedef Shelves = List<Shelf>;
void topLevel() {}
''');
    });

    tearDown(() => package.deleteSync(recursive: true));

    test('what the public libraries export, show and hide applied', () {
      final api = readDartApi([package]);
      expect(api.types.keys.toSet(), {
        'Shelf',
        'Book',
        'Visible',
        'Tidy',
        'Shelves',
      });
      expect(api.topLevel, {'topLevel'});
    });

    test("members: own, the supertypes', the extensions'", () {
      final api = readDartApi([package]);
      expect(api.membersOf('Shelf'), {'empty', 'size', 'isFull', 'dust'});
      expect(api.membersOf('Book'), {'dune', 'solaris'});
    });

    test('the Spring names of the documentation', () {
      final api = readDartApi([package]);
      expect(api.springNames, {
        'org.example.ShelfManager': 'Shelf',
        'Outer.Inner': 'Shelf',
      });
      expect(
        springNamesIn(
          '/// Spring (Java): none; Spring has `Criteria`.\n'
          '///\n'
          '/// Spring (Java): `org.example.relational.\n'
          '/// core.Dialect`.',
        ),
        ['org.example.relational.core.Dialect'],
      );
      expect(
        springNamesIn('/// Spring AI (Java): `McpSchema.Tool` and `spring.x`.'),
        ['McpSchema.Tool'],
      );
    });
  });

  group('scope', () {
    final scope = Scope.parse(_scope, [_part]);

    test('artifacts: the first rule that matches; none is undecided', () {
      expect(
        scope.artifact(const Coordinates('org.example', 'core', '1'))?.inScope,
        isTrue,
      );
      final starter = scope.artifact(
        const Coordinates('org.example', 'example-starter-web', '1'),
      )!;
      expect(starter.inScope, isFalse);
      expect(starter.proposed, isFalse);
      expect(
        scope.artifact(const Coordinates('org.example', 'rest', '1'))?.reason,
        'Not ported.',
      );
      expect(scope.artifact(const Coordinates('org.other', 'x', '1')), isNull);
    });

    test('types: a type rule, else the longest package rule', () {
      JavaType type(String name) => JavaType(
        name: name,
        kind: 'class',
        flags: const {},
        superclass: '',
        interfaces: const [],
      );
      final internal = scope.typeRule(type('org.example.internal.Thing'))!;
      expect(internal.inScope, isFalse);
      expect(internal.category, Category.internal);
      expect(
        scope.typeRule(type('org.example.internal.api.Thing'))?.inScope,
        isTrue,
      );
      final legacy = scope.typeRule(type('org.example.LegacyThing'))!;
      expect(legacy.decided, 'docs/example.md');
      expect(
        scope.typeRule(type('org.example.PlannedThing'))?.gap,
        'roadmap/example.md',
      );
      expect(scope.typeRule(type('org.example.Thing')), isNull);
      expect(scope.proposed.map((d) => d.match), [
        'org.example:*',
        'org.example.internal',
        'example.pool',
      ]);
      expect(scope.gaps.map((d) => d.match), [
        'org.example.Planned*',
        'example.later',
      ]);
    });

    test('properties and names', () {
      expect(scope.propertyRule('example.pool.size')?.reason, 'A pool.');
      expect(scope.propertyRule('example.poolsize'), isNull);
      expect(
        scope.defaultRule('example.enabled')?.reason,
        'Off until asked for.',
      );
      expect(scope.dartNameOf(r'org.example.Schema$Tool'), 'ExampleTool');
      expect(scope.dartNameOf('org.example.Renamed'), 'Other');
      expect(scope.dartNameOf('org.example.Plain'), isNull);
    });
  });

  group('properties', _propertyTests);

  group('comparison', () {
    test('member names: getters and setters without get, set, is; case and '
        'underscores aside', () {
      expect(javaMemberKeys('getName'), {'getname', 'name'});
      expect(javaMemberKeys('isEnabled'), {'isenabled', 'enabled'});
      expect(javaMemberKeys('getaway'), {'getaway'});
      expect(memberKeys({'isFull', 'IF_REQUIRED'}), {
        'isfull',
        'full',
        'ifrequired',
      });
    });

    test('defaults compared as text, durations alike', () {
      expect(normalizeDefault('PT30S'), normalizeDefault('30s'));
      expect(normalizeDefault('30m'), normalizeDefault('PT30M'));
      expect(normalizeDefault('1000ms'), normalizeDefault('1s'));
      expect(normalizeDefault(0), normalizeDefault('0s'));
      expect(normalizeDefault('16MB'), normalizeDefault(16777216));
      expect(normalizeDefault(['a', 'b']), 'a,b');
      expect(normalizeDefault(true), isNot(normalizeDefault(false)));
    });

    test('properties: lists, maps and placeholders of the port', () {
      final index = PropertyIndex({
        'example.size': 10,
        'example.names[0]': null,
        'example.mime.<tool>': null,
      });
      JavaProperty property(String name, [String type = 'java.lang.String']) =>
          JavaProperty(
            name: name,
            type: type,
            defaultValue: null,
            deprecated: false,
          );
      expect(index.lookup(property('example.size')), (true, 10));
      expect(index.lookup(property('example.names')).$1, isTrue);
      expect(
        index.lookup(property('example.mime', 'java.util.Map')).$1,
        isTrue,
      );
      expect(index.lookup(property('example.other')).$1, isFalse);
    });

    test('a type: found by its name, a nested one by OuterInner or a name '
        'that is not common; members compared', () {
      final api = DartApi()
        ..types['Shelf'] = [
          DartType('Shelf', 'class', 'example')..members.add('name'),
        ]
        ..types['ShelfBuilder'] = [DartType('ShelfBuilder', 'class', 'example')]
        ..types['Builder'] = [DartType('Builder', 'class', 'example')];
      final scope = Scope.parse(_scope, [_part]);
      JavaType type(String name) => JavaType(
        name: name,
        kind: 'class',
        flags: const {},
        superclass: '',
        interfaces: const [],
      );
      expect(dartNameOf(type('org.example.Shelf'), scope, api), 'Shelf');
      expect(
        dartNameOf(type(r'org.example.Shelf$Builder'), scope, api),
        'ShelfBuilder',
      );
      expect(
        dartNameOf(type(r'org.example.Other$Builder'), scope, api),
        isNull,
      );
      api.types['NotOurs'] = [DartType('NotOurs', 'class', 'example')];
      expect(dartNameOf(type('org.example.NotOurs'), scope, api), isNull);

      final shelf = type('org.example.Shelf')
        ..members.addAll(const [
          JavaMember(
            isField: false,
            name: 'getName',
            descriptor: '',
            flags: {},
          ),
          JavaMember(
            isField: false,
            name: 'getSize',
            descriptor: '',
            flags: {},
          ),
          JavaMember(
            isField: false,
            name: 'toString',
            descriptor: '',
            flags: {},
          ),
          JavaMember(isField: false, name: '<init>', descriptor: '', flags: {}),
        ]);
      final result = ArtifactResult(
        const Coordinates('org.example', 'core', '1'),
        scope.artifact(const Coordinates('org.example', 'core', '1')),
        hasJar: true,
      );
      compareArtifact(
        result,
        types: [shelf],
        properties: const [],
        autoConfigurations: const [],
        scope: scope,
        dart: api,
        propertyIndex: PropertyIndex(const {}),
      );
      expect(result.types.single.status, TypeStatus.found);
      expect(result.types.single.comparedMembers, 2);
      expect(result.types.single.missingMembers, ['getSize']);
    });
  });
}

void _propertyTests() {
  test('properties: present, renamed, a gap, out, untriaged; a default '
      'that differs on purpose', () {
    final scope = Scope.parse(_scope, [_part]);
    JavaProperty property(String name, [Object? value]) => JavaProperty(
      name: name,
      type: 'java.lang.String',
      defaultValue: value,
      deprecated: false,
    );
    final result = ArtifactResult(
      const Coordinates('org.example', 'core', '1'),
      scope.artifact(const Coordinates('org.example', 'core', '1')),
      hasJar: true,
    );
    compareArtifact(
      result,
      types: const [],
      properties: [
        property('example.enabled', true),
        property('example.size', 10),
        property('example.session.timeout'),
        property('example.later.thing'),
        property('example.pool.max'),
        property('example.unknown'),
      ],
      autoConfigurations: const [],
      scope: scope,
      dart: DartApi(),
      propertyIndex: PropertyIndex({
        'example.enabled': false,
        'example.size': 20,
        'example.web.session.timeout': '30m',
      }),
    );
    expect(
      [for (final p in result.properties) p.status],
      [
        PropertyStatus.present,
        PropertyStatus.present,
        PropertyStatus.renamed,
        PropertyStatus.gap,
        PropertyStatus.out,
        PropertyStatus.missing,
      ],
    );
    expect(result.properties[0].defaultDiffers, isTrue);
    expect(result.properties[0].defaultDiffersUnexplained, isFalse);
    expect(result.properties[1].defaultDiffersUnexplained, isTrue);
    expect(result.properties[2].ours, '30m');
  });

  test('an out needs a kind, a known one', () {
    expect(
      () => Scope.parse(_scope, ['packages: [{match: a, out: Why.}]']),
      throwsFormatException,
    );
    expect(
      () => Scope.parse(_scope, [
        'packages: [{match: a, out: Why., kind: elsewhere}]',
      ]),
      throwsFormatException,
    );
  });
}

void _write(Directory package, String path, String text) => (File(
  '${package.path}/$path',
)..parent.createSync(recursive: true)).writeAsStringSync(text);
