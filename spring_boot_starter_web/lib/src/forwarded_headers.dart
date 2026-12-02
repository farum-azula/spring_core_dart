import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_web/src/dispatcher.dart';
import 'package:spring_boot_starter_web/src/ip_range.dart';
import 'package:spring_boot_starter_web/src/web_logging.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _log = SpringLog('spring.web.forwarded');

/// Who applies the headers a reverse proxy adds
/// (`server.request.header.forwarded.strategy`).
///
/// Spring Boot (Java): `ForwardedHeaderStrategy` (4.2), which replaced
/// `ServerProperties.ForwardHeadersStrategy`.
enum ForwardedHeaderStrategy {
  /// The headers are ignored, the default: the request is what reached
  /// the server. (Spring Boot, with the key not set, decides by the cloud
  /// platform it runs on; here nothing is believed until the key says so.)
  none,

  /// The headers of trusted proxies are applied by [ForwardedHeaderFilter]
  /// (Spring Boot: the web server's own support, Tomcat's
  /// `RemoteIpValve`; there is no other web server here).
  webServer,

  /// The same here (Spring Boot: Spring's `ForwardedHeaderFilter`).
  framework,
}

/// Which form of forwarded headers the proxy sends
/// (`server.request.header.forwarded.naming`). The server reads that form
/// only: the other is removed unread, so a client cannot claim through
/// the form a proxy does not clean.
///
/// Spring Boot (Java): `ForwardedRequestHeaders.Naming`; Spring
/// Framework 7.1's `ForwardedHeaderFilter(boolean useStandardHeader)`.
enum ForwardedHeaderNaming {
  /// `X-Forwarded-Proto` (or `X-Forwarded-Ssl: on`), `X-Forwarded-Host`,
  /// `X-Forwarded-Port`, `X-Forwarded-For`, and `X-Forwarded-Prefix` when
  /// it is used. The default, as in Spring Boot.
  xForwarded,

  /// `Forwarded` (RFC 7239): `proto`, `host` and `for`.
  rfc7239,
}

/// Applies the headers a trusted reverse proxy adds, so the application
/// sees the request as the client sent it: the scheme (`https` behind a
/// TLS proxy, so cookies get `Secure` and redirect URIs are `https://`),
/// the host and port, the client's address and, with [usePrefix], the
/// path the proxy serves the application under.
///
/// Read, by [naming]: `X-Forwarded-Proto` (else `X-Forwarded-Ssl: on`),
/// `X-Forwarded-Host`, `X-Forwarded-Port` and `X-Forwarded-For`; or
/// `Forwarded` (RFC 7239: `proto`, `host`, `for`). The other form is never
/// read. The headers are applied only when the direct peer is one of the
/// trusted proxies (by default loopback and private networks, as Tomcat's
/// `RemoteIpValve`): a client that reaches the server directly cannot
/// claim to be on HTTPS or to come from another address. For the scheme,
/// host and port the first value counts (the proxy in front of the
/// others); for the address, the list is read from the right and the
/// first address that is not a trusted proxy is the client. A value that
/// is not a valid scheme, host, port, address or path is ignored. Every
/// forwarded header, of either form, is removed for the rest of the
/// chain, also when the peer is not trusted, as Spring's filter removes
/// them.
///
/// With [usePrefix] (`X-Forwarded-Prefix`, the `x-forwarded` form only),
/// the request's `uri` is the prefix followed by the path inside the
/// context path (`/shop` and `/api/books` give `/shop/api/books`), so the
/// links the application builds point where the proxy serves it; routing
/// still uses the path inside the context path.
///
/// The proxy must set these headers itself, replacing what a client sent
/// (nginx `proxy_set_header`, Traefik and cloud load balancers do).
///
/// The starter adds it, first of all filters, when
/// `server.request.header.forwarded.strategy` is `web-server` or
/// `framework`, with `naming`, `use-prefix` and `trusted-proxies`
/// (addresses and CIDR ranges) of the same group.
///
/// Spring (Java): `ForwardedHeaderFilter(boolean useStandardHeader)` with
/// `setUseForwardedPrefix` (which trusts every peer: Spring Framework 7.1
/// removed the constructor that read both forms), and Tomcat's
/// `RemoteIpValve` (which trusts `internalProxies`).
final class ForwardedHeaderFilter implements WebFilter, Ordered {
  /// A filter reading the form [naming], `X-Forwarded-Prefix` too with
  /// [usePrefix], from [trustedProxies] (the default ranges when `null`).
  /// [usePrefix] with [ForwardedHeaderNaming.rfc7239] is an
  /// `ArgumentError`, as in Spring Boot.
  ForwardedHeaderFilter({
    required this.naming,
    this.usePrefix = false,
    List<String>? trustedProxies,
  }) : _trusted = [
         for (final range in trustedProxies ?? defaultTrustedProxies)
           IpRange.parse(range),
       ] {
    if (usePrefix && naming != ForwardedHeaderNaming.xForwarded) {
      throw ArgumentError.value(
        usePrefix,
        'usePrefix',
        "'usePrefix' can only be used with 'x-forwarded' naming",
      );
    }
  }

