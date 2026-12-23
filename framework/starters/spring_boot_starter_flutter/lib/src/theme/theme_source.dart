import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter/src/files/download_meta.dart';
import 'package:spring_boot_starter_flutter/src/files/file_template.dart';
import 'package:spring_boot_starter_flutter/src/files/location_download.dart';
import 'package:spring_boot_starter_flutter/src/files/sha256.dart';
import 'package:spring_boot_starter_flutter/src/theme/spring_themes.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_values.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show HttpHeaders;

/// A theme read from a location: the keys `location`, `sha256` and
/// `refresh` of `spring.flutter.theme.themes.<name>` (or of
/// `spring.flutter.theme` itself, for the values every theme shares).
///
/// ```yaml
/// spring:
///   flutter:
///     theme:
///       themes:
///         brand:
///           location: github:neon/themes/ocean.yml@v3
///           sha256: 3f9a...   # optional: refuse other content
///           refresh: 1h       # optional: look again in the background
/// ```
///
/// It is a [ResourceLocation]: read through the `ResourceLocations` bean,
/// so `location` takes every prefix the application context reads
/// (`https://`, `github:`, `resources:`, a `ProtocolResolver` bean's own)
/// and an address is read by the application's `UrlFetcher` (with the
/// RestClient starter, the headers and timeouts of the HTTP service group
/// whose base URL it starts with).
///
/// Internal to the starter; [ThemeSourceLoader] loads them.
final class ThemeSource implements ResourceLocation {
  /// The theme [name] read from [location], pinned to [sha256] when
  /// given.
  ThemeSource({
    required this.name,
    required this.location,
    this.sha256,
    this.refresh,
  });

  /// The theme's name: what the app calls it, whatever the file calls its
  /// theme; empty for the source of `spring.flutter.theme` itself, whose
  /// values every theme shares.
  final String name;

  /// Whether this is the shared source (`spring.flutter.theme.location`).
  bool get shared => name.isEmpty;

  /// The source in log lines: `spring.flutter.theme` or `theme <name>`.
  String get label => shared ? 'spring.flutter.theme' : 'theme $name';

  /// The property whose `location`, `sha256` and `refresh` these are:
  /// `spring.flutter.theme` or `spring.flutter.theme.themes.<name>`.
  String get property =>
      shared ? SpringThemes.prefix : '${SpringThemes.prefix}.themes.$name';

  /// Where the theme is read from, as written.
  @override
  final String location;

  /// The digest the content must have (lowercase hexadecimal), if pinned.
  @override
  final String? sha256;

  /// How old the cache may get before it is read again in the background;
  /// `null`: never, the first download is kept for ever.
  final Duration? refresh;

  /// The folder of this source's cache below `spring/themes/`: it belongs
  /// to the location and the pin, so another one downloads again.
  late final String cacheKey = sha256HexOfString(
    '$location\n${sha256 ?? ''}',
  );

  /// The cache folder, relative to the place `support`.
  String get cacheFolder => '$cacheRoot/$cacheKey';

  /// The folder of all the caches, relative to the place `support`.
  static const cacheRoot = 'spring/themes';

