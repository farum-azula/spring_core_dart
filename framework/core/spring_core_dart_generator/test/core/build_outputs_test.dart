import 'dart:io';
import 'dart:isolate';

import 'package:glob/glob.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  // The main builder declares `spring_gen/<name>.spring.dart` (and the
  // module's files beside it) for every source: a file another builder
  // declares under such a name is written twice as soon as an app has a
  // source of that name (`lib/theme.dart`), and build_runner refuses the
  // whole build. A fixed file may take such a name only when every builder
  // that maps a source to it leaves that source out, as the main builder
  // leaves out `lib/log.dart` for spring_log's
  // `lib/spring_gen/log.spring.dart`.
  test('no builder writes a fixed file where a source maps to', () {
    final root = Isolate.resolvePackageUriSync(
      Uri.parse('package:spring_core_dart_generator/'),
    )!.resolve('../build.yaml');
    final builders =
        (loadYaml(File.fromUri(root).readAsStringSync()) as YamlMap)['builders']
            as YamlMap;
    final fixed = <String>[
      for (final builder in builders.values)
        if (((builder as YamlMap)['build_extensions'] as YamlMap)[r'$package$']
            case final YamlList outputs)
          ...outputs.cast<String>(),
    ];
    expect(fixed, isNotEmpty);
    final writtenTwice = <String>[
      for (final MapEntry(key: name, value: builder) in builders.entries)
        for (final path in fixed)
          for (final source in _sourcesMappedTo(path, builder as YamlMap))
            if (_runsOn(builder, source)) '$name writes $path for $source',
    ];
    expect(writtenTwice, isEmpty);
  });
}

/// The sources that the `build_extensions` of [builder] map to [path]:
/// `lib/log.dart` for `lib/spring_gen/log.spring.dart` under
/// `"^lib/{{}}.dart": ["lib/spring_gen/{{}}.spring.dart", ...]`.
Iterable<String> _sourcesMappedTo(String path, YamlMap builder) sync* {
  final extensions = builder['build_extensions'] as YamlMap;
  for (final MapEntry(:key, :value) in extensions.entries) {
    if (key == r'$package$') {
      continue;
    }
    final input = (key as String).replaceFirst('^', '');
    for (final output in (value as YamlList).cast<String>()) {
      switch (output.split('{{}}')) {
        // "^lib/{{}}.dart": ["lib/spring_gen/{{}}.spring.dart"]
        case [final before, final after]
            when path.length > before.length + after.length &&
                path.startsWith(before) &&
                path.endsWith(after):
          yield input.replaceFirst(
            '{{}}',
            path.substring(before.length, path.length - after.length),
          );
        // ".dart": [".g.dart"]
        case [final extension] when path.endsWith(extension):
          yield '${path.substring(0, path.length - extension.length)}$input';
      }
    }
  }
}

/// Whether [builder] runs on [source]: its `defaults: generate_for:`
/// includes it (everything when it names no `include`) and does not
/// exclude it.
bool _runsOn(YamlMap builder, String source) {
  bool matches(Object? globs) =>
      globs is YamlList &&
      globs.cast<String>().any((glob) => Glob(glob).matches(source));
  return switch (builder['defaults']) {
    {'generate_for': final YamlList include} => matches(include),
    {'generate_for': final YamlMap filter} =>
      (filter['include'] == null || matches(filter['include'])) &&
          !matches(filter['exclude']),
    _ => true,
  };
}
