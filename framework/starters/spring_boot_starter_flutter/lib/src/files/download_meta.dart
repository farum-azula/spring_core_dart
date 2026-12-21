import 'package:spring_web_dart/spring_web_dart.dart' show HttpHeaders;

/// What `meta.json` of a cache folder of the themes (a theme read from a
/// `location`, an image) remembers about the file: where it came from,
/// its digest, when it was read and the validators of the conditional
/// request (`ETag`, `Last-Modified`).
///
/// Internal to the starter.
final class DownloadMeta {
  /// The meta of a file from [location] with [sha256], read at
  /// [fetchedAt].
  const DownloadMeta({
    required this.location,
    required this.sha256,
    required this.fetchedAt,
    this.etag,
    this.lastModified,
  });

  /// The meta in [json] (decoded `meta.json`).
  factory DownloadMeta.fromJson(Object? json) {
    final map = json! as Map<String, Object?>;
    return DownloadMeta(
      location: map['location']! as String,
      sha256: map['sha256']! as String,
      fetchedAt: DateTime.parse(map['fetchedAt']! as String),
      etag: map['etag'] as String?,
      lastModified: map['lastModified'] as String?,
    );
  }

  /// The `location` as configured.
  final String location;

  /// The digest of the cached file.
  final String sha256;

  /// When the file was last read or confirmed current.
  final DateTime fetchedAt;

  /// The `ETag` of the answer, if any.
  final String? etag;

  /// The `Last-Modified` of the answer, if any.
  final String? lastModified;

  /// The same meta, confirmed current (by a 304) at [fetchedAt].
  DownloadMeta copyWith({required DateTime fetchedAt}) => DownloadMeta(
    location: location,
    sha256: sha256,
    fetchedAt: fetchedAt,
    etag: etag,
    lastModified: lastModified,
  );

  /// The conditional request headers this meta allows.
  Map<String, String> get conditionalHeaders => {
    HttpHeaders.ifNoneMatchHeader: ?etag,
    HttpHeaders.ifModifiedSinceHeader: ?lastModified,
  };

  /// The JSON to write as `meta.json`.
  Map<String, Object?> toJson() => {
    'location': location,
    'sha256': sha256,
    'fetchedAt': fetchedAt.toUtc().toIso8601String(),
    'etag': ?etag,
    'lastModified': ?lastModified,
  };
}
