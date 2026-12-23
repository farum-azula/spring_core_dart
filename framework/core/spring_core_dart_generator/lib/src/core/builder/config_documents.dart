import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_import.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_properties.dart';

/// One document of a configuration file: the whole file, or what a `---`
/// line (YAML) or a `#---` one (properties) parts from the rest.
final class ConfigDocument {
  ConfigDocument._(this.file, this.text, this._format);

  /// Its file, by the path below `lib/resources/`.
  final String file;

  /// Its text, with the line that parts it from the document before.
  final String text;

  final String _format;

  // The documents of [file] with the text [text], parted where the start
  // parts them: at `---` in YAML, whose line a comment or the first value may
  // end; at `#---` or `!---` in properties, but neither right after a comment
  // line with that prefix nor within a value continued from the line before.
  static List<ConfigDocument> _of(String file, String text, String format) => [
    for (final part in format == 'properties' ? _sections(text) : _parts(text))
      ConfigDocument._(file, part, format),
  ];

  // A `%YAML` line belongs to the document after it, which may be left out:
  // it says nothing the reading would miss.
  static List<String> _parts(String text) => text
      .replaceAll(RegExp(r'^%(?:YAML|TAG)\s.*$', multiLine: true), '')
      .split(RegExp(r'^(?=---(?:\s|$))', multiLine: true));

  static List<String> _sections(String text) {
    final sections = [StringBuffer()];
    var lastComment = '';
    var continued = false;
    for (final line in LineSplitter.split(text)) {
      final comment = continued
          ? ''
          : RegExp(r'^\s*([#!])').firstMatch(line)?[1] ?? '';
      if (comment.isNotEmpty &&
          comment != lastComment &&
          line.trimRight() == '$comment---') {
        sections.add(StringBuffer());
      }
      sections.last.writeln(line);
      lastComment = comment;
      continued =
          comment.isEmpty && RegExp(r'(?<!\\)(\\\\)*\\$').hasMatch(line);
    }
    return [for (final section in sections) '$section'];
  }

  /// Its properties, as the start loads them; none when it does not parse,
  /// which the reading of the configuration reports.
  late final List<EnumerablePropertySource<Object>> sources = () {
    try {
      return ConfigProperties.sourcesOf(file, text, format: _format);
    } on FormatException {
      return const <EnumerablePropertySource<Object>>[];
    }
  }();

  late final List<(ConfigurationPropertyName, String)> _values = [
    for (final source in sources)
      for (final name in source.propertyNames)
        if (source.getProperty(name) case final value?)
          (ConfigurationPropertyName.adapt(name, '.'), '$value'),
  ];

  /// The values it gives the property [name], in any spelling the start
  /// reads (`on-profile`, `onProfile`), its own too: a list's item by item,
  /// none when it does not set it.
  List<String> valuesOf(String name) {
    final wanted = ConfigurationPropertyName.adapt(name, '.');
    return [
      for (final (key, value) in _values)
        if (key == wanted || key.isLastElementIndexed && key.parent == wanted)
          value,
    ];
  }

  /// The keys it gives the map [name] (`spring.ffi.modules`), as written.
  Iterable<String> keysOf(String name) {
    final map = ConfigurationPropertyName.adapt(name, '.');
    return {
      for (final (key, _) in _values)
        if (map.isAncestorOf(key)) key.getElement(map.numberOfElements),
    };
  }

  /// The profile expression `spring.config.activate.on-profile` limits it
  /// to (a list's joined with commas); `null` when it is for every profile.
  late final String? onProfile = _limit(
    ConfigDataEnvironment.onProfileProperty,
    RegExp('on[-_]?profile', caseSensitive: false),
  );

  /// The profiles its [onProfile] names (`dev & !cloud`: `dev`, `cloud`).
  late final List<String> profiles = [
    for (final name in (onProfile ?? '').split(_operators))
      if (name.isNotEmpty && !name.contains(_placeholder)) name,
  ];

  // What parts the names of a profile expression.
  static final _operators = RegExp(r'[\s&|!(),]+');

