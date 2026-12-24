import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_binding.dart';

/// Where a `sqlite:` URL points, as the binding opens it.
final class SqliteTarget {
  const SqliteTarget._(
    this.filename,
    this.mode, {
    required this.path,
    required this.uri,
    required this.memory,
  });

  /// The target of [url], a relative file looked for in [baseDirectory]
  /// (the working directory when null).
  ///
  /// Throws an [ArgumentError] when the URL names no database or an unknown
  /// `mode`.
  factory SqliteTarget.parse(Uri url, String? baseDirectory) {
    var path = url.path;
    if (path.startsWith('file:')) {
      path = path.substring('file:'.length);
    }
    final query = url.queryParameters;
    final mode = switch (query['mode']) {
      null || 'rwc' => SqliteOpenMode.readWriteCreate,
      'rw' => SqliteOpenMode.readWrite,
      'ro' => SqliteOpenMode.readOnly,
      'memory' => SqliteOpenMode.readWriteCreate,
      final other => throw ArgumentError.value(
        other,
        'mode',
        'Unknown mode in ${url.toString().split('?').first}: expected '
            'ro, rw, rwc or memory',
      ),
    };
    if (path.isEmpty) {
      throw ArgumentError.value(
        ConnectionSettings.maskUrl(url),
        'url',
        'No database: use sqlite:file:books.db or sqlite::memory:',
      );
    }
    if (path == ':memory:') {
      return SqliteTarget._(
        ':memory:',
        mode,
        path: ':memory:',
        uri: false,
        memory: true,
      );
    }
    final memory = query['mode'] == 'memory';
    final resolved = memory ? path : _resolve(path, baseDirectory);
    final plain = query.keys.every((key) => key == 'mode') && !memory;
    if (plain) {
      return SqliteTarget._(
        resolved,
        mode,
        path: resolved,
        uri: false,
        memory: false,
      );
    }
    return SqliteTarget._(
      'file:$resolved?${url.query}',
      mode,
      path: resolved,
      uri: true,
      memory: memory,
    );
  }

  static String _resolve(String path, String? baseDirectory) {
    final absolute =
        path.startsWith('/') ||
        path.startsWith(r'\') ||
        RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path);
    if (absolute || baseDirectory == null || baseDirectory.isEmpty) {
      return path;
    }
    return baseDirectory.endsWith('/')
        ? '$baseDirectory$path'
        : '$baseDirectory/$path';
  }

  /// What is opened: [path], or a `file:` URI of SQLite ([uri]).
  final String filename;

  /// How the file is opened.
  final SqliteOpenMode mode;

  /// The file, without the query of the URL; `:memory:` for a private
  /// in-memory database.
  final String path;

  /// Whether [filename] is a SQLite URI.
  final bool uri;

  /// Whether the database is in memory only.
  final bool memory;

  /// Whether the database can be written.
  bool get writable => mode != SqliteOpenMode.readOnly;
}