  /// The form of the headers that is read.
  final ForwardedHeaderNaming naming;

  /// Whether `X-Forwarded-Prefix` is read.
  final bool usePrefix;

  /// Loopback, private, link-local and shared (CGNAT) addresses, as
  /// Tomcat's default `internalProxies`.
  static const defaultTrustedProxies = [
    '127.0.0.0/8',
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '169.254.0.0/16',
    '100.64.0.0/10',
    '::1/128',
    'fc00::/7',
    'fe80::/10',
  ];

  /// The filter's order: before every other filter (the sessions at
  /// -1000, the security chain at -100).
  static const filterOrder = -10000;

  @override
  int get order => filterOrder;

  final List<IpRange> _trusted;

  /// Whether [address] is one of the trusted proxies.
  bool isTrusted(String? address) {
    final parsed = address == null ? null : parseIpAddress(address);
    return parsed != null && _trusted.any((r) => r.contains(parsed));
  }

  // Every forwarded header, of both forms, as Spring's filter lists them:
  // all are removed, the form of [naming] only is read.
  static const _names = [
    'forwarded',
    'x-forwarded-proto',
    'x-forwarded-ssl',
    'x-forwarded-host',
    'x-forwarded-port',
    'x-forwarded-for',
    'x-forwarded-prefix',
  ];

  @override
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
    WebFilterChain chain,
  ) async {
    final present = _names.any((n) => request.headers[n] != null);
    if (!present) {
      return await chain.doFilter(request, response);
    }
    if (!isTrusted(request.remoteAddress)) {
      _log.debug(
        'Forwarded headers from ${logSafe(request.remoteAddress)} removed '
        'unread: not a trusted proxy '
        '(server.request.header.forwarded.trusted-proxies)',
      );
      return await chain.doFilter(_Unforwarded.of(request), response);
    }
    final forwarded = _Forwarded.of(request, this);
    _log.debug(
      () =>
          'Forwarded headers applied: ${logSafe(forwarded.uri.scheme)}://'
          '${logSafe(forwarded.uri.authority)}',
    );
    return await chain.doFilter(forwarded, response);
  }
}

// A request whose forwarded headers are removed unread: they came from a
// peer that is not a trusted proxy.
final class _Unforwarded extends ServerHttpRequestDecorator {
  _Unforwarded(super.delegate, this.headers);

  factory _Unforwarded.of(ServerHttpRequest request) =>
      _Unforwarded(request, _withoutForwarded(request.headers));

  @override
  final HttpHeaders headers;
}

HttpHeaders _withoutForwarded(HttpHeaders headers) {
  final rest = HttpHeaders()..putAll(headers);
  ForwardedHeaderFilter._names.forEach(rest.remove);
  return rest;
}

final class _Forwarded extends ServerHttpRequestDecorator {
  _Forwarded(
    super.delegate,
    this.uri,
    this.remoteAddress,
    this.headers,
  );

  factory _Forwarded.of(ServerHttpRequest request, ForwardedHeaderFilter f) {
    String? proto;
    String? host;
    String? port;
    String? prefix;
    List<String> chain;
    switch (f.naming) {
      case ForwardedHeaderNaming.rfc7239:
        final elements = _forwardedElements(
          request.headers.getAll('forwarded'),
        );
        final first = elements.isEmpty
            ? const <String, String>{}
            : elements.first;
        proto = first['proto'];
        host = first['host'];
        chain = [for (final e in elements) ?e['for']];
      case ForwardedHeaderNaming.xForwarded:
        proto =
            _first(request.headers['x-forwarded-proto']) ??
            (request.headers['x-forwarded-ssl']?.trim().toLowerCase() == 'on'
                ? 'https'
                : null);
        host = _first(request.headers['x-forwarded-host']);
        port = _first(request.headers['x-forwarded-port']);
        chain = _list(request.headers.getAll('x-forwarded-for'));
        if (f.usePrefix) {
          prefix = _prefix(request.headers['x-forwarded-prefix']);
        }
    }

    var uri = request.uri;
    final scheme = proto?.toLowerCase();
    if (scheme == 'http' || scheme == 'https') {
      uri = uri.replace(scheme: scheme, port: uri.port);
      // A new scheme without a port: the scheme's own (443, 80).
      if (host == null && port == null) {
        uri = Uri(
          scheme: scheme,
          host: uri.host,
          path: uri.path,
          query: uri.hasQuery ? uri.query : null,
        );
      }
    }
    if (host != null) {
      final parsed = _hostAndPort(host);
      if (parsed != null) {
        uri = Uri(
          scheme: uri.scheme,
          host: parsed.$1,
          port: parsed.$2,
          path: uri.path,
          query: uri.hasQuery ? uri.query : null,
        );
      }
    }
    if (port != null) {
      final number = int.tryParse(port);
      if (number != null && number > 0 && number < 65536) {
        uri = uri.replace(port: number);
      }
    }
    if (prefix != null) {
      uri = uri.replace(path: '$prefix${request.path}');
    }

    // The client: from the right, the first address that is not a
    // trusted proxy.
    var client = request.remoteAddress;
    for (final entry in chain.reversed) {
      final address = _address(entry);
      if (address == null) {
        break; // `unknown`, an obfuscated name, garbage: stop at the proxy
      }
      client = address;
      if (!f.isTrusted(address)) {
        break;
      }
    }

    return _Forwarded(
      request,
      uri,
      client,
      _withoutForwarded(request.headers),
    );
  }