  static final _placeholder = RegExp(r'[${}]');

  /// The cloud platform `spring.config.activate.on-cloud-platform` limits
  /// it to; `null` when it is for every one.
  late final String? onCloudPlatform = _limit(
    ConfigDataEnvironment.onCloudPlatformProperty,
    RegExp('on[-_]?cloud[-_]?platform', caseSensitive: false),
  );

  // The value of the guard [property]; [sign] is in the text of a document
  // that has it, so that the others are not parsed for it.
  String? _limit(String property, RegExp sign) {
    if (!text.contains(sign)) {
      return null;
    }
    final limit = [
      for (final value in valuesOf(property))
        if (value.trim().isNotEmpty) value.trim(),
    ].join(', ');
    return limit.isEmpty ? null : limit;
  }

  /// Whether it is for every profile and every cloud platform.
  bool get isOfEveryStart => onProfile == null && onCloudPlatform == null;

  /// The locations of its `spring.config.import`.
  late final List<ConfigImport> imports = [
    if (text.contains(RegExp('import', caseSensitive: false)))
      for (final value in valuesOf(ConfigDataEnvironment.importProperty))
        ...ConfigImport.allOf(file, value),
  ];

  /// How a message names it: `application.yml (on-profile dev)`.
  String get name => [
    p.url.basename(file),
    if (onProfile case final profile?) '(on-profile $profile)',
    if (onCloudPlatform case final platform?) '(on-cloud-platform $platform)',
  ].join(' ');
}

/// The configuration of an application, document by document: what every
/// start reads, and what only some starts do.
///
/// A start reads the `application` files of `lib/resources/` and of its
/// `config/`, what they import, in turn, and each file's variants for the
/// active profiles (`application-prod.yml`; `locks-prod.yml` beside an
/// imported `locks.yml`). A document may be limited to a profile or a cloud
/// platform.
///
/// ```dart
/// final documents = ConfigDocuments({
///   'application.yml': 'spring.config.import: locks.yml',
///   'locks.yml':
///       'app.locks: memory\n'
///       '---\n'
///       'spring.config.activate.on-profile: "!dev"\n'
///       'app.locks: jdbc\n',
///   'locks-test.yml': 'app.locks: none',
/// });
/// documents.withoutProfiles['locks.yml']; // app.locks: memory
/// [for (final document in documents.ofSomeStarts) document.name];
/// // [locks.yml (on-profile !dev), locks-test.yml]
/// documents.profiles; // [dev, test]
/// ```
final class ConfigDocuments {
  /// The documents of [files], their text by the path below
  /// `lib/resources/`; those that are no configuration are left alone.
  ConfigDocuments(this.files);

  /// The files, by the path below `lib/resources/`.
  final Map<String, String> files;

  // The format of a file whose extension does not say it, by the hint of
  // its import; complete once [_read] is known.
  final _formats = <String, String>{};

  final _documents = <String, List<ConfigDocument>>{};

  // The files with the extension of a configuration file.
  late final List<String> _named = [
    for (final file in files.keys)
      if (ConfigProperties.isFormat(_extensionOf(file))) file,
  ];

  // The files some start reads.
  late final Set<String> _read = _reached((_) => true, variants: true);

  // The files a start without a profile may read.
  late final Set<String> _withoutProfile = _reached(
    (document) => document.onProfile == null,
  );

  // The files every start reads.
  late final Set<String> _always = _reached(
    (document) => document.isOfEveryStart,
    certain: true,
  );

  static String _extensionOf(String file) =>
      p.url.extension(file).replaceFirst('.', '');

  List<ConfigDocument> _documentsOf(String file) =>
      _documents[file] ??= ConfigDocument._of(
        file,
        files[file]!,
        _formats[file] ?? _extensionOf(file),
      );

