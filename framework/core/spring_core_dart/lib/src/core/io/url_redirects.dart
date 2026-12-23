/// How `PlatformUrlFetcher` follows a redirect, on every platform alike:
/// at most [limit] of them, only to `http` or `https`, never from `https`
/// to `http` unless insecure connections are allowed, and the headers of
/// the request (a token, a key, a cache's validators) sent on to the same
/// origin only.
///
/// A redirect it does not follow is the answer: `UrlResource` then fails
/// with its status. The RestClient starter's fetcher follows the rule of
/// its HTTP transport instead.
///
/// Internal: shared by the `dart:io` and the `fetch` variants. Spring
/// (Java): `HttpURLConnection` follows a redirect within one protocol
/// only.
abstract final class UrlRedirects {
  /// The most redirects one request follows, as `HttpClient`'s default.
  static const int limit = 5;

  static const Set<int> _statuses = {301, 302, 303, 307, 308};

  /// Where the [status] answer with [location] to a request of [url], the
  /// [count]th redirect of the request, leads, or `null` when it is not a
  /// redirect to follow. [allowInsecure] lets `https` lead to `http`.
  static Uri? next(
    Uri url,
    int status,
    String? location, {
    required int count,
    required bool allowInsecure,
  }) {
    if (!_statuses.contains(status) || location == null || count > limit) {
      return null;
    }
    Uri target;
    try {
      target = url.resolve(location);
    } on FormatException {
      return null;
    }
    if (target.userInfo.isEmpty && sameOrigin(url, target)) {
      target = target.replace(userInfo: url.userInfo);
    }
    if (target.scheme != 'http' && target.scheme != 'https') {
      return null;
    }
    if (url.scheme == 'https' && target.scheme == 'http' && !allowInsecure) {
      return null;
    }
    return target;
  }

  /// The headers of the request to [to] after a redirect from [from]:
  /// [headers] on the same origin, none on another.
  static Map<String, String> headers(
    Uri from,
    Uri to,
    Map<String, String> headers,
  ) => sameOrigin(from, to) ? headers : const {};

  /// The end of the message of a failure with [status]: for a redirect,
  /// why it was not followed; empty otherwise.
  static String notFollowed(int status) => _statuses.contains(status)
      ? ' (a redirect not followed: to another scheme, from https to http '
            'while spring.remote.allow-insecure is off, or more than $limit)'
      : '';

  /// Whether [a] and [b] have one scheme, host and port.
  static bool sameOrigin(Uri a, Uri b) =>
      a.scheme == b.scheme &&
      a.host.toLowerCase() == b.host.toLowerCase() &&
      a.port == b.port;
}
