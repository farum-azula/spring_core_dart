import 'package:path/path.dart' as p;
import 'package:spring_core_dart/core.dart';

/// What a location of `spring.config.import` reads of `lib/resources/`, as
/// the start looks for it: a file, by its `resources:` path or relative to
/// the importing file, or the `application` files of a folder; each with its
/// variants for the active profiles (`mail-prod.yml` beside `mail.yml`).
///
/// ```dart
/// final import = ConfigImport('application.yml', 'optional:topics/mail.yml');
/// import.reads('topics/mail.yml'); // true
/// import.profileOf('topics/mail-prod.yml'); // prod
/// ```
final class ConfigImport {
  /// The import [location] (one entry, without the `,` and `;` that part
  /// it from others, [allOf]) of the configuration file [file], by its path
  /// below `lib/resources/`.
  factory ConfigImport(String file, String location) =>
      ConfigImport._by(file, location, byDefault: _byDefault(location));

  // The import [location] as its placeholders have it [byDefault]: one of
  // the locations that a default may list.
  factory ConfigImport._by(
    String file,
    String location, {
    required String byDefault,
  }) {
    final path = _pathOf(file, byDefault);
    final open = _pathOf(file, location);
    final format = _formatHint.firstMatch(byDefault)?[1]?.toLowerCase();
    return ConfigImport._(
      path == null || path.contains(_open)
          ? null
          : _Files.at(path, isHinted: format != null),
      possible: open != null && open.contains(_open)
          ? RegExp('^${_patternOf(open)}\$')
          : null,
      folder: open == null ? null : _folderOf(open),
      format: format,
      isCertain: byDefault == location,
    );
  }

  const ConfigImport._(
    this._files, {
    this._possible,
    this._folder,
    this.format,
    this._isCertain = true,
  });

  /// The imports of [value], the text of `spring.config.import` in the file
  /// [file]: the locations that `,` and `;` part, those of a placeholder's
  /// default too, as the start parts the text once it is resolved.
  ///
  /// ```dart
  /// ConfigImport.allOf('application.yml', r'a.yml, ${EXTRA:b.yml,c.yml}');
  /// // a.yml, b.yml and c.yml
  /// ```
  static List<ConfigImport> allOf(String file, String value) => [
    for (final location in _parted(value))
      if (_locationsIn(_byDefault(location)) case final all when all.isNotEmpty)
        for (final byDefault in all)
          ConfigImport._by(file, location, byDefault: byDefault)
      else
        ConfigImport(file, location),
  ];

  // The locations of [value] as it is written: no separator within a
  // placeholder parts them.
  static List<String> _parted(String value) {
    final parts = [StringBuffer()];
    var depth = 0;
    for (var i = 0; i < value.length; i++) {
      final char = value[i];
      if (value.startsWith(r'${', i)) {
        depth++;
      } else if (char == '}' && depth > 0) {
        depth--;
      }
      if (depth == 0 && _separator.hasMatch(char)) {
        parts.add(StringBuffer());
      } else {
        parts.last.write(char);
      }
    }
    return [
      for (final part in parts)
        if ('$part'.trim() case final location when location.isNotEmpty)
          location,
    ];
  }

  static List<String> _locationsIn(String text) => [
    for (final part in text.split(_separator))
      if (part.trim() case final location when location.isNotEmpty) location,
  ];

  static final _separator = RegExp('[,;]');

  /// What the start reads by itself: the `application` files of
  /// `lib/resources/` and of its `config/`.
  static final roots = [
    ConfigImport._(_Files.at('/')),
    ConfigImport._(_Files.at('config/')),
  ];

  // The path [location] of the file [file] names below `lib/resources/`,
  // ending with `/` for a folder and without its hints (`[.yml]`,
  // `[encoding=utf-8]`); `null` for another place: a prefix (`file:`,
  // `https:`), an absolute path, or a placeholder that may be either.
  static String? _pathOf(String file, String location) {
    var path = location;
    if (path.startsWith(ConfigDataEnvironment.optionalPrefix)) {
      path = path.substring(ConfigDataEnvironment.optionalPrefix.length);
    }
    if (path.startsWith(Resources.prefix)) {
      path = path.substring(Resources.prefix.length);
    } else if (_elsewhere.hasMatch(path)) {
      return null;
    } else {
      path = p.url.join(p.url.dirname(file), path);
    }
    final normalized = Resources.normalize(
      path.replaceAll(RegExp(r'\[[^\]]*\]'), ''),
    );
    if (normalized == null || path.endsWith('/')) {
      return normalized == null ? null : '$normalized/';
    }
    return normalized.isEmpty ? null : normalized;
  }

  static final _elsewhere = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*:|/|\\|\$\{)');

  static final _formatHint = RegExp(r'\[\.([^\]]+)\]');

  // [location] with the default of each placeholder that has one.
  static String _byDefault(String location) {
    var text = location;
    while (true) {
      final next = text.replaceAllMapped(
        RegExp(r'\$\{[^{}:]*:([^{}]*)\}'),
        (match) => match[1]!,
      );
      if (next == text) {
        return text;
      }
      text = next;
    }
  }

