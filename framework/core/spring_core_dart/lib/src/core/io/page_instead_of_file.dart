/// The rule for a property file (`.properties` or YAML) read from a URL:
/// an answer that is an HTML page is not the file.
///
/// A server can answer a file's URL with a page and a 2xx status: a
/// Wi-Fi or network sign-in portal, a corporate proxy's block page, a
/// static host (Cloudflare Pages, Netlify, Firebase Hosting) that gives
/// its `index.html` for any path it does not know, a misspelt file name
/// included. Read as YAML, such a page fails with a parse error that does
/// not say what happened; read as `.properties`, its lines become keys
/// and the real settings are silently missing. Whatever reads a property
/// file from a URL asks this rule, so the page is refused the same way
/// everywhere: `spring.config.import` (an `optional:` location and the
/// profile variants included, as a `ConfigDataLoadException`),
/// `@PropertySource` (`ignoreResourceNotFound` or not), message bundles
/// and `UrlResource.readAsPropertyFile`.
///
/// An answer is a page when its `Content-Type` is `text/html` or
/// `application/xhtml+xml`, parameters and case ignored. Any other type,
/// or none at all, is read as before: `text/plain`, `application/yaml`,
/// `application/x-yaml`, `application/octet-stream`. A page is never a
/// missing file: `optional:` and `ignoreResourceNotFound` do not skip it.
///
/// ```dart
/// final reason = PageInsteadOfFile.reason(
///   status: 200,
///   contentType: 'text/html; charset=utf-8',
///   size: 5120,
/// );
/// if (reason != null) {
///   throw StateError('Cannot read $url as a property file: $reason');
/// }
/// ```
///
/// Spring (Java): no counterpart; Spring reads whatever the URL answers.
abstract final class PageInsteadOfFile {
  /// The media types of a page.
  static const pageTypes = {'text/html', 'application/xhtml+xml'};

  /// Whether [contentType], a `Content-Type` value such as
  /// `text/html; charset=utf-8`, is a page's: its media type, without
  /// parameters and in any case, is one of [pageTypes]. `null` is not.
  static bool isPage(String? contentType) {
    if (contentType == null) {
      return false;
    }
    final semicolon = contentType.indexOf(';');
    final mediaType =
        (semicolon < 0 ? contentType : contentType.substring(0, semicolon))
            .trim()
            .toLowerCase();
    return pageTypes.contains(mediaType);
  }

  /// Why an answer of [status] with [contentType] and a body of [size]
  /// bytes cannot be read as a property file, or `null` when it can
  /// (its type is not a page's). The reason names the status, the type
  /// and the size, never the body, and says what such a page usually is;
  /// the caller names the URL.
  static String? reason({
    required int status,
    required String? contentType,
    required int size,
  }) {
    if (!isPage(contentType)) {
      return null;
    }
    return 'the server answered HTTP $status with an HTML page '
        '(Content-Type $contentType, $size bytes) instead of the file. It '
        "looks like a page that answered in the file's place: a Wi-Fi or "
        "network sign-in portal, a proxy's block page, or a static host's "
        'index page for a path it does not have (a misspelt file name). '
        'A page is never read as YAML or .properties, and is no missing '
        "file that 'optional:' or ignoreResourceNotFound skips";
  }
}
