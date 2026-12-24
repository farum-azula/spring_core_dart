import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter/src/files/file_store.dart';
import 'package:spring_boot_starter_flutter/src/files/file_path.dart';

/// The [CacheStore] of a Flutter app: the `cache` place of its files (a
/// folder the system may clear on iOS, Android and the desktops,
/// IndexedDB in a browser). Each cache keeps a folder of its own in it,
/// with a limit of its own: the resources downloaded `spring/resources/`
/// (`spring.flutter.resources.cache.max-size`), the `@Cacheable` caches of
/// `spring.cache.type: disk` `spring/caches/` (`spring.cache.disk.max-size`).
final class FileCacheStore implements CacheStore {
  /// The store on [files]' `cache` place.
  FileCacheStore(this.files);

  /// Where the files are.
  final FileStore files;

  static const FilePlace _place = FilePlace.cache;

  @override
  Future<Uint8List?> read(String path) => files.read(_place, path);

  @override
  Future<void> write(String path, List<int> bytes) =>
      files.write(_place, path, bytes);

  @override
  Future<void> delete(String path) async {
    await files.delete(_place, path);
  }

  @override
  Future<List<String>> list(String path) =>
      files.list(_place, path.isEmpty ? '' : '$path/');

  @override
  Future<int?> size(String path) async => (await read(path))?.length;

  /// The file of [path] on the disk, for a player that wants a file; `null`
  /// where there is none (a browser) or the file is not there.
  Future<String?> filePath(String path) => filePathOf(files, _place, path);

  @override
  String toString() => 'FileCacheStore(cache)';
}

/// A [CacheStore] around another that keeps the folder [root] of it under
/// [maxBytes]: past it, the files least recently read or written go first.
/// What is outside [root] is neither counted nor dropped: another cache's.
///
/// What it knows of the files (their sizes, when they were last used) is
/// kept in the folder too, in [indexPath], written a moment after it
/// changes; a folder without one is measured once.
///
/// A run that ends before it writes its index (a closed tab, a killed app)
/// leaves it behind the folder, so every run compares the two, beside its
/// reads: a file the index does not name counts as used when the run began
/// (after all the index names, before all the run reads), and one it names
/// that is gone counts no more.
///
/// ```dart
/// final store = LimitedCacheStore(files, root: 'app/maps', maxBytes: 1 << 20);
/// await store.write('app/maps/oslo', bytes); // drops others past 1 MiB
/// ```
final class LimitedCacheStore implements CacheStore {
  /// [root] of [inner] kept under [maxBytes]; [clock] is the time, for a
  /// test's own.
  LimitedCacheStore(
    this.inner, {
    required this.root,
    required this.maxBytes,
    DateTime Function()? clock,
    this.saveAfter = const Duration(seconds: 2),
  }) : _clock = clock ?? DateTime.now;

  /// The store kept.
  final CacheStore inner;

  /// The folder kept under the limit.
  final String root;

  /// The most bytes it keeps.
  final int maxBytes;

  /// How long after a change the index is written.
  final Duration saveAfter;

  /// Where the index is kept.
  String get indexPath => '$root/index.json';

  bool _counted(String path) => path.startsWith('$root/') && path != indexPath;

  final DateTime Function() _clock;
  final Map<String, ({int size, int used})> _files = {};
  final Set<String> _spared = {};

  // The files being read now, with how many reads each: in use, so not
  // dropped.
  final Map<String, int> _reading = {};

  // The files being dropped now: no longer counted, and not dropped twice.
  final Set<String> _dropping = {};

  // While the folder is compared with the index: what the run read, wrote
  // or deleted meanwhile, which it knows better than the comparison does.
  Set<String>? _touched;

  Future<void>? _loaded;
  bool _isLoaded = false;
  Timer? _save;

  // The comparison of the folder with the index, beside the run.
  Future<void> _compared = Future.value();

  // Read once; a store that fails is asked again the next time.
  Future<void> _load() => _loaded ??= _readIndex().onError<Object>((
    error,
    stackTrace,
  ) {
    _loaded = null;
    Error.throwWithStackTrace(error, stackTrace);
  });

  Future<void> _readIndex() async {
    final began = _now;
    final indexed = await _indexed();
    if (indexed == null) {
      // No index yet: what is there is measured once.
      await _compare(began);
    } else {
      _files.addAll(indexed);
      _compared = _compareBeside(began);
    }
    _isLoaded = true;
  }