  // `X-Forwarded-Prefix`, as Spring's ForwardedPrefixExtractor: the
  // comma-separated prefixes joined, each without its trailing slashes.
  // Every one must be a path of plain segments (`/shop`, `/a/b`); anything
  // else (`//evil.example`, `/..`, a space) and the prefix is ignored.
  static String? _prefix(String? value) {
    if (value == null) {
      return null;
    }
    final joined = StringBuffer();
    for (final raw in value.split(',')) {
      var part = raw.trim();
      while (part.endsWith('/')) {
        part = part.substring(0, part.length - 1);
      }
      if (part.isEmpty) {
        continue;
      }
      if (!_prefixPath.hasMatch(part) ||
          part.split('/').any((s) => s == '.' || s == '..')) {
        return null;
      }
      joined.write(part);
    }
    return '$joined';
  }

  static final _prefixPath = RegExp(r"^(/[A-Za-z0-9\-._~!$&'()*+,;=:@%]+)+$");

  @override
  final Uri uri;

  @override
  final String? remoteAddress;

  @override
  final HttpHeaders headers;

  @override
  bool get isSecure => uri.scheme == 'https' || uri.scheme == 'wss';

  static String? _first(String? value) {
    final first = value?.split(',').first.trim();
    return first == null || first.isEmpty ? null : first;
  }

  static List<String> _list(List<String> values) => [
    for (final value in values)
      for (final part in value.split(','))
        if (part.trim().isNotEmpty) part.trim(),
  ];

  // RFC 7239: elements by `,`, pairs by `;`, values maybe quoted.
  static List<Map<String, String>> _forwardedElements(List<String> values) => [
    for (final element in _list(values))
      {
        for (final pair in element.split(';'))
          if (pair.indexOf('=') case final i when i > 0)
            pair.substring(0, i).trim().toLowerCase(): _unquote(
              pair.substring(i + 1).trim(),
            ),
      },
  ];

  static String _unquote(String value) =>
      value.length >= 2 && value.startsWith('"') && value.endsWith('"')
      ? value.substring(1, value.length - 1)
      : value;

  static final _hostName = RegExp(r'^[A-Za-z0-9.-]{1,253}$');

  // `host`, `host:port`, `[v6]`, `[v6]:port`; null when not valid.
  static (String, int?)? _hostAndPort(String text) {
    String host;
    String? port;
    if (text.startsWith('[')) {
      final end = text.indexOf(']');
      if (end < 0) {
        return null;
      }
      host = text.substring(1, end);
      final rest = text.substring(end + 1);
      if (rest.isNotEmpty) {
        if (!rest.startsWith(':')) {
          return null;
        }
        port = rest.substring(1);
      }
      if (parseIpAddress(host)?.length != 16) {
        return null;
      }
    } else {
      final colon = text.lastIndexOf(':');
      host = colon < 0 ? text : text.substring(0, colon);
      port = colon < 0 ? null : text.substring(colon + 1);
      if (!_hostName.hasMatch(host)) {
        return null;
      }
    }
    int? number;
    if (port != null) {
      number = int.tryParse(port);
      if (number == null || number < 1 || number > 65535) {
        return null;
      }
    }
    return (host, number);
  }

  // An address of `for`/`X-Forwarded-For`, without a port or brackets.
  static String? _address(String entry) {
    var text = entry;
    if (text.startsWith('[')) {
      final end = text.indexOf(']');
      text = end < 0 ? text : text.substring(1, end);
    } else if (text.indexOf(':') case final i
        when i > 0 && text.lastIndexOf(':') == i) {
      text = text.substring(0, i); // v4:port
    }
    return parseIpAddress(text) == null ? null : text;
  }
}
