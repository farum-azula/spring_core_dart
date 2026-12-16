// The generator for spring_boot_starter_ai's @A2uiFunctionMapping:
// a public method of a bean taking one @Introspected class is listed in its
// bean's annotatedMethods, from which the starter makes the function; every
// misuse fails the build, all of them in one report. The starter is
// stubbed: the generator knows it by address.
import 'dart:isolate';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';

const _starter = 'spring_boot_starter_ai';

const _scan = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _stubs = {
  '$_starter|lib/src/a2ui/a2ui_function.dart': '''
import 'package:spring_core_dart/spring_core_dart.dart';

enum AllowedCallers { rendererOnly, agentOnly, rendererOrAgent }

@BeanMethodAnnotation()
class A2uiFunctionMapping {
  const A2uiFunctionMapping({
    this.name,
    this.description,
    this.allowedCallers = AllowedCallers.rendererOnly,
  });
  final String? name;
  final String? description;
  final AllowedCallers allowedCallers;
}
''',
  '$_starter|lib/$_starter.dart': "export 'src/a2ui/a2ui_function.dart';",
};

const _header =
    '''
import 'package:$_starter/$_starter.dart';
import 'package:spring_core_dart/spring_core_dart.dart';

@Introspected()
class LateFee {
  const LateFee({required this.days});
  @Min(0)
  final int days;
}

@Introspected()
class ShelfPlace {
  const ShelfPlace({required this.aisle});
  final int aisle;
}

class PlainArguments {
  const PlainArguments({required this.days});
  final int days;
}

@Introspected()
abstract class AbstractArguments {
  int get days;
}
''';

Future<PackageConfig> _packageConfig() async {
  final isolateConfig = await loadPackageConfigUri(
    (await Isolate.packageConfig)!,
  );
  return PackageConfig([
    for (final package in isolateConfig.packages)
      if (package.name != _starter) package,
    Package(
      _starter,
      Uri.parse('file:///$_starter/'),
      packageUriRoot: Uri.parse('file:///$_starter/lib/'),
    ),
  ]);
}

Future<TestBuilderResult> _build(String beans) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  // The isolate's sources include the real AI starter (its generated files
  // among them): the stubs stand for it.
  readerWriter.testing.assets
      .where((asset) => asset.package == _starter)
      .toList()
      .forEach(readerWriter.testing.delete);
  return await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      'pkg|lib/src/beans.dart': _scan,
      'pkg|lib/src/app.dart': '$_header$beans',
      ..._stubs,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    packageConfig: await _packageConfig(),
    flattenOutput: true,
  );
}

Future<String> _errors(String beans) async {
  final result = await _build(beans);
  expect(result.succeeded, isFalse, reason: beans);
  return result.errors.join('\n');
}

void main() {
  test('the methods of a bean are listed in its definition, with their '
      'parameter and their result, a prototype bean as a singleton', () async {
    final result = await _build(r'''
@Component()
class Fees {
  @A2uiFunctionMapping(description: 'The late fee')
  String lateFee(LateFee fee) => '${fee.days}';

  @A2uiFunctionMapping(
    name: 'placeOf',
    allowedCallers: AllowedCallers.rendererOrAgent,
  )
  Future<ShelfPlace> shelfPlace(LateFee fee) async =>
      const ShelfPlace(aisle: 1);

  String notAFunction(LateFee fee) => '';
}

@Component()
@Scope('prototype')
class Counters {
  @A2uiFunctionMapping()
  int count(LateFee fee) => fee.days;
}
''');
    expect(result.errors, isEmpty);
    final output = moduleText(
      result,
      AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
    );
    final listed = [
      for (final match in RegExp(
        r"IntrospectedMethod<\w+\.(\w+)>\(\s*r'(\w+)'",
      ).allMatches(output))
        '${match[1]}.${match[2]}',
    ];
    expect(listed, ['Fees.lateFee', 'Fees.shelfPlace', 'Counters.count']);
  });

  final misuses = {
    'on a method of a class that is no bean': (
      'class Fees { @A2uiFunctionMapping() '
          'String lateFee(LateFee fee) => ""; }',
      '@A2uiFunctionMapping on Fees.lateFee, and Fees is no bean',
    ),
    'on a static method': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'static String lateFee(LateFee fee) => ""; }',
      'it must be a public instance method',
    ),
    'on a getter': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String get lateFee => ""; }',
      'it goes on a method',
    ),
    'on a method without a parameter': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee() => ""; }',
      'the method has no parameter',
    ),
    'on a method with two parameters': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee(LateFee fee, int extra) => ""; }',
      'the method has 2 parameters',
    ),
    'on a method with a named parameter': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee({required LateFee fee}) => ""; }',
      'the method has the named parameter fee',
    ),
    'whose parameter is no class': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee(int days) => ""; }',
      'its parameter days is int, a class without @Introspected',
    ),
    'whose parameter is no @Introspected class': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee(PlainArguments arguments) => ""; }',
      'its parameter arguments is PlainArguments, a class without '
          '@Introspected',
    ),
    'whose parameter is an abstract class': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee(AbstractArguments arguments) => ""; }',
      'is AbstractArguments, an abstract class',
    ),
    'whose parameter is nullable': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee(LateFee? fee) => ""; }',
      'its parameter fee is LateFee?, nullable',
    ),
    'returning a Stream': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'Stream<String> lateFee(LateFee fee) => const Stream.empty(); }',
      'it returns a Stream',
    ),
    'named as no A2UI identifier': (
      '@Component() class Fees { @A2uiFunctionMapping(name: "late-fee") '
          'String lateFee(LateFee fee) => ""; }',
      'its name "late-fee" is no A2UI identifier',
    ),
    "named as a function of A2UI's basic catalog": (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String formatString(LateFee fee) => ""; }',
      'its name "formatString" is the name of a function of A2UI\'s basic '
          'catalog',
    ),
    'named as another function of the module': (
      '@Component() class Fees { @A2uiFunctionMapping() '
          'String lateFee(LateFee fee) => ""; }\n'
          '@Component() class Charges { @A2uiFunctionMapping(name: "lateFee") '
          'String charge(LateFee fee) => ""; }',
      'Fees.lateFee is a function named "lateFee" too',
    ),
  };
  for (final MapEntry(key: name, value: (source, message)) in misuses.entries) {
    test('the build fails for @A2uiFunctionMapping $name', () async {
      expect(await _errors(source), contains(message));
    });
  }

  for (final (place, method) in [
    ('static', 'static String lateFee(LateFee fee) => "";'),
    ('private', 'String _lateFee(LateFee fee) => "";'),
  ]) {
    test('a $place method is one problem of the report, not two', () async {
      final errors = await _errors(
        '@Component() class Fees { @A2uiFunctionMapping() $method }',
      );
      expect(
        'must be a public instance method'.allMatches(errors),
        hasLength(1),
        reason: errors,
      );
    });
  }

  test('every misuse of a module is in one report', () async {
    final errors = await _errors('''
@Component()
class Fees {
  @A2uiFunctionMapping()
  String formatDate(int days) => '';

  @A2uiFunctionMapping(name: 'late fee')
  Stream<String> lateFee(LateFee fee) => const Stream.empty();
}
''');
    expect(errors, contains('its parameter days is int'));
    expect(errors, contains('"formatDate" is the name of a function'));
    expect(errors, contains('it returns a Stream'));
    expect(errors, contains('"late fee" is no A2UI identifier'));
  });
}
