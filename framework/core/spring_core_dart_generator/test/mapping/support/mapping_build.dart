// The builds the mapping tests share: a package `pkg` whose scanned
// directory holds the model ([models], `lib/src/model.dart`) and the
// mappers under test (`lib/src/service.dart`), built by the main builder
// with every part; the errors and the warnings it logged read back.
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';

import '../../support/spring_builder.dart';

/// The classes the mappers of the tests map.
const models = '''
enum Status { open, paid, cancelled }

enum StatusView { open, paid, cancelled, archived }

class Customer {
  Customer(this.name, {this.email});
  final String name;
  final String? email;
}

class CustomerView {
  CustomerView(this.name, this.email);
  final String name;
  final String? email;
}

class Post {
  Post(
    this.id,
    this.title,
    this.total,
    this.status,
    this.customer, {
    this.note,
    this.tags = const [],
    this.publishedAt,
  });
  final int id;
  final String title;
  final double total;
  final Status status;
  final Customer customer;
  final String? note;
  final List<String> tags;
  final DateTime? publishedAt;
}

class Receipt {
  Receipt(this.id, this.total);
  final int id;
  final double total;
}

class PostView {
  PostView(this.id, this.title, {this.total, this.status, this.publishedAt});
  final int id;
  final String title;
  final String? total;
  final StatusView? status;
  DateTime? publishedAt;
  String? comment;
}

class Strict {
  Strict(this.id, this.extra);
  final int id;
  final String extra;
}

abstract class Draft {
  String? title;
}

class Twice {
  Twice.first(this.title);
  Twice.second(this.title);
  final String title;
}

class Marked {
  @MappingConstructor()
  Marked.first(this.title);
  @MappingConstructor()
  Marked.second(this.title);
  final String title;
}

class Money {
  Money(this.cents);
  final int cents;
}

class Bill {
  Bill(this.money);
  final Money? money;
}

class Tally {
  Money? money;
}
''';

/// The result of building mappers (after the core's import and the
/// model's): whether it succeeded, its errors as one text, and the
/// warnings it logged.
typedef MappingBuild = ({bool succeeded, String errors, List<String> warnings});

/// Builds [mappers] in `pkg`, with [extra] files.
Future<MappingBuild> buildMappers(
  String mappers, {
  Map<String, String> extra = const {},
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  final warnings = <String>[];
  final result = await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      'pkg|lib/src/beans.dart': scanRoot,
      'pkg|lib/src/model.dart': '$coreImport$models',
      'pkg|lib/src/service.dart': "$coreImport import 'model.dart';\n$mappers",
      for (final MapEntry(:key, :value) in extra.entries) 'pkg|$key': value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (record) {
      if (record.level.name == 'WARNING') {
        warnings.add(
          record.message.replaceFirst(
            RegExp(r'^SpringBuilder on [^\n]*:\n'),
            '',
          ),
        );
      }
    },
  );
  return (
    succeeded: result.succeeded,
    errors: result.errors.join('\n'),
    warnings: warnings,
  );
}

/// The generated module of a build of [mappers] that succeeds, without
/// whitespace.
Future<String> generateMappers(String mappers) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/model.dart': '$coreImport$models',
    'lib/src/service.dart': "$coreImport import 'model.dart';\n$mappers",
  });
  if (result.errors.isNotEmpty) {
    throw StateError(result.errors.join('\n'));
  }
  return normalize(moduleText(result));
}

/// The analyzer errors of the generated module of [mappers].
Future<List<String>> mapperCompileErrors(String mappers) => compileErrors({
  'lib/src/model.dart': models,
  'lib/src/service.dart': "import 'model.dart';\n$mappers",
});