  // What the index knows of the files; `null` when there is none that reads.
  Future<Map<String, ({int size, int used})>?> _indexed() async {
    final bytes = await inner.read(indexPath);
    if (bytes == null) {
      return null;
    }
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      return {
        for (final MapEntry(:key, :value) in json.entries)
          key: switch (value) {
            [final int size, final int used] => (size: size, used: used),
            _ => throw FormatException('no entry of the index', value),
          },
      };
    } on Object {
      return null;
    }
  }

  // Compares the folder with the index and drops what is past the limit
  // then. No read waits for it; a store that fails is asked again in the
  // next run.
  Future<void> _compareBeside(int began) async {
    try {
      await _compare(began);
      await _trim();
    } on Object catch (error) {
      _log.debug(() => 'The files of $root are not counted: $error');
    }
  }

  // Brings what it knows in line with the folder: a file it does not know
  // counts as used when the run [began] (it is newer than the index, older
  // than what the run reads), one it knows that is gone counts no more. What
  // the run read, wrote or deleted meanwhile stays as the run left it.
  Future<void> _compare(int began) async {
    final touched = _touched = {};
    try {
      final known = {..._files.keys};
      final listed = {
        for (final path in await inner.list(root))
          if (_counted(path)) path,
      };
      final sizes = {
        for (final path in listed.difference(known)) path: await _sizeOf(path),
      };
      bool untouched(String path) => !touched.any(
        (other) => path == other || path.startsWith('$other/'),
      );
      final gone = known.difference(listed).where(untouched).toList();
      final found = {
        for (final MapEntry(key: path, value: size) in sizes.entries)
          if (size != null && untouched(path) && !_files.containsKey(path))
            path: (size: size, used: began),
      };
      gone.forEach(_files.remove);
      _files.addAll(found);
      if (gone.isNotEmpty || found.isNotEmpty) {
        _changed();
      }
    } finally {
      _touched = null;
    }
  }

  // The size of a file the index does not name; `null` when it is gone, or
  // cannot be read: the next run asks again.
  Future<int?> _sizeOf(String path) async {
    try {
      return await inner.size(path);
    } on Object catch (error) {
      _log.debug(() => '$path is not counted: $error');
      return null;
    }
  }

  int get _now => _clock().millisecondsSinceEpoch;

  /// Leaves [path] where it is for the rest of the run, not counted: a newer
  /// file has taken its place, and somebody still has this one. It counts
  /// again once it is written anew, and in the next run.
  void spare(String path) => _spared.add(path);

  /// The bytes it keeps now, with those it [spare]s, once the folder was
  /// compared with the index.
  Future<int> get used async {
    await _load();
    await _compared;
    return _files.values.fold<int>(0, (sum, file) => sum + file.size);
  }

  @override
  Future<Uint8List?> read(String path) async {
    if (!_counted(path)) {
      return inner.read(path);
    }
    await _load();
    _touched?.add(path);
    _reading[path] = (_reading[path] ?? 0) + 1;
    final Uint8List? bytes;
    try {
      bytes = await inner.read(path);
    } finally {
      final others = _reading[path]! - 1;
      if (others == 0) {
        _reading.remove(path);
      } else {
        _reading[path] = others;
      }
    }
    if (bytes != null) {
      _files[path] = (size: bytes.length, used: _now);
      _changed();
    } else {
      _files.remove(path);
    }
    return bytes;
  }

  @override
  Future<void> write(String path, List<int> bytes) async {
    if (!_counted(path)) {
      return inner.write(path, bytes);
    }
    await _load();
    _touched?.add(path);
    await inner.write(path, bytes);
    _files[path] = (size: bytes.length, used: _now);
    _spared.remove(path);
    _dropping.remove(path);
    _changed();
    await _trim(keep: path);
  }

  @override
  Future<void> delete(String path) async {
    await _load();
    _touched?.add(path);
    await inner.delete(path);
    _files.removeWhere((key, _) => key == path || key.startsWith('$path/'));
    _changed();
  }

  @override
  Future<List<String>> list(String path) async => [
    for (final file in await inner.list(path))
      if (file != indexPath) file,
  ];

  @override
  Future<int?> size(String path) async {
    if (!_counted(path)) {
      return inner.size(path);
    }
    await _load();
    return _files[path]?.size ?? await inner.size(path);
  }

  // The least recently used go until it fits. It looks at the files anew
  // for each one, since the run reads, writes and drops meanwhile.
  Future<void> _trim({String? keep}) async {
    while (true) {
      final path = _leastRecentlyUsed(keep);
      if (path == null) {
        return;
      }
      _dropping.add(path);
      try {
        await inner.delete(path);
      } on Object {
        _dropping.remove(path);
        rethrow;
      }
      // Written anew meanwhile: that file is the newer one's.
      if (_dropping.remove(path)) {
        _files.remove(path);
      }
    }
  }

  // The file to drop next, while the files are past the limit: the least
  // recently used one that is not [keep], just written, nor being read.
  String? _leastRecentlyUsed(String? keep) {
    var total = 0;
    String? oldest;
    var oldestUse = 0;
    for (final MapEntry(key: path, value: file) in _files.entries) {
      if (_spared.contains(path) || _dropping.contains(path)) {
        continue;
      }
      total += file.size;
      if (path == keep || _reading.containsKey(path)) {
        continue;
      }
      if (oldest == null || file.used < oldestUse) {
        oldest = path;
        oldestUse = file.used;
      }
    }
    return total > maxBytes ? oldest : null;
  }

  // The index is written [saveAfter] after the first change it does not have
  // yet: files in use all the time do not put it off.
  void _changed() {
    _save ??= Timer(
      saveAfter,
      () => unawaited(
        flush().onError<Object>(
          (error, _) => _log.debug(() => '$indexPath not written: $error'),
        ),
      ),
    );
  }

  static const _log = SpringLog('spring_boot_starter_flutter.CacheStore');

  /// Writes the index now; nothing when the one that is there was not read
  /// yet, as at the end of a run that used no file.
  Future<void> flush() async {
    _save?.cancel();
    _save = null;
    if (!_isLoaded) {
      return;
    }
    await inner.write(
      indexPath,
      utf8.encode(
        jsonEncode({
          for (final MapEntry(:key, :value) in _files.entries)
            key: [value.size, value.used],
        }),
      ),
    );
  }

  @override
  String toString() => 'LimitedCacheStore($inner, $root, $maxBytes bytes)';
}