  /// The sources among [properties] (relative to `spring.flutter.theme`,
  /// as `SpringThemes` takes them), by theme name. Throws an
  /// `ArgumentError` naming the property when a value is invalid: a
  /// `sha256` or `refresh` without a `location`, a `sha256` that is not 64
  /// hexadecimal digits, a `refresh` that is not a duration. Whether the
  /// location can be read is the `ResourceLocations` bean's to say, at the
  /// start ([ThemeSourceLoader.fromEnvironment]).
  static List<ThemeSource> read(
    Map<String, String> properties,
    SpringThemes themes,
  ) {
    final byName = <String, Map<String, String>>{};
    for (final MapEntry(:key, :value) in properties.entries) {
      final segments = key.split('.');
      if (segments.length == 1 &&
          keys.contains(ThemeValues.canonical(segments[0]))) {
        byName.putIfAbsent('', () => {})[ThemeValues.canonical(segments[0])] =
            value.trim();
        continue;
      }
      if (segments.length != 3 ||
          ThemeValues.canonical(segments[0]) != 'themes') {
        continue;
      }
      final field = ThemeValues.canonical(segments[2]);
      if (keys.contains(field)) {
        final name = themes.nameOf(segments[1]) ?? segments[1];
        byName.putIfAbsent(name, () => {})[field] = value.trim();
      }
    }
    final sources = <ThemeSource>[];
    for (final MapEntry(:key, :value) in byName.entries) {
      final location = value['location'];
      final property = key.isEmpty
          ? SpringThemes.prefix
          : '${SpringThemes.prefix}.themes.$key';
      if (location == null || location.isEmpty) {
        throw ArgumentError.value(
          value.keys.join(', '),
          '$property.location',
          'is needed with sha256 and refresh',
        );
      }
      final pin = value['sha256']?.toLowerCase();
      if (pin != null && !RegExp(r'^[0-9a-f]{64}$').hasMatch(pin)) {
        throw ArgumentError.value(
          pin,
          '$property.sha256',
          'must be 64 hexadecimal digits',
        );
      }
      final refreshText = value['refresh'];
      sources.add(
        ThemeSource(
          name: key,
          location: location,
          sha256: pin == null || pin.isEmpty ? null : pin,
          refresh: refreshText == null || refreshText.isEmpty
              ? null
              : ThemeValues.duration(refreshText) ??
                    (throw ArgumentError.value(
                      refreshText,
                      '$property.refresh',
                      'is not a duration like 10s, 1h or 1.5d',
                    )),
        ),
      );
    }
    return sources..sort((a, b) => a.name.compareTo(b.name));
  }

  /// The keys of a theme about where it is read from, canonical.
  static const keys = {'location', 'sha256', 'refresh'};
}

/// The theme properties found in a downloaded file, for the theme [name].
///
/// Internal to the starter.
final class ThemeSourceContent {
  ThemeSourceContent._(this.properties, this.ignored);

  /// The properties, as `themes.<name>.<key>`.
  final Map<String, String> properties;

  /// The keys of the file that are not the theme's and were dropped.
  final List<String> ignored;

  /// Reads the YAML [text] of a theme file.
  ///
  /// The file is written like the theme part of `application.yml`: under
  /// `spring.flutter.theme` (the keys of one theme, or `themes.<any
  /// name>.*` of one), or with those keys at the top. Only the theme's
  /// look is taken, and put under [name], whatever the file calls it; every
  /// other key (another `spring.*` setting, `active`, `extends`,
  /// `location`, `refresh`) is [ignored]: a remote file never changes the
  /// application's other settings, picks the theme shown or points to more
  /// downloads.
  /// Throws a `FormatException` for text that is no YAML.
  factory ThemeSourceContent.parse(String text, String name) {
    final flat = <String, String>{};
    try {
      for (final source in YamlPropertySourceLoader().load('theme', text)) {
        if (source is! EnumerablePropertySource<Object>) {
          continue;
        }
        for (final key in source.propertyNames) {
          flat[key.replaceAllMapped(
                RegExp(r'\[(\d+)\]'),
                (m) => '.${m[1]}',
              )] =
              '${source.getProperty(
                key,
              )}';
        }
      }
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      throw FormatException('not a YAML theme file: $error');
    }
    final withRoot = flat.keys.any(
      (key) => key == 'spring' || key.startsWith('spring.'),
    );
    final shared = <String, String>{};
    final named = <String, Map<String, String>>{};
    final ignored = <String>[];
    const prefix = '${SpringThemes.prefix}.';
    for (final MapEntry(:key, :value) in flat.entries) {
      final String relative;
      if (key.startsWith(prefix)) {
        relative = key.substring(prefix.length);
      } else if (withRoot) {
        ignored.add(key);
        continue;
      } else {
        relative = key;
      }
      final segments = relative.split('.');
      Map<String, String> into = shared;
      var path = segments;
      if (ThemeValues.canonical(segments.first) == 'themes') {
        if (segments.length < 3) {
          ignored.add(key);
          continue;
        }
        into = named.putIfAbsent(segments[1], () => {});
        path = segments.skip(2).toList();
      }
      final head = ThemeValues.canonical(path.first);
      if (path.length == 1 &&
          const {
            'active',
            'extends',
            'systemlight',
            'systemdark',
            ...ThemeSource.keys,
          }.contains(head)) {
        ignored.add(key);
        continue;
      }
      into[path.join('.')] = value;
    }
    final canonicalName = ThemeValues.canonical(name);
    final chosen = named.keys.where(
      (n) => ThemeValues.canonical(n) == canonicalName,
    );
    final theme = chosen.isNotEmpty
        ? named[chosen.first]!
        : named.length == 1
        ? named.values.first
        : (named.keys.toList()..sort()).map((n) => named[n]!).firstOrNull;
    final own = {...shared, ...?theme};
    return ThemeSourceContent._({
      for (final MapEntry(:key, :value) in own.entries)
        name.isEmpty ? key : 'themes.$name.$key': value,
    }, ignored);
  }
}

