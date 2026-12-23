import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter/src/files/conditional_request.dart';
import 'package:spring_boot_starter_flutter/src/files/file_cache_store.dart';
import 'package:spring_boot_starter_flutter/src/files/sha256.dart';
import 'package:spring_boot_starter_flutter/src/files/web_page.dart';
import 'package:spring_boot_starter_flutter/src/properties/flutter_properties.dart';
import 'package:spring_boot_starter_flutter/src/resources/blob_uri.dart';
import 'package:spring_boot_starter_flutter/src/resources/resource_image.dart';
import 'package:spring_web_dart/spring_web_dart.dart'
    show HttpHeaders, MediaTypeFactory;

/// An `http:` or `https:` resource that the app downloads once and keeps
/// in its files ([ResourceCache]): read from the disk from then on, and
/// asked again in the background past its age.
///
/// It is what the `ResourceLoader` gives for such an address (a `Resource`
/// of `@Value`, `getResource`), what `ResourceView` and `ResourceImage`
/// show, and a key `@Cacheable` can make of its content's [version]
/// (`spring.cache.resource-version`).
abstract interface class CachedResource implements VersionedResource {
  /// The media type the server gave (`image/png`), `null` before the
  /// resource was read or when it gave none.
  String? get contentType;

  /// When it was last downloaded or found unchanged, `null` before.
  DateTime? get fetchedAt;

  /// Asks the server now whether it changed, and keeps the new one.
  Future<void> refresh();

  /// Forgets what is kept: the next read downloads it again.
  Future<void> evict();

  /// The kept file on the disk, for a player that wants a file; `null` in
  /// a browser, and before it is kept. A newer one does not take its place
  /// while the app runs: it is written beside it, and `max-size` counts the
  /// newer one alone. Of the others it still removes the least recently used.
  Future<String?> filePath();

  /// An address a player can play it from: the kept file (`file:`), a
  /// `blob:` of it in a browser, or, while it is still being kept, its own
  /// address (and it is kept in the background for the next time).
  Future<Uri> playableUri();
}

