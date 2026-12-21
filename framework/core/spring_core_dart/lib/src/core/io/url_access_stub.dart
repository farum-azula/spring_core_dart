import 'dart:typed_data';

import 'package:spring_core_dart/src/core/io/url_fetcher.dart';

/// The network access of `UrlResource` and of the config data loader on a
/// platform with neither `dart:io` nor JavaScript: reading throws
/// [UnsupportedError].
///
/// Internal: the default of the conditional import, whose `dart:io` and
/// `fetch` variants serve every platform Dart compiles for.
abstract final class UrlAccess {
  /// Completes with an [UnsupportedError].
  static Future<UrlAnswer> exchange(
    UrlRequest request, {
    required Duration timeout,
  }) async => _unsupported();

  /// The failure of a read of [url] that the server answered with
  /// [status].
  static Exception failure(Uri url, int status) =>
      const _Unsupported('Reading URLs is not supported');

  /// The failure of [url] read as a property file for [reason].
  static Exception notAPropertyFile(Uri url, String reason) =>
      const _Unsupported('Reading URLs is not supported');

  /// Completes with an [UnsupportedError].
  static Future<Uint8List> readUrl(Uri url) async => _unsupported();

  /// Completes with an [UnsupportedError].
  static Future<({int status, String? contentType, Uint8List bytes})> getUrl(
    Uri url,
  ) async => _unsupported();

  /// Completes with an [UnsupportedError].
  static Future<Uint8List> readPropertyFileUrl(Uri url) async => _unsupported();

  /// Completes with an [UnsupportedError].
  static Future<int> urlStatus(Uri url) async => _unsupported();

  /// Always `true`, so that the following read fails with a clear "URLs
  /// are not supported" error instead of a misleading "not found".
  static Future<bool> urlExists(Uri url) async => true;

  static Never _unsupported() =>
      throw UnsupportedError('Reading URLs is not supported');
}

final class _Unsupported implements Exception {
  const _Unsupported(this.message);

  final String message;

  @override
  String toString() => message;
}
