// The builds of lib/spring_gen/spring_metadata.json the metadata tests share
// (test/core/, test/data/, test/flutter/): the metadata builder with every
// starter's part, and the configuration properties most of them read.
import 'dart:convert';
import 'dart:isolate';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/metadata/spring_metadata_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

/// The imports a source of the metadata tests starts with.
const metadataHeader = '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';
''';

/// Runs the builder over `sources` (paths below `pkg|`); returns the JSON
/// and the log lines. `null` JSON: nothing was written.
typedef MetadataRun = ({
  Map<String, Object?>? json,
  String? text,
  List<String> logs,
});

///
/// [dependencies] are more packages, by name, with their files (paths
/// below the package); the package config lists them with the
/// workspace's.
Future<MetadataRun> runMetadataBuilder(
  Map<String, Object> sources, {
  String package = 'pkg',
  Map<String, Map<String, String>> dependencies = const {},
}) async {
  final logs = <String>[];
  final readerWriter = TestReaderWriter(
    rootPackage: package,
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  for (final MapEntry(key: name, value: files) in dependencies.entries) {
    for (final MapEntry(key: path, value: text) in files.entries) {
      readerWriter.testing.writeString(AssetId(name, path), text);
    }
  }
  final result = await testBuilder(
    SpringMetadataBuilder(
      generations: packageGenerations,
      packageDirectories: PackageDirectories(),
    ),
    {for (final e in sources.entries) '$package|${e.key}': e.value},
    rootPackage: package,
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (r) => logs.add('${r.level.name}: ${r.message}'),
    packageConfig: dependencies.isEmpty
        ? null
        : PackageConfig([
            ...(await loadPackageConfigUri(
              (await Isolate.packageConfig)!,
            )).packages,
            Package(package, Uri.parse('file:///$package/')),
            for (final name in dependencies.keys)
              Package(name, Uri.parse('file:///$name/')),
          ]),
  );
  expect(result.errors, isEmpty);
  final id = AssetId(package, 'lib/spring_gen/spring_metadata.json');
  if (!await readerWriter.canRead(id)) {
    return (json: null, text: null, logs: logs);
  }
  final text = readerWriter.testing.readString(id);
  return (
    json: jsonDecode(text) as Map<String, Object?>,
    text: text,
    logs: logs,
  );
}

/// The entries of [json] under [key].
List<Map<String, Object?>> entriesOf(Map<String, Object?> json, String key) => [
  for (final e in json[key]! as List) e as Map<String, Object?>,
];

/// The entry of [json] under [key] named [name].
Map<String, Object?> namedEntry(
  Map<String, Object?> json,
  String key,
  String name,
) => entriesOf(json, key).firstWhere((e) => e['name'] == name);

/// `@ConfigurationProperties` classes of every kind of property.
const shopProperties =
    '''
$metadataHeader
enum Mode {
  /// Fast and loose.
  fastMode,
  slow,
}

class Pool {
  /// How many connections.
  int size = 4;
  Mode mode = Mode.slow;
}

class Route {
  String path = '/';
}

/// A value of several constructors, bound through its unnamed one.
class Format {
  const Format({required this.type, this.schemaName});

  const Format.text() : type = 'text', schemaName = null;

  /// `text` or `json`.
  final String type;

  final String? schemaName;
}

/// A value converted from text, declared beside the properties.
final class Weight {
  const Weight.ofGrams(this._grams);

  Weight.ofKilograms(int kilograms) : _grams = kilograms * 1000;

  final int _grams;

  int get grams => _grams;
}

enum OnLimit {
  /// Ends the loop.
  throw_,
  returnError,
}

const defaultBatch = 25;

abstract final class Limits {
  static const calls = 40;
  static const wait = Duration(minutes: 2);
  static const name = 'books';
}

/// Settings of the shop.
@ConfigurationProperties('app.shop')
class ShopProperties {
  /// The name shown in the title bar.
  String displayName = 'Shop';

  /// Maximum of items.
  int maxItems = 10;

  double rate = 1.5;
  bool open = true;
  Duration timeout = const Duration(seconds: 3);
  Mode mode = Mode.fastMode;

  @Deprecated('Use displayName.')
  String title = '';

  List<String> tags = [];
  Map<String, String> labels = {};
  Pool pool = Pool();
  List<Route> routes = [];
  Map<String, Route> byHost = {};
  Format? format;

  /// The heaviest parcel.
  Weight heaviest = Weight.ofKilograms(20);

  final String fixed = 'x';

  static const _ownLimit = 7;

  OnLimit onLimit = OnLimit.throw_;
  int batch = defaultBatch;
  int calls = Limits.calls;
  int ownLimit = _ownLimit;
  Duration wait = Limits.wait;
  Duration idle = Duration.zero;
  String catalog = Limits.name;
  int maxRequestSize = 16 * 1024 * 1024;
  int unknown = DateTime.now().year;
}

@ConfigurationProperties('db')
class DbProperties {
  const DbProperties(this.url, {this.maxSize = 10});

  /// The URL of the database.
  final String url;
  final int maxSize;
}
''';
