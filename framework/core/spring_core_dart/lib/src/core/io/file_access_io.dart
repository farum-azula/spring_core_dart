import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:spring_core_dart/src/core/io/page_instead_of_file.dart';
import 'package:spring_core_dart/src/core/secret_names.dart';

/// The file and network access of the resource classes, through
/// `dart:io`.
///
/// Internal: a conditional import (`dart.library.io`) picks this file in
/// `FileSystemResource`, `UrlResource`, the resource loader, the pattern
/// resolver and the config data loader, and the stub elsewhere, so none of
/// them imports `dart:io` and the library still compiles for the web.
/// Spring has no equivalent; it uses `java.io.File` and
/// `java.nio.file.Files` directly.
abstract final class FileAccess {
  /// Always `true`: the file system is available.
  static bool get isSupported => true;

  /// Whether [path] is an existing file.
  static bool isFile(String path) => File(path).existsSync();

  /// Whether [path] is an existing directory.
  static bool isDirectory(String path) => Directory(path).existsSync();

  /// The bytes of the file at [path], read synchronously.
  static Uint8List readBytesSync(String path) => File(path).readAsBytesSync();

  /// The bytes of the file at [path], read asynchronously.
  static Future<Uint8List> readBytes(String path) => File(path).readAsBytes();

  /// The bytes of the file at [path] from [start] (inclusive) to [end]
  /// (exclusive), streamed.
  static Stream<List<int>> openRead(String path, [int? start, int? end]) =>
      File(path).openRead(start, end);

  /// The body of a GET request to [url]. A status of 400 or above throws
  /// an [HttpException]; network errors propagate.
  static Future<Uint8List> readUrl(Uri url) async => (await getUrl(url)).bytes;

  /// The answer to a GET request to [url]: its status, its `Content-Type`
  /// (`null` when it has none) and its body. A status of 400 or above
  /// throws an [HttpException] naming the URL, its password and secret
  /// query parameters masked ([SecretNames.maskedUrl]), and the status,
  /// the body drained, never read; network errors propagate.
  static Future<({int status, String? contentType, Uint8List bytes})> getUrl(
    Uri url,
  ) async {
    final client = HttpClient();
    try {
      final response = await (await client.getUrl(url)).close();
      if (response.statusCode >= 400) {
        await response.drain<void>();
        final shown = SecretNames.maskedUrl('$url');
        throw HttpException(
          'Cannot read URL [$shown]: HTTP ${response.statusCode}',
          uri: Uri.parse(shown),
        );
      }
      final builder = BytesBuilder(copy: false);
      await response.forEach(builder.add);
      return (
        status: response.statusCode,
        contentType: response.headers.value(HttpHeaders.contentTypeHeader),
        bytes: builder.takeBytes(),
      );
    } finally {
      client.close();
    }
  }

  /// The body of [url] read as a property file (`.properties` or YAML):
  /// as [readUrl], and an answer that is an HTML page
  /// ([PageInsteadOfFile]) throws an [HttpException] naming the URL, its
  /// password masked, the status, the `Content-Type` and the size, never
  /// the body.
  static Future<Uint8List> readPropertyFileUrl(Uri url) async {
    final answer = await getUrl(url);
    final reason = PageInsteadOfFile.reason(
      status: answer.status,
      contentType: answer.contentType,
      size: answer.bytes.length,
    );
    if (reason != null) {
      throw HttpException(
        'Cannot read URL [${SecretNames.maskedUrl('$url')}] as a property '
        'file: $reason',
      );
    }
    return answer.bytes;
  }

  /// The status [url] answers: a `HEAD` request, repeated as a `GET` when
  /// the server rejects `HEAD` with 405 or 501, redirects followed. The
  /// body of the answer is drained, never read.
  ///
  /// Throws the [IOException] of a server that gives no answer: a
  /// connection refused or reset, a host that does not resolve, a TLS
  /// failure, a redirect loop.
  static Future<int> urlStatus(Uri url) async {
    final client = HttpClient();
    try {
      var response = await (await client.headUrl(url)).close();
      await response.drain<void>();
      if (response.statusCode == HttpStatus.methodNotAllowed ||
          response.statusCode == HttpStatus.notImplemented) {
        response = await (await client.getUrl(url)).close();
        await response.drain<void>();
      }
      return response.statusCode;
    } finally {
      client.close();
    }
  }

  /// Whether [url] is there to be read: `false` when it answers 404 or 410
  /// (the two statuses Java's `HttpURLConnection` reads as a missing file)
  /// or gives no answer at all ([urlStatus] throws); `true` for any other
  /// status, an error status included, so that the read then fails with
  /// that status instead of the resource being taken for missing.
  ///
  /// Spring's `AbstractFileResolvingResource.exists()` also takes a 404
  /// and no answer for missing, but another error status only when its
  /// answer has no body (with a body it exists, and the read fails); here
  /// the body never decides.
  static Future<bool> urlExists(Uri url) async {
    try {
      final status = await urlStatus(url);
      return status != HttpStatus.notFound && status != HttpStatus.gone;
    } on IOException {
      return false;
    }
  }

  /// [path] made absolute against the current working directory.
  static String absolute(String path) => File(path).absolute.path;

  /// The size in bytes of the file at [path]; throws when it is missing.
  static int length(String path) => File(path).lengthSync();

  /// The last modification time of the file at [path]; throws when it is
  /// missing.
  static DateTime lastModified(String path) => File(path).lastModifiedSync();

  /// The paths of all files under [directory], at any depth, with `/`
  /// separators and sorted, so results are the same on every platform.
  static List<String> listFilesRecursively(String directory) => [
    for (final entity in Directory(directory).listSync(recursive: true))
      if (entity is File) entity.path.replaceAll(r'\', '/'),
  ]..sort();

  /// The paths of the directories directly in [directory], with `/`
  /// separators and sorted; empty if [directory] does not exist or may not
  /// be read.
  static List<String> listDirectories(String directory) {
    final dir = Directory(directory);
    if (!dir.existsSync()) {
      return const [];
    }
    try {
      return [
        for (final entity in dir.listSync())
          if (entity is Directory) entity.path.replaceAll(r'\', '/'),
      ]..sort();
    } on FileSystemException {
      // Not readable (an Android app's working directory is `/`): skipped,
      // as Spring skips a directory it may not read.
      return const [];
    }
  }

  /// The paths of the files directly in [directory], with `/` separators
  /// and sorted; empty if [directory] does not exist or may not be read.
  static List<String> listFiles(String directory) {
    final dir = Directory(directory);
    if (!dir.existsSync()) {
      return const [];
    }
    try {
      return [
        for (final entity in dir.listSync())
          if (entity is File) entity.path.replaceAll(r'\', '/'),
      ]..sort();
    } on FileSystemException {
      // Not readable (an Android app's working directory is `/`): skipped,
      // as Spring skips a directory it may not read.
      return const [];
    }
  }

  /// The file path behind a `package:` [uri], looked up in the package
  /// config of the running program. `null` when it cannot be resolved,
  /// which is always the case in an AOT executable (it has no package
  /// config).
  static String? resolvePackageUri(String uri) {
    try {
      final resolved = Isolate.resolvePackageUriSync(Uri.parse(uri));
      return resolved != null && resolved.isScheme('file')
          ? resolved.toFilePath().replaceAll(r'\', '/')
          : null;
    } on Object {
      return null;
    }
  }
}
