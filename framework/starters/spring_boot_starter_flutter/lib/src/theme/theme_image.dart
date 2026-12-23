import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter/src/files/download_meta.dart';
import 'package:spring_boot_starter_flutter/src/files/file_template.dart';
import 'package:spring_boot_starter_flutter/src/files/location_download.dart';
import 'package:spring_boot_starter_flutter/src/files/sha256.dart';
import 'package:spring_boot_starter_flutter/src/files/web_page.dart';
import 'package:spring_boot_starter_flutter/src/theme/spring_themes.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_config.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_reader.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_values.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show HttpHeaders;

/// Fails with a [ThemePropertyException] for a key below [path] that is not
/// one of [allowed] (kebab case), naming the valid ones and the closest.
/// Internal to the starter.
void checkThemeKeys(
  ThemeProperties p,
  String path,
  Iterable<String> allowed,
  String what,
) {
  final known = {for (final key in allowed) ThemeValues.canonical(key)};
  for (final key in p.children(path)) {
    if (!known.contains(key)) {
      final shown = allowed.toList();
      throw ThemePropertyException(
        p.propertyName('$path.$key'),
        p['$path.$key'] ?? '',
        'a property of $what: ${shown.join(', ')}'
        '${didYouMean(key, shown)}',
      );
    }
  }
}

/// An image the theme names: an asset of the app, or a file read from a
/// location and cached in the app's files.
///
/// It is the picture of the theme's `background.image`, of the screens'
/// backgrounds, of the splash's logo and of the image tokens (a token that
/// is a map with `location`):
///
/// ```yaml
/// image:
///   location: https://cdn.example.com/neon/background.jpg  # or an asset path
///   refresh: 1d                  # optional: look again in the background
///   sha256: 9f2c...              # optional: refuse other content
///   fallback: packages/neon_ui/assets/images/neon-background.jpg
/// ```
///
/// A path without a prefix (`assets/images/bg.jpg`, or `asset:` and the
/// path) is an asset. Any other location is a [ResourceLocation], read
/// through the `ResourceLocations` bean: every prefix the application
/// context reads (`https://`, `github:owner/repo/path@ref`, a
/// `ProtocolResolver` bean's own, such as the Supabase starter's
/// `supabase-storage:`), with its `UrlFetcher`. A private address takes
/// its headers (an API key, a token) and timeouts from an HTTP service
/// group of the RestClient starter whose base URL it starts with:
///
/// ```yaml
/// spring:
///   http:
///     serviceclient:
///       cdn:
///         base-url: https://cdn.example.com/private/
///         default-header:
///           Authorization: Bearer ${CDN_TOKEN}
/// ```
///
/// The [provider] is what to paint: the asset, or for a location the
/// cache, else the [fallback], else `null` until the download ends. It
/// changes when a download arrives; listen to [listenable] to follow it.
/// The starter's `ThemeImageLoader` does the downloads, never waiting for
/// them at the start.
///
/// ```dart
/// final image = context.theme.background.image!.image;
/// ValueListenableBuilder(
///   valueListenable: image.listenable,
///   builder: (context, provider, _) => provider == null
///       ? const SizedBox()
///       : Image(image: provider),
/// );
/// ```
final class ThemeImage implements ResourceLocation {
  /// An image from [location]: an asset path, or a location the
  /// application context reads, the value of the block [property] (its
  /// `location`, `sha256`, ...). Throws an `ArgumentError` for an empty
  /// location or a [sha256] that is not 64 hexadecimal digits. Whether the
  /// location can be read (its prefix, an insecure address) is the
  /// `ResourceLocations` bean's to say, at the start.
  ThemeImage({
    required String location,
    this.refresh,
    String? sha256,
    this.fallback,
    this.property = 'image',
  }) : location = location.trim(),
       sha256 = sha256?.trim().toLowerCase() {
    if (this.location.isEmpty) {
      throw ArgumentError.value(location, 'location', 'is empty');
    }
    final pin = this.sha256;
    if (pin != null && !RegExp(r'^[0-9a-f]{64}$').hasMatch(pin)) {
      throw ArgumentError.value(
        sha256,
        'sha256',
        'must be 64 hexadecimal digits',
      );
    }
    _provider = ValueNotifier(_initial());
  }

  /// The keys of the image, in kebab case.
  static const keys = ['location', 'sha256', 'refresh', 'fallback'];

  /// The prefix of a location that names an asset, `asset:`.
  static const assetPrefix = 'asset:';