  // The part of a path only the start knows: a placeholder, a wildcard.
  static final _open = RegExp(r'\$\{.*\}|\*+');

  // The files a path with such a part may name.
  static String _patternOf(String path) => [
    path.splitMapJoin(
      _open,
      onMatch: (match) => match[0]!.startsWith(r'$') ? '.*' : '[^/]*',
      onNonMatch: RegExp.escape,
    ),
    if (path.endsWith('/')) 'application(?:-[^/]+)?${_Files.anyExtension}',
  ].join();

  // The folder of [path], when only the name of its file has such a part;
  // `null` when the folder does.
  static String? _folderOf(String path) {
    final folder = p.url.dirname(path);
    return switch (folder) {
      _ when path.endsWith('/') || folder.contains(_open) => null,
      '.' => '',
      _ => folder,
    };
  }

  // What it names, by the defaults of its placeholders; `null` when the
  // build cannot know it.
  final _Files? _files;

  final RegExp? _possible;

  final String? _folder;

  // Whether it has no placeholder, which the environment may set.
  final bool _isCertain;

  /// The format a hint names (`yml` in `mail.conf[.yml]`); `null` when the
  /// extension of the file does.
  final String? format;

  /// Whether it names a folder, whose `application` files it reads: their
  /// variants are for a profile by their names, where `neon-light.yml` beside
  /// `neon.yml` may be a file of its own.
  bool get namesFolder => _files?.isFolder ?? false;

  /// The folder below `lib/resources/` its files are in ('' for
  /// `lib/resources/` itself); `null` when the build cannot know it.
  String? get folder => _files?.folder ?? _folder;

  /// The files it reads as far as they can be told without looking: the one
  /// it names, or the `application` ones of the folder, and the variants of
  /// each for the [profiles]; none when the build cannot know them. A name
  /// with a slash is no profile's.
  ///
  /// ```dart
  /// ConfigImport('application.yml', 'locks.yml').filesFor(['prod']);
  /// // [locks.yml, locks-prod.yml]
  /// ```
  List<String> filesFor(Iterable<String> profiles) => [
    if (_files case final files?)
      for (final extension in files.extensions)
        for (final profile in ['', ...profiles])
          if (!profile.contains(RegExp(r'[/\\]')))
            '${files.stem}${profile.isEmpty ? '' : '-$profile'}$extension',
  ];

  /// Whether it reads [file] without a profile, unless the environment sets
  /// a placeholder of it.
  bool reads(String file) => _files?.plain.hasMatch(file) ?? false;

  /// Whether it reads [file] whatever the profiles and the environment.
  bool alwaysReads(String file) => _isCertain && reads(file);

  /// Whether it may read [file]: a placeholder or a wildcard in its path
  /// can stand for it.
  bool mayRead(String file) => _possible?.hasMatch(file) ?? false;

  /// The profile whose variant [file] is, read when that profile is active;
  /// `null` for another file.
  String? profileOf(String file) => _files?.variant.firstMatch(file)?[1];

  /// Whether the build knows what it reads and [files] have some of it.
  bool isIn(Iterable<String> files) =>
      _isCertain && files.any((file) => reads(file) || profileOf(file) != null);
}

// The files a path names: [plain] those a start without a profile reads,
// [variant] those for the profile it captures.
final class _Files {
  const _Files(
    this.folder, {
    required this.isFolder,
    required this.stem,
    required this.extensions,
    required this.plain,
    required this.variant,
  });

  // The file at [path], whose format a hint names or its extension does; or
  // the `application` ones of the folder [path] that ends with `/`.
  factory _Files.at(String path, {bool isHinted = false}) {
    if (path.endsWith('/')) {
      final folder = path == '/' ? '' : path.substring(0, path.length - 1);
      final stem = '${folder.isEmpty ? '' : path}application';
      final name = RegExp.escape(stem);
      return _Files(
        folder,
        isFolder: true,
        stem: stem,
        extensions: const ['.yml', '.yaml', '.properties'],
        plain: RegExp('^$name$anyExtension\$'),
        variant: RegExp('^$name-([^/]+)$anyExtension\$'),
      );
    }
    // Its variants have the profile before the extension, which the start
    // spells as its loader does; with a hint at the end (`mail.conf-prod`).
    final extension = isHinted ? '' : p.url.extension(path);
    final stem = path.substring(0, path.length - extension.length);
    final end = extension.toLowerCase();
    final folder = p.url.dirname(path);
    return _Files(
      folder == '.' ? '' : folder,
      isFolder: false,
      stem: stem,
      extensions: [end],
      plain: RegExp('^${RegExp.escape('$stem$end')}\$'),
      variant: RegExp('^${RegExp.escape(stem)}-([^/]+)${RegExp.escape(end)}\$'),
    );
  }

  static const anyExtension = r'\.(?:ya?ml|properties)';

  final String folder;

  final bool isFolder;

  // What their paths start with, before a profile, and may end with.
  final String stem;
  final List<String> extensions;

  final RegExp plain;

  final RegExp variant;
}