  // The files reached from the `application` ones through the imports of the
  // documents that [follows] takes: with [variants] also those for a
  // profile, with [certain] only those an import names whatever the start.
  Set<String> _reached(
    bool Function(ConfigDocument document) follows, {
    bool variants = false,
    bool certain = false,
  }) {
    final reached = <String>{};
    final pending = [...ConfigImport.roots];
    while (pending.isNotEmpty) {
      final import = pending.removeAt(0);
      for (final file in import.format == null ? _named : files.keys) {
        final found = certain
            ? import.alwaysReads(file)
            : import.reads(file) ||
                  (import.profileOf(file) == null
                      ? import.mayRead(file)
                      : variants);
        if (!found || !reached.add(file)) {
          continue;
        }
        if (import.format case final format?) {
          _formats[file] = format;
        }
        for (final document in _documentsOf(file)) {
          if (follows(document)) {
            pending.addAll(document.imports);
          }
        }
      }
    }
    return reached;
  }

  /// Whether some start reads [file] as configuration.
  bool isRead(String file) => _read.contains(file);

  /// The documents some start reads.
  late final List<ConfigDocument> read = [
    for (final file in _read) ..._documentsOf(file),
  ];

  /// The documents that not every start reads: those of a profile's file or
  /// limited to a profile or a cloud platform, and those of a file that an
  /// import with a placeholder may name.
  late final List<ConfigDocument> ofSomeStarts = [
    for (final document in read)
      if (!document.isOfEveryStart || !_always.contains(document.file))
        document,
  ];

  /// The files as a start without a profile reads them: no file of a
  /// profile, and of the others no document limited to one, whatever
  /// `spring.profiles.active` in them says.
  late final Map<String, String> withoutProfiles = {
    for (final MapEntry(key: file, value: text) in files.entries)
      if (!isRead(file) && !_named.contains(file))
        file: text
      else if (!isRead(file) || _withoutProfile.contains(file))
        file: _textOf([
          for (final document in _documentsOf(file))
            if (document.onProfile == null) document,
        ]),
  };

  // In a properties file a blank line goes between two documents: right
  // after a comment `#---` would part nothing.
  static String _textOf(List<ConfigDocument> documents) => [
    for (final document in documents) ...[
      document.text,
      if (document._format == 'properties') '\n',
    ],
  ].join();

  /// The imports of every configuration file, read or not.
  Iterable<ConfigImport> get imports => [
    for (final file in {..._named, ..._read})
      for (final document in _documentsOf(file)) ...document.imports,
  ];

  /// Whether [files] hold all the configuration the starts read: `false`
  /// when an import names what only a start finds (`file:`, an address, a
  /// placeholder) or a file that is not there, which may set any property.
  late final bool complete = read.every(
    (document) => document.imports.every((import) => import.isIn(files.keys)),
  );

  /// The profiles the configuration names, sorted: `prod` of
  /// `application-prod.yml` or of the variant `locks-prod.yml` of an import,
  /// and each name in the `on-profile` of a document (`dev & !cloud`: `dev`,
  /// `cloud`).
  late final List<String> profiles = {
    for (final import in [
      ...ConfigImport.roots,
      for (final document in read) ...document.imports,
    ])
      for (final file in _read)
        if (!_always.contains(file)) ?import.profileOf(file),
    for (final document in read) ...document.profiles,
  }.toList()..sort();

  /// [profiles] and those the configuration switches on itself
  /// (`spring.profiles.active`, `default`, `include` and the groups).
  late final Set<String> knownProfiles = {
    ...profiles,
    for (final document in read)
      if (document.text.contains(_profilesSign))
        for (final value in [
          for (final list in const ['active', 'default', 'include'])
            ...document.valuesOf('$_profilesProperty.$list'),
          for (final group in document.keysOf('$_profilesProperty.group'))
            ...document.valuesOf('$_profilesProperty.group.$group'),
        ])
          for (final name in value.split(','))
            if (name.trim().isNotEmpty &&
                !name.contains(ConfigDocument._placeholder))
              name.trim(),
  };

  // In the text of a document that sets them, so that the others are not
  // parsed for it.
  static final _profilesSign = RegExp('profiles', caseSensitive: false);

  static const _profilesProperty = 'spring.profiles';
}