  // A prefix of at least two letters, so a Windows drive (`C:\`) is a
  // path, as the resource loader reads it.
  static final _prefixed = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]+:');

  /// The asset path or the location as written.
  @override
  final String location;

  /// The property of the image's block, for messages:
  /// `spring.flutter.theme.background.image`.
  final String property;

  /// The asset to paint, for a path without a prefix or an `asset:`
  /// location, without a leading `/`; `null` for a location read through
  /// the application context.
  String? get asset => location.startsWith(assetPrefix)
      ? _assetKey(location.substring(assetPrefix.length))
      : _prefixed.hasMatch(location)
      ? null
      : _assetKey(location);

  // No asset's key starts with `/`: AssetResource drops it as well.
  static String _assetKey(String path) =>
      path.startsWith('/') ? path.substring(1) : path;

  /// How old the cache may get before it is read again in the background;
  /// `null`: never, the first download is kept for ever.
  final Duration? refresh;

  /// The digest the file must have (lowercase hexadecimal), if pinned.
  @override
  final String? sha256;

  /// The asset shown while the image is not read yet.
  final String? fallback;

  /// Whether the image is read from its location (the network, a
  /// `ProtocolResolver` bean) rather than painted from the app's assets.
  bool get isNetwork => asset == null;

  /// The folder of this image's cache below `spring/images/`: it belongs
  /// to the location and the pin, so another one downloads again.
  late final String cacheKey = sha256HexOfString(
    '$location\n${sha256 ?? ''}',
  );

  /// The folder of all the caches, relative to the files' `support` place.
  static const cacheRoot = 'spring/images';

  /// The cache folder of this image.
  String get cacheFolder => '$cacheRoot/$cacheKey';

  late final ValueNotifier<ImageProvider?> _provider;

  ImageProvider? _initial() => switch ((asset, fallback)) {
    (final asset?, _) => AssetImage(asset),
    (null, final fallback?) => AssetImage(_assetKey(fallback)),
    (null, null) => null,
  };

  /// What to paint now; `null` while an image read from a location has
  /// neither a cache nor a fallback.
  ImageProvider? get provider => _provider.value;

  /// Notifies when [provider] changes: the download arrived or was
  /// refreshed.
  ValueListenable<ImageProvider?> get listenable => _provider;

  /// Reads the image under [path] (`background.image`) of [p]. Throws a
  /// [ThemePropertyException] for a missing location, a wrong pin or
  /// duration, or a key an image does not take. [extra] are other keys
  /// allowed under [path], checked by the caller. [locationKey] is the
  /// key of the location: `location`, `source` for the splash's logo.
  factory ThemeImage.parse(
    ThemeProperties p,
    String path, {
    Iterable<String> extra = const [],
    String locationKey = 'location',
  }) {
    checkThemeKeys(p, path, [
      locationKey,
      for (final key in keys)
        if (key != 'location') key,
      ...extra,
    ], 'an image');
    final location = p['$path.$locationKey'];
    if (location == null) {
      throw ThemePropertyException(
        p.propertyName('$path.$locationKey'),
        '',
        'an asset path, or a location: https://..., '
            'github:owner/repo/path@ref or a prefix of the application '
            '(every image needs a $locationKey)',
      );
    }
    try {
      return ThemeImage(
        location: location,
        refresh: p.read(
          '$path.refresh',
          ThemeValues.duration,
          'a duration like 10s, 1h or 1.5d',
        ),
        sha256: p['$path.sha256'],
        fallback: p['$path.fallback'],
        property: p.key(path),
      );
    } on ArgumentError catch (error) {
      final key = error.name == 'sha256' ? 'sha256' : locationKey;
      throw ThemePropertyException(
        p.propertyName('$path.$key'),
        '${error.invalidValue}',
        '${error.message}',
      );
    }
  }

  @override
  String toString() => 'ThemeImage($location)';
}