/// Loads the themes read from a location (`themes.<name>.location`),
/// caches them in the app's files and keeps them up to date.
///
/// How a source goes, in `ApplicationRunner.run` (so the first frame has
/// the theme):
///
/// - a cache of this source (and pin) is applied at once; with `refresh`
///   and an old cache, the file is read again in the background (an
///   address with `If-None-Match` / `If-Modified-Since`), and the new theme
///   is shown as soon as it arrives; without `refresh` there is no
///   request, ever;
/// - without a cache the file is read now, for [timeout] at most; offline,
///   a timeout, a bad digest, a too big or invalid file leave the theme
///   the app's own files describe, and the next start tries again.
///
/// The file is read through [locations] (the `ResourceLocations` bean):
/// the prefixes of the application context, its `UrlFetcher` (with the
/// RestClient starter, the headers and timeouts of an HTTP service group)
/// and `spring.remote.allow-insecure`. The cache is
/// `spring/themes/<sha256 of location and pin>/theme.yml` and `meta.json`
/// in the files' `support` place, so another `location` or `sha256` reads
/// again and folders of sources no longer configured are removed at
/// start.
///
/// Internal to the starter.
final class ThemeSourceLoader implements ApplicationRunner {
  /// Loads [sources] into [themes], reading them through [locations] and
  /// caching through [files]; [maxBytes] and [timeout] limit a download;
  /// [clock] is for tests.
  ThemeSourceLoader({
    required this.themes,
    required this.files,
    required this.sources,
    required this.locations,
    this.maxBytes = defaultMaxBytes,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The sources of [environment]'s `spring.flutter.theme` (its own
  /// `location` and those of `themes.*`). Every location of the themes,
  /// the sources' and the images', is checked first by [locations], all at
  /// once: one that nothing reads, an insecure address while
  /// `spring.remote.allow-insecure` is off or a malformed `sha256` stops
  /// the start ([ResourceLocationException], naming each property).
  factory ThemeSourceLoader.fromEnvironment(
    ConfigurableEnvironment environment, {
    required SpringThemes themes,
    required FileTemplate files,
    required ResourceLocations locations,
  }) {
    final sources = ThemeSource.read(
      Binder.get(environment)
          .bind(
            SpringThemes.prefix,
            const MapType(ClassType<String>(), ClassType<String>()),
          )
          .orElse(const <String, String>{})
          .cast<String, String>(),
      themes,
    );
    locations.check({
      for (final source in sources) source.property: source,
      ...themes.downloads,
    });
    return ThemeSourceLoader(
      themes: themes,
      files: files,
      sources: sources,
      locations: locations,
    );
  }

  /// The size a theme file may have: 1 MiB.
  static const defaultMaxBytes = 1024 * 1024;

  /// How long a download may take: 10 seconds.
  static const defaultTimeout = Duration(seconds: 10);

  static const _log = SpringLog('spring_boot_starter_flutter.ThemeSource');

  /// The themes the files are applied to.
  final SpringThemes themes;

  /// Where the cache is.
  final FileTemplate files;

  /// The sources to load.
  final List<ThemeSource> sources;

  /// What reads the sources: the prefixes, the HTTP client and the pins of
  /// the application context.
  final ResourceLocations locations;

  /// The most bytes a file may have.
  final int maxBytes;

  /// The longest a download may take.
  final Duration timeout;

  final DateTime Function() _clock;
  bool _disposed = false;
  final _timers = <String, Timer>{};
  final _inFlight = <String, Future<void>>{};

  // The digest of the file each source shows, by its name: sources of one
  // file share its cache, and one of them reads a new file first.
  final _shown = <String, String>{};

  /// Completes when no download is running; for tests and for code that
  /// waits for a refresh.
  Future<void> get idle async {
    while (_inFlight.isNotEmpty) {
      await Future.wait(_inFlight.values.toList());
    }
  }

  @override
  Future<void> run(ApplicationArguments args) async {
    if (sources.isEmpty) {
      // Nothing to wait for: only what an earlier configuration left.
      unawaited(removeStaleCaches());
      return;
    }
    await removeStaleCaches();
    await Future.wait([for (final source in sources) _start(source)]);
  }

  /// Removes the cache folders of sources that are no longer configured
  /// (or whose `location` or `sha256` changed).
  Future<void> removeStaleCaches() async {
    try {
      final wanted = {for (final source in sources) source.cacheKey};
      final stale = <String>{};
      for (final path in await files.list('${ThemeSource.cacheRoot}/')) {
        final key = path.split('/').elementAtOrNull(2);
        if (key != null && !wanted.contains(key)) {
          stale.add(key);
        }
      }
      for (final key in stale) {
        await files.delete('${ThemeSource.cacheRoot}/$key');
        _log.debug(() => 'removed the cache of a theme source no longer used');
      }
    } on Object catch (error) {
      _log.debug(() => 'the theme caches could not be cleaned: $error');
    }
  }

  Future<void> _start(ThemeSource source) async {
    try {
      final cached = await _readCache(source);
      if (cached != null) {
        if (_apply(source, cached.text, cached.meta.sha256)) {
          _afterLoad(source, cached.meta.fetchedAt);
          return;
        }
        // Unusable: gone, so that no 304 answers for it.
        await files.delete(source.cacheFolder);
      }
      await _refresh(source);
    } on Object catch (error) {
      _log.warning(() => '${source.label}: $error');
    }
  }

  // Looks again when the cache is older than `refresh`: now, in the
  // background, or when it will be.
  void _afterLoad(ThemeSource source, DateTime fetchedAt) {
    final refresh = source.refresh;
    if (refresh == null || _disposed) {
      return;
    }
    final wait = fetchedAt.add(refresh).difference(_clock());
    _timers.remove(source.name)?.cancel();
    if (wait <= Duration.zero) {
      unawaited(_refresh(source));
    } else {
      _timers[source.name] = Timer(wait, () => unawaited(_refresh(source)));
    }
  }

  // The address of [source] without its password and token.
  static String _addressOf(ThemeSource source) =>
      SecretNames.maskedUrl(source.location);

  Future<void> _refresh(ThemeSource source) => _inFlight[source.name] ??=
      () async {
        try {
          await _download(source);
        } on Object catch (error) {
          _log.warning(
            () =>
                '${source.label}: ${_addressOf(source)} could not be '
                'loaded ($error); the theme in use stays',
          );
          final refresh = source.refresh;
          if (refresh != null && !_disposed) {
            // Try again later; sooner than a long interval.
            _afterLoad(
              source,
              _clock()
                  .subtract(refresh)
                  .add(
                    Duration(
                      milliseconds: min(refresh.inMilliseconds, 5 * 60 * 1000),
                    ),
                  ),
            );
          }
        }
      }().whenComplete(() {
        // Not an arrow: remove returns this very future, which would wait
        // for itself.
        _inFlight.remove(source.name);
      });

  Future<void> _download(ThemeSource source) async {
    final cached = await _readCache(source);
    final meta = cached?.meta;
    final read = LocationDownload.read(
      locations,
      source,
      property: source.property,
      maxBytes: maxBytes,
      headers: const {
        HttpHeaders.acceptHeader: 'application/yaml, text/yaml, text/plain',
      },
      validators: meta?.conditionalHeaders ?? const {},
    );
    final download = await read.timeout(timeout);
    final now = _clock();
    if (download == null) {
      // 304: the cache is current.
      if (cached == null) {
        throw StateError('the server answered 304 to a request without cache');
      }
      if (_shown[source.name] != cached.meta.sha256) {
        _apply(source, cached.text, cached.meta.sha256, throwing: true);
      }
      await _writeMeta(source, cached.meta.copyWith(fetchedAt: now));
      _afterLoad(source, now);
      return;
    }
    // An HTML page in the file's place (a sign-in portal, a proxy, a
    // host's index page) is refused before it is read as YAML.
    final page = PageInsteadOfFile.reason(
      status: 200,
      contentType: download.header(HttpHeaders.contentTypeHeader),
      size: download.bytes.length,
    );
    if (page != null) {
      throw StateError(page);
    }
    final String text;
    try {
      text = utf8.decode(download.bytes);
    } on FormatException {
      throw const FormatException('the file is not UTF-8 text');
    }
    final fresh = DownloadMeta(
      location: source.location,
      sha256: sha256Hex(download.bytes),
      fetchedAt: now,
      etag: download.header(HttpHeaders.etagHeader),
      lastModified: download.header(HttpHeaders.lastModifiedHeader),
    );
    if (fresh.sha256 == meta?.sha256 && fresh.sha256 == _shown[source.name]) {
      // The kept file, sent again: the theme shown is its.
      await _writeMeta(source, fresh);
      _afterLoad(source, now);
      return;
    }
    if (!_apply(source, text, fresh.sha256, throwing: true)) {
      return;
    }
    await files.write('${source.cacheFolder}/theme.yml', text);
    await _writeMeta(source, fresh);
    _log.info(() => '${source.label} loaded from ${_addressOf(source)}');
    _afterLoad(source, now);
  }

  // Shows the theme in [text], the file with the digest [sha256], as
  // [source]'s; false when it cannot (and nothing changed).
  bool _apply(
    ThemeSource source,
    String text,
    String sha256, {
    bool throwing = false,
  }) {
    try {
      final content = ThemeSourceContent.parse(text, source.name);
      if (content.ignored.isNotEmpty) {
        _log.warning(
          () =>
              '${source.label}: ${_addressOf(source)} has keys that are '
              'not a theme\'s, ignored: ${content.ignored.join(', ')}',
        );
      }
      themes.applySource(source.name, content.properties);
      _shown[source.name] = sha256;
      return true;
    } on Object catch (error) {
      if (throwing) {
        rethrow;
      }
      _log.warning(
        () => '${source.label}: the cached file is invalid ($error)',
      );
      return false;
    }
  }

  Future<({String text, DownloadMeta meta})?> _readCache(
    ThemeSource source,
  ) async {
    try {
      final text = await files.read<String>('${source.cacheFolder}/theme.yml');
      final metaText = await files.read<String>(
        '${source.cacheFolder}/meta.json',
      );
      if (text == null || metaText == null) {
        return null;
      }
      final meta = DownloadMeta.fromJson(jsonDecode(metaText));
      if (meta.location != source.location ||
          meta.sha256 != sha256HexOfString(text) ||
          (source.sha256 != null && meta.sha256 != source.sha256)) {
        return null;
      }
      return (text: text, meta: meta);
    } on Object catch (error) {
      _log.debug(() => '${source.label}: no usable cache ($error)');
      return null;
    }
  }

  Future<void> _writeMeta(ThemeSource source, DownloadMeta meta) =>
      files.write('${source.cacheFolder}/meta.json', jsonEncode(meta.toJson()));

  /// Stops the timers.
  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }
}
