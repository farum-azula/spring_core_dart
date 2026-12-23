import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_import.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_properties.dart';
import 'package:spring_core_dart_generator/src/flutter/spring_key_files.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';

/// The documents of the configuration that the page of a Flutter app has its
/// look from, the one that wins last: those a released app reads in a
/// browser (the profiles `web` and `release`, and what the files switch on),
/// in its order.
///
/// The build does not know what other profiles the app will be started with,
/// so the documents of each profile the app's own files name
/// (`application-prod.yml`) count too, with what they import: over the
/// documents that a start with the profile reads before them, below what
/// `web`, `release` or a later document says. The profiles of other
/// platforms and build modes (`ios`, `debug`) are never on there. Below all
/// come the app's own documents that no such start reads.
///
/// Of a package only what a start reads counts, and none of its files for a
/// profile (`neon-light.yml` beside an imported `neon.yml`) but those of a
/// start in a browser. When no such start can read the files, they come by
/// their paths.
///
/// ```dart
/// final look = WebPageLook(files);
/// look.properties(diagnostics); // those of application.yml, neon.yml, ...
/// ```
final class WebPageLook {
  /// The look of the app with these files.
  WebPageLook(this._files);

  final ConfigFiles _files;

  late final Map<String, String> _texts = _files.ofEveryProfile.files;

  // The files that do not parse.
  final _unparsed = <String>[];

  // What each document says, by its place in its file.
  late final Map<String, Map<int, EnumerablePropertySource<Object>>> _sources =
      {
        for (final MapEntry(key: file, value: text) in _texts.entries)
          file: _sourcesOf(file, text),
      };

  Map<int, EnumerablePropertySource<Object>> _sourcesOf(
    String file,
    String text,
  ) {
    try {
      return {
        for (final source in ConfigProperties.sourcesOf(file, text))
          _placeOf(source.name): source,
      };
    } on FormatException {
      _unparsed.add(file);
      return const {};
    }
  }

  static int _placeOf(String sourceName) => int.parse(
    RegExp(r'\(document #(\d+)\)$').firstMatch(sourceName)?[1] ?? '0',
  );

  /// The properties of the look, those that win after those they win over;
  /// [diagnostics] gets the files that do not parse.
  List<ConfigProperty> properties(KeysDiagnostics diagnostics) {
    final sources = _sources;
    return [
      for (final file in _unparsed)
        ...SpringKeyFiles.readProperties({file: _texts[file]!}, diagnostics),
      for (final (file, place) in _documents)
        if (sources[file]?[place] case final source?)
          ...ConfigProperties.ofSource(file, source),
    ];
  }

  // The documents of the app and of the packages' files for no profile, the
  // `application` files for a profile last.
  List<_Document> get _byPath {
    final files = {
      ..._files.own,
      ..._files.documents.withoutProfiles.keys,
    }.toList()..sort();
    return [
      for (final ofProfile in const [false, true])
        for (final file in files)
          if (_ofProfile.hasMatch(file) == ofProfile)
            for (final place in _sources[file]!.keys) (file, place),
    ];
  }

  static final _ofProfile = RegExp(r'(^|/)application-[^./]+\.[^./]+$');

  List<_Document> get _documents {
    final released = _start(const []);
    if (released == null) {
      return _byPath;
    }
    final read = _merged([released, ..._withProfiles]);
    return [
      for (final file in _files.own.toList()..sort())
        for (final place in _sources[file]!.keys)
          if (!read.contains((file, place))) (file, place),
      ...read,
    ];
  }

  static const _web = 'web';

  static const _release = 'release';

  // The profiles the Flutter starter gives an app on another platform and in
  // another build mode (its `platformProfiles`, `buildModeProfile`).
  static const _ofOthers = {
    'mobile',
    'android',
    'ios',
    'desktop',
    'macos',
    'windows',
    'linux',
    'fuchsia',
    'debug',
    'profile',
  };

  // What a released app reads with each profile that its own files name, and
  // with all of them, for the documents that want two.
  Iterable<List<_Document>> get _withProfiles {
    final documents = _files.ofEveryProfile;
    final imports = [...ConfigImport.roots, ...documents.imports];
    const ofReleased = {null, _web, _release};
    final texts = {
      for (final MapEntry(key: file, value: text) in _texts.entries)
        if (_files.own.contains(file) ||
            imports.every((i) => ofReleased.contains(i.profileOf(file))) ||
            imports.any((i) => i.reads(file) || i.mayRead(file)))
          file: text,
    };
    final named = {
      for (final import in imports)
        if (import.namesFolder)
          for (final file in _files.own) ?import.profileOf(file),
      for (final document in documents.read)
        if (_files.own.contains(document.file)) ...document.profiles,
    };
    final profiles = named.difference(_ofOthers).toList()..sort();
    return [
      for (final profile in profiles.reversed) [profile],
      if (profiles.length > 1) profiles,
    ].map((profiles) => _start(profiles, texts) ?? const []);
  }

  // What a released app that has [profiles] too reads of [texts] in a
  // browser, the document that wins last; `null` when it cannot read them.
  List<_Document>? _start(List<String> profiles, [Map<String, String>? texts]) {
    final read = texts ?? _texts;
    try {
      final environment = BuildConfigReading(
        read,
        const {},
        StaticBuildConfig(read, const {}),
        profiles: [...profiles, _web, _release],
      ).read();
      final documents = {
        for (final source in environment.propertySources)
          if (configSourcePath(source.name) case final file?)
            (file, _placeOf(source.name)),
      };
      return documents.toList().reversed.toList();
    } on BuildConfigException {
      return null;
    }
  }

  // The documents of [starts] as one start's: those of the first, and what
  // only another one reads after the document it follows there.
  static List<_Document> _merged(Iterable<List<_Document>> starts) {
    final merged = <_Document>[];
    for (final documents in starts) {
      var next = 0;
      for (final document in documents) {
        final place = merged.indexOf(document);
        if (place == -1) {
          merged.insert(next, document);
        }
        next = (place == -1 ? next : place) + 1;
      }
    }
    return merged;
  }
}

// A document of a configuration: its file, by the path below
// `lib/resources/`, and its place in it.
typedef _Document = (String file, int place);