/// Reads and caches the images of the themes that come from a location
/// and keeps their [ThemeImage.provider] current.
///
/// How an image goes, in `ApplicationRunner.run` (the start never waits for
/// the network):
///
/// - a cache of this image (and pin) is the provider at once; with
///   `refresh` and an old cache, the file is read again in the background
///   (an address with `If-None-Match` / `If-Modified-Since`), and the new
///   one is swapped in as soon as it arrives; without `refresh` there is no
///   request, ever;
/// - without a cache the provider is the `fallback` (or `null`) and the
///   file is read in the background, once;
/// - offline, a timeout, a bad digest or a too big file keep what is shown,
///   with a warning; a cached file that is not the pinned one is dropped.
///
/// The files are read through [locations] (the `ResourceLocations` bean):
/// the prefixes of the application context, its `UrlFetcher` (with the
/// RestClient starter, the headers and timeouts of an HTTP service group)
/// and `spring.remote.allow-insecure`. The cache is
/// `spring/images/<sha256 of location and pin>/image` and `meta.json` in
/// the files' `support` place (IndexedDB on the web, where a failed
/// download logs a CORS hint). Folders of images no longer configured are
/// removed at start.
///
/// Internal to the starter.
final class ThemeImageLoader implements ApplicationRunner {
  /// Loads the images of [themes], reading them through [locations] and
  /// caching through [files]; [maxBytes] limits a download; [clock] is for
  /// tests.
  ThemeImageLoader({
    required this.themes,
    required this.files,
    required this.locations,
    this.maxBytes = defaultMaxBytes,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The size an image may have: 20 MiB.
  static const defaultMaxBytes = 20 * 1024 * 1024;

  static const _log = SpringLog('spring_boot_starter_flutter.ThemeImage');

  /// The themes whose images are loaded.
  final SpringThemes themes;

  /// Where the cache is.
  final FileTemplate files;

  /// What reads the images: the prefixes, the HTTP client and the pins of
  /// the application context.
  final ResourceLocations locations;

  /// The most bytes an image may have.
  final int maxBytes;

  final DateTime Function() _clock;
  final _entries = <String, _Entry>{};
  bool _disposed = false;
  bool _listening = false;

  /// Completes when no download is running; for tests.
  Future<void> get idle async {
    while (_entries.values.any((e) => e.inFlight != null)) {
      await Future.wait([
        for (final e in _entries.values)
          if (e.inFlight != null) e.inFlight!,
      ]);
    }
  }

  @override
  Future<void> run(ApplicationArguments args) async {
    if (!_listening) {
      _listening = true;
      themes.addListener(_onThemes);
    }
    final fresh = _attachAll();
    await removeStaleCaches();
    // Only the caches are waited for; the downloads go on in the background.
    await Future.wait([for (final entry in fresh) _start(entry)]);
  }

  // New or reloaded themes: their images get the providers, new ones start.
  void _onThemes() {
    for (final entry in _attachAll()) {
      unawaited(_start(entry));
    }
  }

  // Gives every image of every theme the entry's provider; returns the
  // entries that are new.
  List<_Entry> _attachAll() {
    final fresh = <_Entry>[];
    final seen = <String>{};
    for (final entry in _entries.values) {
      entry.attached.clear();
    }
    for (final name in themes.names) {
      for (final image in themes.data(name).images) {
        if (!image.isNetwork) {
          continue;
        }
        seen.add(image.cacheKey);
        var entry = _entries[image.cacheKey];
        if (entry == null) {
          entry = _entries[image.cacheKey] = _Entry(image);
          fresh.add(entry);
        }
        entry.attached.add(image);
        final current = entry.current;
        if (current != null && image.provider != current) {
          image._provider.value = current;
        }
      }
    }
    for (final key in _entries.keys.toList()) {
      if (!seen.contains(key)) {
        _entries.remove(key)?.remove();
      }
    }
    return fresh;
  }

  /// Removes the cache folders of images that are no longer configured.
  Future<void> removeStaleCaches() async {
    try {
      final stale = <String>{};
      for (final path in await files.list('${ThemeImage.cacheRoot}/')) {
        final key = path.split('/').elementAtOrNull(2);
        if (key != null && !_entries.containsKey(key)) {
          stale.add(key);
        }
      }
      for (final key in stale) {
        await files.delete('${ThemeImage.cacheRoot}/$key');
        _log.debug(() => 'removed the cache of an image no longer used');
      }
    } on Object catch (error) {
      _log.debug(() => 'the image caches could not be cleaned: $error');
    }
  }

  // The address of [image] without its password and token.
  static String _shown(ThemeImage image) =>
      SecretNames.maskedUrl(image.location);

  Future<void> _start(_Entry entry) async {
    try {
      final cached = await _readCache(entry.image);
      if (cached != null) {
        _show(entry, cached.bytes);
        if (entry.image.refresh != null) {
          _schedule(entry, cached.meta.fetchedAt);
        }
        return;
      }
    } on Object catch (error) {
      _log.warning(() => 'image ${_shown(entry.image)}: $error');
    }
    // The first download: in the background, the start goes on.
    unawaited(_refresh(entry));
  }

  void _show(_Entry entry, Uint8List bytes) {
    if (entry.removed) {
      return;
    }
    final provider = MemoryImage(bytes);
    entry.current = provider;
    for (final image in entry.attached) {
      image._provider.value = provider;
    }
  }

  void _schedule(_Entry entry, DateTime fetchedAt) {
    final refresh = entry.image.refresh;
    // A download that ends after its entry went away must not start a
    // timer again.
    if (refresh == null || _disposed || entry.removed) {
      return;
    }
    final wait = fetchedAt.add(refresh).difference(_clock());
    entry.timer?.cancel();
    if (wait <= Duration.zero) {
      unawaited(_refresh(entry));
    } else {
      entry.timer = Timer(wait, () => unawaited(_refresh(entry)));
    }
  }

  Future<void> _refresh(_Entry entry) => entry.inFlight ??= () async {
    final image = entry.image;
    try {
      await _download(entry);
    } on Object catch (error) {
      _log.warning(
        () =>
            'image ${_shown(image)} could not be loaded ($error); what is '
            'shown stays${kIsWeb ? '. On the web the server must allow '
                      'this origin with CORS headers '
                      '(Access-Control-Allow-Origin)' : ''}',
      );
      final refresh = image.refresh;
      if (refresh != null && !_disposed) {
        // Try again later; sooner than a long interval.
        _schedule(
          entry,
          _clock()
              .subtract(refresh)
              .add(
                Duration(
                  milliseconds: refresh.inMilliseconds < 5 * 60 * 1000
                      ? refresh.inMilliseconds
                      : 5 * 60 * 1000,
                ),
              ),
        );
      }
    }
  }().whenComplete(() => entry.inFlight = null);

  Future<void> _download(_Entry entry) async {
    final image = entry.image;
    final cached = await _readCache(image);
    final meta = cached?.meta;
    final download = await LocationDownload.read(
      locations,
      image,
      property: image.property,
      maxBytes: maxBytes,
      headers: const {HttpHeaders.acceptHeader: 'image/*'},
      validators: meta?.conditionalHeaders ?? const {},
    );
    final now = _clock();
    if (download == null) {
      // 304: the cache is current.
      if (meta == null) {
        throw StateError('the server answered 304 to a request without cache');
      }
      await _writeMeta(image, meta.copyWith(fetchedAt: now));
      _schedule(entry, now);
      return;
    }
    final bytes = download.bytes;
    if (bytes.isEmpty) {
      throw StateError('the answer is empty');
    }
    final contentType = download.header(HttpHeaders.contentTypeHeader);
    if (isWebPage(contentType, bytes)) {
      throw StateError(
        'the server answered with a web page (Content-Type $contentType, '
        '${bytes.length} bytes), not an image: a sign-in portal, or the '
        "host's page for a path it does not have",
      );
    }
    final digest = await sha256HexOfFile(bytes);
    await files.write('${image.cacheFolder}/image', bytes);
    await _writeMeta(
      image,
      DownloadMeta(
        location: image.location,
        sha256: digest,
        fetchedAt: now,
        etag: download.header(HttpHeaders.etagHeader),
        lastModified: download.header(HttpHeaders.lastModifiedHeader),
      ),
    );
    _log.info(() => 'image ${_shown(image)} loaded');
    if (cached == null || cached.meta.sha256 != digest) {
      _show(entry, bytes);
    }
    _schedule(entry, now);
  }

  Future<({Uint8List bytes, DownloadMeta meta})?> _readCache(
    ThemeImage image,
  ) async {
    try {
      final bytes = await files.read<Uint8List>('${image.cacheFolder}/image');
      final metaText = await files.read<String>(
        '${image.cacheFolder}/meta.json',
      );
      // A page in the image's place was kept before 0.13.
      if (bytes == null || metaText == null || beginsAsWebPage(bytes)) {
        return null;
      }
      final meta = DownloadMeta.fromJson(jsonDecode(metaText));
      final digest = await sha256HexOfFile(bytes);
      if (meta.location != image.location || meta.sha256 != digest) {
        return null;
      }
      if (image.sha256 != null && image.sha256 != digest) {
        _log.warning(
          () =>
              'image ${_shown(image)}: the cached file does not match '
              '${image.property}.sha256; dropped',
        );
        await files.delete(image.cacheFolder);
        return null;
      }
      return (bytes: bytes, meta: meta);
    } on Object catch (error) {
      _log.debug(() => 'image ${_shown(image)}: no usable cache ($error)');
      return null;
    }
  }

  Future<void> _writeMeta(ThemeImage image, DownloadMeta meta) =>
      files.write('${image.cacheFolder}/meta.json', jsonEncode(meta.toJson()));

  /// Stops the timers and forgets the images.
  void dispose() {
    _disposed = true;
    if (_listening) {
      themes.removeListener(_onThemes);
      _listening = false;
    }
    for (final entry in _entries.values) {
      entry.remove();
    }
  }
}

final class _Entry {
  _Entry(this.image);

  final ThemeImage image;
  final attached = <ThemeImage>{};
  ImageProvider? current;
  Timer? timer;
  Future<void>? inFlight;

  // Set when the image is no longer configured or the loader is disposed:
  // nothing is shown or scheduled for it any more.
  bool removed = false;

  void remove() {
    removed = true;
    timer?.cancel();
    timer = null;
  }
}