/// The resources downloaded and kept, `spring.flutter.resources.cache.*`.
///
/// Each one is a folder of the store, `spring/resources/<sha256 of the
/// address>/`, with `data` (the bytes) and `meta.json` (the address
/// without its query, so a signed address's token is not written; the
/// digest of the bytes, the media type, when it was fetched, `ETag` and
/// `Last-Modified`). While a player has the file (`playableUri`,
/// `filePath`), a newer one is written beside it, and the old one goes at a
/// later start. A kept resource is read from the disk; past its age
/// (`max-age`, or its rule's) it is still read from the disk and asked again
/// in the background with `If-None-Match` / `If-Modified-Since`, an
/// unchanged one costing no download. A location of the configuration with
/// a `sha256` is not asked again while the kept file is the one it names.
/// Bytes that do not match their digest are downloaded again. Past
/// `max-size` the least recently used go first; the folder is the
/// resources' own, nothing else in the store counts towards it. Bytes that
/// are on the disk stay in memory only as long as a reader has them; those
/// that cannot go there, as a file larger than `max-size` by itself or one
/// that a full disk refuses, stay for the run. A store that cannot be read
/// or written costs the kept copy, never the read: the file is downloaded.
///
/// Only `https` resources are kept (`http` with
/// `spring.remote.allow-insecure`), at most `max-entry-size` each (50 MB
/// by default): a larger one is read from the network every time. A
/// response with `Cache-Control: no-store` is kept nowhere, one with
/// `private` for the run only, not on the disk. An HTML page that answers
/// for a file of another kind (`shop.glb`, `cover.png`), as a host's index
/// page or a sign-in portal does, is given and not kept.
///
/// It downloads through a `UrlFetcher`: the application context's (the
/// RestClient starter's, with the headers and timeouts of the HTTP service
/// group whose base URL the address starts with) for the resources the
/// resource loader gives, so an address is read the same way whether it
/// is kept or not.
final class ResourceCache {
  /// The cache in its folder of [store], by [properties]; a resource of
  /// [resource] is downloaded with its own fetcher, else with `fetcher`
  /// (the platform's client unless given). [allowInsecure] keeps `http`
  /// resources too; [clock] is the time, for a test's own.
  ResourceCache({
    required this.store,
    this.properties = const FlutterResourcesCacheProperties(),
    this._fetcher = const PlatformUrlFetcher(),
    this.allowInsecure = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _limited = switch (properties.maxSize) {
         final size? => LimitedCacheStore(
           store,
           root: root,
           maxBytes: size.toBytes(),
         ),
         null => null,
       };

  /// The folder of every resource in the store.
  static const String root = 'spring/resources';

  /// Where the resources are kept, in [root].
  final CacheStore store;

  final LimitedCacheStore? _limited;

  CacheStore get _files => _limited ?? store;

  /// The settings.
  final FlutterResourcesCacheProperties properties;

  /// Whether `http` resources are kept (`spring.remote.allow-insecure`).
  final bool allowInsecure;

  /// The largest resource kept, in bytes: `max-entry-size`, 50 MB when it
  /// is not set.
  int get maxEntryBytes =>
      properties.maxEntrySize?.toBytes() ?? 50 * 1024 * 1024;

  final UrlFetcher _fetcher;
  final DateTime Function() _clock;
  final Map<(_Request, _Epoch), Future<_Kept?>> _inFlight = {};
  final Map<String, _Known> _known = {};
  final Map<String, Future<void>> _changing = {};

  // How often this run has forgotten each address, and all of them: what
  // was asked for or read before that is not kept after it.
  final Map<String, int> _evictions = {};
  int _clearings = 0;

  _Epoch _epochOf(Uri uri) => (_clearings, _evictions['$uri'] ?? 0);

  // The files of the store that a player of this run has, which may open
  // them again at any time.
  final Set<String> _played = {};

  static const _log = SpringLog('spring_boot_starter_flutter.ResourceCache');

  /// Whether [uri] is kept: an `https` address no rule leaves out, an
  /// `http` one only with `spring.remote.allow-insecure` (an answer that
  /// anyone on the way could have changed is not kept past the network).
  bool keeps(Uri uri) =>
      properties.enabled &&
      (uri.scheme == 'https' || (uri.scheme == 'http' && allowInsecure)) &&
      (_rule(uri)?.enabled ?? true);

  // What the response's Cache-Control lets this cache do (RFC 9111): keep
  // nothing for `no-store`; keep for this run only, not on the disk, for
  // `private` (an answer for one user, which the files of a shared device
  // must not keep).
  static ({bool atAll, bool onDisk}) _storable(UrlAnswer answer) {
    final directives = [
      for (final part
          in (answer.header(HttpHeaders.cacheControlHeader) ?? '').split(','))
        part.split('=').first.trim().toLowerCase(),
    ];
    final noStore = directives.contains('no-store');
    return (
      atAll: !noStore,
      onDisk: !noStore && !directives.contains('private'),
    );
  }

  /// How long a kept [uri] is used as it is.
  Duration maxAgeOf(Uri uri) => _rule(uri)?.maxAge ?? properties.maxAge;

  ResourceCacheLocation? _rule(Uri uri) {
    final address = '$uri';
    for (final rule in properties.locations) {
      if (_matches(rule.pattern, address)) {
        return rule;
      }
    }
    return null;
  }

  // `**` any characters, `*` any but `/`.
  static bool _matches(String pattern, String address) {
    final regex = StringBuffer('^');
    for (var i = 0; i < pattern.length; i++) {
      final char = pattern[i];
      if (char == '*') {
        if (i + 1 < pattern.length && pattern[i + 1] == '*') {
          regex.write('.*');
          i++;
        } else {
          regex.write('[^/]*');
        }
      } else {
        regex.write(RegExp.escape(char));
      }
    }
    regex.write(r'$');
    return RegExp(regex.toString()).hasMatch(address);
  }

  /// The resource of [uri], read through this cache; downloaded with
  /// [fetcher] (the resource loader's), else with the cache's own.
  CachedResource resource(Uri uri, {UrlFetcher? fetcher}) =>
      _CachedUrlResource(this, uri, fetcher: fetcher ?? _fetcher);

  String _folder(Uri uri) => '$root/${sha256HexOfString('$uri')}';

  /// Writes what it knows of its limit.
  Future<void> close() async {
    await _limited?.flush();
  }

  /// Forgets [uri]: the next read downloads it, and the answer to one that
  /// is under way is not kept.
  Future<void> evict(Uri uri) {
    final address = '$uri';
    _evictions.update(address, (times) => times + 1, ifAbsent: () => 1);
    _known.remove(address);
    final folder = _folder(uri);
    return _inTurn(folder, () => _files.delete(folder));
  }

  /// Forgets every resource, as [evict] does one.
  Future<void> clear() {
    _clearings++;
    _known.clear();
    return _inTurn(root, () => _files.delete(root));
  }

  /// The bytes the resources take now.
  Future<int> size() async {
    var total = 0;
    for (final path in await _files.list(root)) {
      total += await _files.size(path) ?? 0;
    }
    return total;
  }

  // The kept [resource], downloaded when there is none it can be read from
  // (or to [refresh] it).
  Future<_Kept> _get(
    _CachedUrlResource resource, {
    bool refresh = false,
  }) async {
    final uri = resource.url;
    if (!refresh) {
      final kept = await _usable(resource);
      if (kept != null) {
        return kept;
      }
    }
    final before = refresh ? await _keptOf(uri) : null;
    final kept = await _download(resource, before);
    return kept ?? (throw StateError('${_shown(uri)}: nothing downloaded'));
  }

  // The kept copy [resource] can be read from, `null` when there is none,
  // or it is another file than the pin says or larger than the reader takes.
  Future<_Kept?> _usable(_CachedUrlResource resource) async {
    final kept = await _keptOf(resource.url);
    if (kept == null || !resource._takes(kept)) {
      return null;
    }
    _askPastItsAge(resource, kept);
    return kept;
  }

  // [_usable] for a player, with its file on the disk, where there is one:
  // a newer copy does not go into the file the player has.
  Future<({_Kept kept, String? path})?> _playable(
    _CachedUrlResource resource,
  ) async {
    final uri = resource.url;
    final folder = _folder(uri);
    await _changing[folder];
    final epoch = _epochOf(uri);
    final kept = await _keptOf(uri);
    if (kept == null || !resource._takes(kept)) {
      return null;
    }
    // Before its path is asked for: a newer copy that comes meanwhile goes
    // beside it already.
    final file = '$folder/${kept.meta.file}';
    final isFirst = _played.add(file);
    final path = await _pathOf(uri, kept);
    if (path == null && isFirst) {
      _played.remove(file);
    }
    if (_epochOf(uri) != epoch) {
      return null; // evicted meanwhile, and its file with it
    }
    _askPastItsAge(resource, kept);
    return (kept: kept, path: path);
  }

  // Asks for [resource] again in the background when [kept], or a newer copy
  // that has come since, is past its age, unless it is pinned: nothing newer
  // can be the file the pin names.
  void _askPastItsAge(_CachedUrlResource resource, _Kept kept) {
    final uri = resource.url;
    final newest = _known['$uri'];
    final fetchedAt = (newest?.meta ?? kept.meta).fetchedAt;
    if (resource.sha256 != null ||
        _clock().difference(fetchedAt) <= maxAgeOf(uri)) {
      return;
    }
    unawaited(
      _download(resource, newest?.kept ?? kept).then<void>(
        (_) {},
        onError: (Object error) =>
            _log.debug(() => '${_shown(uri)} not asked again: $error'),
      ),
    );
  }

  // The kept copy of [uri]: the bytes a reader of this run still has, else
  // those of the store.
  Future<_Kept?> _keptOf(Uri uri) async {
    final address = '$uri';
    final known = _known[address];
    if (known?.kept case final kept?) {
      return kept;
    }
    final epoch = _epochOf(uri);
    final kept = await _read(uri, checked: known?.meta);
    if (_epochOf(uri) != epoch) {
      return _known[address]?.kept; // evicted meanwhile
    }
    if (!identical(_known[address], known)) {
      // A download has ended meanwhile, or another reader was first.
      return _known[address]?.kept ?? kept;
    }
    if (kept == null) {
      _known.remove(address);
    } else {
      _known[address] = _Known(kept);
    }
    return kept;
  }

  // [uri] without its password and token.
  static String _shown(Uri uri) => SecretNames.maskedUrl('$uri');

  // What the store has of [uri], `null` when it has none, a damaged copy or
  // fails. A copy whose digest this run has [checked] is not hashed again.
  Future<_Kept?> _read(Uri uri, {_Meta? checked}) async {
    final folder = _folder(uri);
    try {
      if (_changing.containsKey(root)) {
        return null; // what is there is being cleared
      }
      await _changing[folder];
      var meta = await _metaIn(folder);
      if (meta == null) {
        return null;
      }
      final bytes = await _files.read('$folder/${meta.file}');
      // A page in the file's place was kept before 0.13.
      if (bytes == null || _isPageInstead(uri, meta.contentType, bytes)) {
        return null;
      }
      final known = checked?.sha256 == meta.sha256;
      final intact = known
          ? bytes.length == meta.size
          : await sha256HexOfFile(bytes) == meta.sha256;
      if (!intact) {
        return null;
      }
      if (checked == null && meta.older.isNotEmpty) {
        // Those a player of an earlier run had, beside this one.
        await _change(uri, () async {
          final current = await _metaIn(folder);
          if (current?.sha256 == meta?.sha256 && current != null) {
            meta = await _withoutOlder(folder, current);
            await _writeMeta(uri, meta!);
          }
        });
      }
      return _Kept(bytes, meta!);
    } on Object catch (error) {
      _log.debug(() => '${_shown(uri)}: no usable copy ($error)');
      return null;
    }
  }

  // Makes [change] in the folder of [uri]. A store that cannot be written
  // costs the copy, not the read.
  Future<void> _change(Uri uri, Future<void> Function() change) =>
      _inTurn(_folder(uri), () async {
        try {
          await change();
        } on Object catch (error) {
          _log.warning(() => '${_shown(uri)} could not be kept: $error');
        }
      });

  // Makes [change] in [folder] after those before it, so that a reader finds
  // the bytes with the meta that belongs to them. One of the [root] comes
  // after those of every folder, and before the later ones.
  Future<void> _inTurn(String folder, Future<void> Function() change) {
    final before = Future.wait(
      folder == root
          ? _changing.values
          : [?_changing[folder], ?_changing[root]],
    );
    final made = () async {
      await before;
      await change();
    }();
    final ended = made.then<void>((_) {}, onError: (Object _) {});
    _changing[folder] = ended;
    return made.whenComplete(() {
      if (identical(_changing[folder], ended)) {
        unawaited(_changing.remove(folder));
      }
    });
  }

  // The meta in [folder], `null` when there is none.
  Future<_Meta?> _metaIn(String folder) async {
    final bytes = await _files.read('$folder/meta.json');
    return bytes == null
        ? null
        : _Meta.fromJson(jsonDecode(utf8.decode(bytes)));
  }

  Future<void> _writeMeta(Uri uri, _Meta meta) =>
      _files.write('${_folder(uri)}/meta.json', meta.toBytes());

  // Whether `max-size` has room for the file of [meta] by itself. A larger
  // one would only push the others off the disk, and be the next to go.
  bool _hasRoomFor(_Meta meta) {
    final limited = _limited;
    return limited == null ||
        meta.size + meta.longest.toBytes().length <= limited.maxBytes;
  }

  // Writes [bytes] with their [meta], which it returns with the file they
  // are in: `data`, or another beside it that no player has.
  Future<_Meta> _write(Uri uri, _Meta meta, Uint8List bytes) async {
    final folder = _folder(uri);
    final before = await _metaIn(folder).onError<Object>((_, _) => null);
    final file = _played.contains('$folder/${_Meta.dataFile}')
        ? meta.fileBeside
        : _Meta.dataFile;
    final older = {...?before?.older, ?before?.file}..remove(file);
    for (final name in older) {
      if (_played.contains('$folder/$name')) {
        _limited?.spare('$folder/$name');
      }
    }
    final written = meta.inFile(file, older: [...older]);
    await _files.write('$folder/$file', bytes);
    await _writeMeta(uri, written);
    return _withoutOlder(folder, written);
  }

  // Removes the files of [folder] that are older than the one of [meta], but
  // for those a player has, in a change of the folder; the meta names those
  // that are left for a later start.
  Future<_Meta> _withoutOlder(String folder, _Meta meta) async {
    final left = <String>[];
    for (final name in meta.older) {
      final path = '$folder/$name';
      if (_played.contains(path)) {
        left.add(name);
        continue;
      }
      try {
        await _files.delete(path);
      } on Object catch (error) {
        _log.debug(() => '$path is still there: $error');
        left.add(name);
      }
    }
    return meta.inFile(meta.file, older: left);
  }

  // The extensions of a model's files, which the `MediaTypeFactory` does not
  // know.
  static const _models = {'glb', 'gltf', 'bin', 'usdz', 'obj', 'hdr', 'ktx2'};

  // Those of a file that a page's address may end with too: `README.md` as a
  // site shows it, an article on `Node.js`.
  static const _pages = {'html', 'htm', 'md', 'js', 'mjs'};

  // Whether [bytes], sent as [contentType], are a web page, and [uri] by its
  // name is a file of another kind. A name that says nothing (`terms/v2.1`,
  // `terms.do`) is a page's.
  static bool _isPageInstead(Uri uri, String? contentType, Uint8List bytes) {
    if (!isWebPage(contentType, bytes)) {
      return false;
    }
    final name = uri.path.substring(uri.path.lastIndexOf('/') + 1);
    final dot = name.lastIndexOf('.');
    if (dot < 0) {
      return false;
    }
    final extension = name.substring(dot + 1).toLowerCase();
    return _models.contains(extension) ||
        MediaTypeFactory.getMediaType(name) != null &&
            !_pages.contains(extension);
  }

  // Downloads [resource] with its fetcher, asking with the validators of
  // [kept]: a 304 renews it. One over `max-entry-size` is given, not kept.
  // Readers that send the same request at once share it; one with another
  // limit sends its own, as the other's may stop before it does.
  Future<_Kept?> _download(_CachedUrlResource resource, _Kept? kept) {
    final uri = resource.url;
    final address = '$uri';
    final epoch = _epochOf(uri);
    bool isEvicted() => _epochOf(uri) != epoch;
    final request = (resource._sent, epoch);
    return _inFlight[request] ??= () async {
      try {
        final answer = await askWithValidators(
          kept?.meta.conditionalHeaders ?? const {},
          (validators) => resource.fetch(
            headers: {HttpHeaders.acceptHeader: '*/*', ...validators},
          ),
        );
        final now = _clock();
        if (answer.status == 304) {
          if (kept == null) {
            return null;
          }
          final meta = kept.meta.renewed(now);
          final held = _known[address]?.isHeld ?? false;
          if (!held && !isEvicted()) {
            await _change(uri, () => _writeMeta(uri, meta));
          }
          if (isEvicted()) {
            return _Kept(kept.bytes, meta, isKept: false);
          }
          final renewed = _Kept(kept.bytes, meta);
          _known[address] = _Known(renewed, held: held);
          return renewed;
        }
        if (answer.status < 200 || answer.status > 299) {
          throw StateError(
            '${_shown(uri)}: the server answered ${answer.status}',
          );
        }
        final bytes = answer.bytes;
        final storable = _storable(answer);
        final meta = _Meta(
          // Without its query and user: a signed address's token is not written.
          source: '${uri.origin}${uri.path}',
          sha256: await sha256HexOfFile(bytes),
          fetchedAt: now,
          contentType: answer.header(HttpHeaders.contentTypeHeader),
          etag: answer.header(HttpHeaders.etagHeader),
          lastModified: answer.header(HttpHeaders.lastModifiedHeader),
          size: bytes.length,
        );
        final unkept = _Kept(bytes, meta, isKept: false);
        if (isEvicted() || _isPageInstead(uri, meta.contentType, bytes)) {
          // What is kept stays: it is of a later download, or the page says
          // nothing of the file.
          return unkept;
        }
        final fits = bytes.length <= maxEntryBytes;
        final mayGoToDisk = storable.onDisk && fits && _hasRoomFor(meta);
        var fresh = _Kept(bytes, meta);
        var isOnDisk = false;
        if (!mayGoToDisk) {
          // What an earlier answer left there is not kept past this one.
          await _change(uri, () => _files.delete(_folder(uri)));
        } else if (keeps(uri) && !_changing.containsKey(root)) {
          await _change(uri, () async {
            fresh = _Kept(bytes, await _write(uri, meta, bytes));
            isOnDisk = true;
          });
        }
        if (isEvicted()) {
          return unkept;
        }
        if (!storable.atAll || !fits) {
          _known.remove(address);
          return unkept;
        }
        _known[address] = _Known(fresh, held: !isOnDisk);
        return fresh;
      } finally {
        unawaited(_inFlight.remove(request));
      }
    }();
  }

  // The file of [kept], the copy of [uri], on the disk, where there is one.
  Future<String?> _pathOf(Uri uri, _Kept kept) async {
    final files = store;
    final isHeld = _known['$uri']?.isHeld ?? false;
    return files is FileCacheStore && !isHeld
        ? await files.filePath('${_folder(uri)}/${kept.meta.file}')
        : null;
  }
}

// What a download asks for: the address, how, and up to which limit.
typedef _Request = (
  String address,
  UrlFetcher fetcher,
  bool configured,
  bool allowInsecure,
  int? maxBytes,
  String? sha256,
);

// How often the cache was cleared, and an address evicted.
typedef _Epoch = (int clearings, int evictions);

final class _Kept {
  _Kept(this.bytes, this.meta, {this.isKept = true});

  final Uint8List bytes;
  final _Meta meta;

  // Whether the cache has it, `false` for an answer that is given only.
  final bool isKept;
}

// What this run knows of a resource: its meta, and its bytes as long as a
// reader has them, or for the whole run ([isHeld]) when they are nowhere
// else, as an answer that is kept but not on the disk.
final class _Known {
  _Known(_Kept kept, {bool held = false})
    : meta = kept.meta,
      _held = held ? kept.bytes : null,
      _bytes = WeakReference(kept.bytes);

  final _Meta meta;
  final Uint8List? _held;
  final WeakReference<Uint8List> _bytes;

  bool get isHeld => _held != null;

  _Kept? get kept => switch (_held ?? _bytes.target) {
    final bytes? => _Kept(bytes, meta),
    null => null,
  };
}

final class _Meta {
  const _Meta({
    required this.source,
    required this.sha256,
    required this.fetchedAt,
    required this.size,
    this.contentType,
    this.etag,
    this.lastModified,
    this.file = dataFile,
    this.older = const [],
  });

  factory _Meta.fromJson(Object? json) {
    final map = json! as Map<String, Object?>;
    final file = map['file'] as String? ?? dataFile;
    final older = (map['older'] as List<Object?>? ?? const []).cast<String>();
    for (final name in [file, ...older]) {
      if (!_fileName.hasMatch(name)) {
        throw FormatException('no file of a resource', name);
      }
    }
    return _Meta(
      source: map['source']! as String,
      sha256: map['sha256']! as String,
      fetchedAt: DateTime.parse(map['fetchedAt']! as String),
      size: (map['size'] as int?) ?? 0,
      contentType: map['contentType'] as String?,
      etag: map['etag'] as String?,
      lastModified: map['lastModified'] as String?,
      file: file,
      older: older,
    );
  }

  // The file the bytes are in, unless a player has the one before.
  static const dataFile = 'data';

  static final _fileName = RegExp(r'^data(-[0-9a-f]+)?$');

  final String source;
  final String sha256;
  final DateTime fetchedAt;
  final int size;
  final String? contentType;
  final String? etag;
  final String? lastModified;

  // The name in its folder of the file the bytes are in.
  final String file;

  // The names of the files before it that may still be beside it, as a player
  // had them.
  final List<String> older;

  // The name of a file of these bytes alone, beside `data`.
  String get fileBeside => '$dataFile-${sha256.substring(0, 16)}';

  _Meta renewed(DateTime at) => _with(fetchedAt: at);

  _Meta inFile(String file, {required List<String> older}) =>
      _with(file: file, older: older);

  // As it is with the most to say.
  _Meta get longest => inFile(fileBeside, older: [dataFile, fileBeside]);

  _Meta _with({DateTime? fetchedAt, String? file, List<String>? older}) =>
      _Meta(
        source: source,
        sha256: sha256,
        fetchedAt: fetchedAt ?? this.fetchedAt,
        size: size,
        contentType: contentType,
        etag: etag,
        lastModified: lastModified,
        file: file ?? this.file,
        older: older ?? this.older,
      );

  Map<String, String> get conditionalHeaders => {
    HttpHeaders.ifNoneMatchHeader: ?etag,
    HttpHeaders.ifModifiedSinceHeader: ?lastModified,
  };

  Uint8List toBytes() => utf8.encode(jsonEncode(toJson()));

  Map<String, Object?> toJson() => {
    'source': source,
    'sha256': sha256,
    'fetchedAt': fetchedAt.toUtc().toIso8601String(),
    'size': size,
    'contentType': ?contentType,
    'etag': ?etag,
    'lastModified': ?lastModified,
    if (file != dataFile) 'file': file,
    if (older.isNotEmpty) 'older': older,
  };
}

// A UrlResource, so the resource loader's users see an address (the
// insecure check of `ResourceLocations`, `fetch` for a conditional request
// of their own); its reads go through the cache.
final class _CachedUrlResource extends UrlResource implements CachedResource {
  _CachedUrlResource(
    this._cache,
    super.url, {
    required super.fetcher,
    super.configured,
    super.allowInsecure,
    super.maxBytes,
    super.sha256,
  }) : _ownFetcher = fetcher;

  final ResourceCache _cache;

  final UrlFetcher _ownFetcher;

  // What is known of the answer this resource gave last, when it is not
  // kept: a page in the file's place, one with `no-store`.
  _Meta? _unkept;

  _Meta? get _meta => _unkept ?? _cache._known['$url']?.meta;

  _Request get _sent =>
      ('$url', _ownFetcher, configured, allowInsecure, maxBytes, sha256);

  // Whether this reader takes [kept]: the content its address is pinned to,
  // if it is, and no larger than its limit.
  bool _takes(_Kept kept) {
    final most = maxBytes;
    return (sha256 == null || sha256 == kept.meta.sha256) &&
        (most == null || most < 0 || kept.bytes.length <= most);
  }

  // Marked by `ResourceLocations` as an address of the configuration: kept
  // the same way, read with the request flags, the limit and the pin it
  // gives.
  @override
  UrlResource asConfigured({
    bool allowInsecure = false,
    int? maxBytes,
    String? sha256,
  }) => _CachedUrlResource(
    _cache,
    url,
    fetcher: _ownFetcher,
    configured: true,
    allowInsecure: allowInsecure,
    maxBytes: maxBytes,
    sha256: sha256,
  );

  @override
  String? get version => _meta?.sha256;

  @override
  String? get contentType => _meta?.contentType;

  @override
  DateTime? get fetchedAt => _meta?.fetchedAt;

  // The kept copy may be larger than what this reader takes.
  @override
  Future<Uint8List> readAsBytes() async {
    final given = await _cache._get(this);
    _unkept = given.isKept ? null : given.meta;
    UrlRequest(url, maxBytes: maxBytes).checkSize(given.bytes.length);
    return given.bytes;
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    final bytes = await readAsBytes();
    return encoding.decode(bytes);
  }

  @override
  Future<void> refresh() async {
    final answer = await _cache._get(this, refresh: true);
    // The next read gives what is kept, not a page that answered for it.
    _unkept = answer.isKept || _cache._known.containsKey('$url')
        ? null
        : answer.meta;
  }

  @override
  Future<void> evict() {
    _unkept = null;
    return _cache.evict(url);
  }

  @override
  Future<String?> filePath() async {
    final playable = await _cache._playable(this);
    return playable?.path;
  }

  @override
  Future<Uri> playableUri() async {
    final playable = await _cache._playable(this);
    if (playable == null) {
      // Played from the network this time, kept for the next.
      unawaited(
        _cache._get(this).then<void>((_) {}, onError: (Object _) {}),
      );
      return url;
    }
    final (:kept, :path) = playable;
    return path != null
        ? Uri.file(path)
        : blobUri(kept.bytes, kept.meta.contentType) ?? url;
  }

  // The same address as without the cache, kept when the rules say so.
  @override
  Resource createRelative(String relativePath) {
    final relative = super.createRelative(relativePath);
    final address = relative.uri;
    if (address == null || !_cache.keeps(address)) {
      return relative;
    }
    return _CachedUrlResource(
      _cache,
      address,
      fetcher: _ownFetcher,
      configured: configured,
      allowInsecure: allowInsecure,
      maxBytes: maxBytes,
    );
  }
}

/// Has the application's `ResourceLoader` give an `http:` or `https:`
/// address the [ResourceCache] keeps as a [CachedResource] (a `Resource` of
/// `@Value`, `getResource`, a `ResourceView`, a location the
/// `ResourceLocations` bean reads), downloaded with the loader's
/// `UrlFetcher`, and the running application read [ResourceImage]s. The
/// starter registers it.
final class CachedResourceRegistrar
    implements BeanFactoryPostProcessor, ApplicationContextAware {
  /// The registrar.
  CachedResourceRegistrar();

  ApplicationContext? _context;

  @override
  void setApplicationContext(ApplicationContext applicationContext) =>
      _context = applicationContext;

  @override
  void postProcessBeanFactory(ConfigurableListableBeanFactory beanFactory) {
    final context = _context;
    if (context is! ConfigurableApplicationContext) {
      return;
    }
    ResourceCache? cache;
    context.addProtocolResolver(
      FunctionProtocolResolver((location, loader) {
        if (!location.startsWith('https:') && !location.startsWith('http:')) {
          return null;
        }
        final uri = Uri.tryParse(location);
        final found = cache ??= beanFactory.findBean<ResourceCache>();
        if (uri == null || found == null || !found.keeps(uri)) {
          return null;
        }
        return found.resource(
          uri,
          fetcher: loader is DefaultResourceLoader ? loader.urlFetcher : null,
        );
      }),
    );
    ResourceImage.application = context;
  }
}
