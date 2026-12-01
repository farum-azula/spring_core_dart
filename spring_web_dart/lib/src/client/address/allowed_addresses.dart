import 'package:spring_web_dart/src/client/address/inet_address_filter.dart';
import 'package:spring_web_dart/src/client/address/ip_address.dart';
import 'package:spring_web_dart/src/client/http_transport.dart';

/// The hosts and addresses an HTTP transport may call: every other one is
/// denied, private networks and loopback included. The guard against
/// server-side request forgery (SSRF), where a URL that comes from outside
/// makes a server call into its own network or its cloud's metadata
/// service.
///
/// An entry is one of:
///
/// - a host name, `api.neon.books` (any case, a trailing dot ignored);
///   `*.neon.books` for its subdomains (not `neon.books` itself); `*` for
///   any host name and any public address;
/// - an address literal, `203.0.113.7` or `2001:db8::7` (`[2001:db8::7]`);
/// - a CIDR block, `10.0.0.0/8` or `fd00::/8`;
/// - a URL, whose host and port are taken (`https://api.neon.books` is
///   `api.neon.books:443`, `http://localhost:11434` is `localhost:11434`;
///   `ws` and `wss` default to the ports of `http` and `https`). A URL on
///   port 0 allows nothing: no call reaches port 0, and a base URL that
///   names the application's own `server.port=0` (a port chosen when the
///   server starts) is such a URL.
///
/// A host name or an address literal may name a port: `localhost:11434`,
/// `*.neon.books:8443`, `203.0.113.7:8080`, `[2001:db8::7]:9000`. It is
/// then allowed on that port only; without one, on every port. A CIDR
/// block and `*` take no port.
///
/// The rules:
///
/// 1. The host of the URL must be on the list, on the URL's port (the
///    scheme's when it writes none, 80 for `http` and `ws`, 443 for
///    `https` and `wss`): by name, or, for an address literal,
///    by an address or block that holds it (or `*` for a public one). A
///    relative URL (no host: in a browser, the page's own origin) is
///    allowed.
/// 2. On `dart:io` the transport resolves a host name itself, checks every
///    address it gets and connects to an address it checked, never to
///    what a second lookup might return (DNS rebinding). Each redirect is
///    checked the same way.
/// 3. A public address of an allowed host is allowed. An address of
///    [restrictedBlocks] (loopback, private networks, link-local, cloud
///    metadata, ...) is denied unless an address or block on the list
///    holds it **and lies within each restricted block the address is
///    in**: `10.0.0.0/8` opens `10.1.2.3`, `0.0.0.0/0` opens no private
///    address, and `169.254.0.0/16` does not open the metadata address
///    `169.254.169.254`, which only an entry of its own opens. The one
///    exception: an allowed `localhost` (or `*.localhost`) may resolve
///    to loopback.
/// 4. When [filter] is set, every address must also match it.
///
/// An IPv6 address that carries an IPv4 one (`::ffff:127.0.0.1`, NAT64,
/// 6to4) counts as that IPv4 address.
///
/// In a browser (`FetchHttpTransport`) and other `fetch` runtimes the
/// transport cannot resolve names: only rule 1 is checked, so a host on the
/// list is trusted to resolve to what it should; list only hosts you
/// control. A browser also follows redirects by itself, without showing
/// them; a server runtime (Deno, workerd, Node) gets them one by one, and
/// each is checked.
///
/// A denied call fails with a [FilteredHostException] that names the host,
/// the reason and [remedy] (the starter's: the property to set).
///
/// ```dart
/// final allowed = AllowedAddresses([
///   'api.neon.books',
///   'localhost:11434', // a local model server, no other local port
///   '10.20.0.0/16', // the inventory service's network
/// ]);
/// final transport = IoHttpTransport(allowedAddresses: allowed);
/// ```
///
/// Spring (Java): Spring Boot 4.1 filters the resolved addresses of its
/// HTTP clients with an `InetAddressFilter` (`HttpClientSettings`), and
/// allows everything until one is set; here everything is denied until
/// allowed, and host names are checked too.
final class AllowedAddresses {
  /// The allow list of [entries] (see the class), and [filter] that every
  /// address must also match. [remedy] ends the message of a denied call:
  /// what to change to allow it. Throws an [ArgumentError] for an entry
  /// that is none of the forms above (a path, a port that is no number
  /// from 1 to 65535, a blank).
  AllowedAddresses(
    Iterable<String> entries, {
    this.filter,
    this.remedy = 'add it to the AllowedAddresses of the HTTP transport',
  }) {
    entries.forEach(_add);
  }

  /// No host at all: every call with a host is denied.
  AllowedAddresses.none({
    this.filter,
    this.remedy = 'add it to the AllowedAddresses of the HTTP transport',
  });

  /// What every address must match besides the list; `null`: nothing more.
  final InetAddressFilter? filter;

  /// The end of the message of a denied call, saying how to allow it
  /// (`add it to spring.http.clients.allowed-addresses`).
  final String remedy;

  // Host names on every port, and on some ports.
  final _hosts = <String>{};
  final _hostPorts = <String, Set<int>>{};
  // Subdomain suffixes (`.neon.books`), on every port or on one.
  final _suffixes = <({String suffix, int? port})>[];
  // Address literals and blocks, on every port or on one.
  final _ranges = <({IpAddressRange range, int? port})>[];
  var _anyHost = false;

  /// The blocks an address is denied in unless an entry opens it (rule 3),
  /// with what each is: loopback, unspecified, private networks,
  /// link-local, cloud metadata services, shared address space, multicast,
  /// reserved and the other special-purpose blocks of RFC 6890.
  static final List<({String kind, IpAddressRange block})> restrictedBlocks = [
    for (final (kind, block) in const [
      ('loopback', '127.0.0.0/8'),
      ('loopback', '::1/128'),
      ('unspecified', '0.0.0.0/8'),
      ('unspecified', '::/128'),
      ('private', '10.0.0.0/8'),
      ('private', '172.16.0.0/12'),
      ('private', '192.168.0.0/16'),
      ('private', 'fc00::/7'),
      ('link-local', '169.254.0.0/16'),
      ('link-local', 'fe80::/10'),
      ('cloud metadata', '169.254.169.254/32'),
      ('cloud metadata', '169.254.170.2/32'),
      ('cloud metadata', 'fd00:ec2::254/128'),
      ('cloud metadata', '100.100.100.200/32'),
      ('shared address space', '100.64.0.0/10'),
      ('multicast', '224.0.0.0/4'),
      ('multicast', 'ff00::/8'),
      ('reserved', '240.0.0.0/4'),
      ('special purpose', '192.0.0.0/24'),
      ('special purpose', '192.0.2.0/24'),
      ('special purpose', '192.88.99.0/24'),
      ('special purpose', '198.18.0.0/15'),
      ('special purpose', '198.51.100.0/24'),
      ('special purpose', '203.0.113.0/24'),
      ('special purpose', '100::/64'),
      ('special purpose', '2001::/23'),
      ('special purpose', '2001:db8::/32'),
    ])
      (kind: kind, block: IpAddressRange.parse(block)),
  ];

  void _add(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(raw, 'entries', 'A blank allow-list entry');
    }
    final (entry, port) = trimmed.contains('://')
        ? _hostOfUrl(raw, trimmed)
        : _hostAndPort(raw, trimmed);
    if (port == 0) {
      return;
    }
    if (entry == '*') {
      if (port != null) {
        throw ArgumentError.value(raw, 'entries', '"*" takes no port');
      }
      _anyHost = true;
      return;
    }
    if (IpAddress.tryParse(entry) != null || entry.contains('/')) {
      if (port != null && entry.contains('/')) {
        throw ArgumentError.value(raw, 'entries', 'A CIDR block takes no port');
      }
      try {
        _ranges.add((
          range: _canonical(IpAddressRange.parse(entry)),
          port: port,
        ));
      } on FormatException {
        throw ArgumentError.value(
          raw,
          'entries',
          'Not an address literal or a CIDR block',
        );
      }
      return;
    }
    final name = _normalize(entry);
    if (name.contains(RegExp(r'[\s:/?#@\[\]]')) || name.isEmpty) {
      throw ArgumentError.value(
        raw,
        'entries',
        'Not a host name (no path or user is allowed)',
      );
    }
    if (name.startsWith('*.')) {
      _suffixes.add((suffix: name.substring(1), port: port));
    } else if (name.contains('*')) {
      throw ArgumentError.value(
        raw,
        'entries',
        'Only a leading "*." is allowed',
      );
    } else if (port == null) {
      _hosts.add(name);
    } else {
      (_hostPorts[name] ??= {}).add(port);
    }
  }

  // The host and port of a URL entry: its port, else its scheme's (none
  // for a scheme without one); port 0 for a URL that allows nothing.
  static (String, int?) _hostOfUrl(String raw, String entry) {
    final url = Uri.tryParse(entry);
    final host = url?.host ?? '';
    if (url == null || host.isEmpty) {
      throw ArgumentError.value(raw, 'entries', 'A URL without a host');
    }
    final port = _portOf(url);
    if (port != null && (port < 0 || port > 65535)) {
      throw ArgumentError.value(
        raw,
        'entries',
        'A port is a number from 1 to 65535',
      );
    }
    return (host, port);
  }

  // The port of [url]: the one it writes, else its scheme's (ws and wss
  // those of http and https); null for a scheme without one.
  static int? _portOf(Uri url) {
    if (url.hasPort) {
      return url.port;
    }
    return switch (url.scheme.toLowerCase()) {
      'http' || 'ws' => 80,
      'https' || 'wss' => 443,
      _ => null,
    };
  }

  // An entry split into its host and its port: `host:port`, `[v6]:port`,
  // `[v6]`; an IPv6 literal without brackets has no port.
  static (String, int?) _hostAndPort(String raw, String entry) {
    if (entry.startsWith('[')) {
      final end = entry.indexOf(']');
      final address = end < 0 ? '' : entry.substring(1, end);
      final rest = end < 0 ? '' : entry.substring(end + 1);
      if (end < 0 ||
          !address.contains(':') ||
          IpAddress.tryParse(address) == null ||
          (rest.isNotEmpty && !rest.startsWith(':'))) {
        throw ArgumentError.value(raw, 'entries', 'Not an IPv6 address');
      }
      return (address, rest.isEmpty ? null : _port(raw, rest.substring(1)));
    }
    final colon = entry.indexOf(':');
    if (colon < 0 || entry.indexOf(':', colon + 1) >= 0) {
      return (entry, null);
    }
    return (entry.substring(0, colon), _port(raw, entry.substring(colon + 1)));
  }

  static int _port(String raw, String text) {
    final port = RegExp(r'^\d{1,5}$').hasMatch(text) ? int.parse(text) : 0;
    if (port < 1 || port > 65535) {
      throw ArgumentError.value(
        raw,
        'entries',
        'A port is a number from 1 to 65535',
      );
    }
    return port;
  }

  static String _normalize(String host) {
    final lower = host.toLowerCase();
    return lower.endsWith('.') ? lower.substring(0, lower.length - 1) : lower;
  }

  // An IPv6 address that carries an IPv4 one counts as that IPv4 address.
  static IpAddress _canonicalAddress(IpAddress address) =>
      address.embeddedIPv4 ?? address;

  static IpAddressRange _canonical(IpAddressRange range) {
    final embedded = range.address.embeddedIPv4;
    if (embedded == null || range.prefixLength < 96) {
      return range;
    }
    return IpAddressRange(embedded, range.prefixLength - 96);
  }

  static bool _isLocalhost(String host) =>
      host == 'localhost' || host.endsWith('.localhost');

  /// Adds the host name [host] to the list from now on: a name learned at
  /// run time from a source the application trusts. The OAuth2 client adds
  /// the hosts of the endpoints a provider's discovery document names, once
  /// it has checked the document's issuer.
  ///
  /// Only a plain host name is taken: never an address literal, a block, a
  /// wildcard or a `localhost` name, so what it opens is the public
  /// addresses of that name (rule 3 still denies the restricted ones, and
  /// [filter] still applies). With a [port] it is allowed on that port
  /// only; without one, on every port. Returns whether [host] is allowed
  /// now; `false` for what it does not take (a [port] out of 1–65535
  /// too).
  bool allowHostName(String host, {int? port}) {
    final name = _normalize(host.trim());
    if (name.isEmpty ||
        IpAddress.tryParse(name) != null ||
        _isLocalhost(name) ||
        name.contains(RegExp(r'[\s:/?#@\[\]*%]')) ||
        (port != null && (port < 1 || port > 65535))) {
      return false;
    }
    if (port == null) {
      _hosts.add(name);
    } else {
      (_hostPorts[name] ??= {}).add(port);
    }
    return true;
  }

  /// Whether the host name [host] (not an address literal) is on the list
  /// on [port]; without a [port], on any port.
  bool allowsHostName(String host, {int? port}) =>
      _listsHostName(_normalize(host), port, anyPort: port == null);

  bool _listsHostName(String name, int? port, {bool anyPort = false}) {
    bool on(int? entryPort) =>
        entryPort == null || anyPort || entryPort == port;
    return _anyHost ||
        _hosts.contains(name) ||
        (anyPort
            ? _hostPorts.containsKey(name)
            : (_hostPorts[name]?.contains(port) ?? false)) ||
        _suffixes.any(
          (entry) => name.endsWith(entry.suffix) && on(entry.port),
        );
  }

  /// Checks the host of [url] on its port (rule 1), on every platform;
  /// throws a [FilteredHostException] when it is denied. A URL without a
  /// host (a relative one, resolved by a browser against the page)
  /// passes.
  void checkUrl(Uri url) {
    final host = url.host;
    if (host.isEmpty) {
      return;
    }
    final port = _portOf(url);
    final literal = IpAddress.tryParse(host);
    if (literal == null) {
      final name = _normalize(host);
      if (!_listsHostName(name, port)) {
        throw FilteredHostException(
          host,
          _listsHostName(name, port, anyPort: true)
              ? 'the host is on the allow list, but not on port $port'
              : 'the host is not on the allow list',
          remedy: remedy,
        );
      }
      return;
    }
    final reason = _denial(literal, host: null, port: port);
    if (reason != null) {
      throw FilteredHostException(
        host,
        reason,
        address: literal,
        remedy: remedy,
      );
    }
  }

  /// The addresses of [resolved] (what the host name [host] resolved to,
  /// or its literal) that may be called on [port], in their order (rules
  /// 3 and 4). Throws a [FilteredHostException] naming the first one
  /// denied when none may. Without a [port], only the entries without a
  /// port open an address.
  List<IpAddress> allowedAddressesOf(
    String host,
    Iterable<IpAddress> resolved, {
    int? port,
  }) {
    final allowed = <IpAddress>[];
    String? firstReason;
    IpAddress? firstDenied;
    final name = IpAddress.tryParse(host) == null ? _normalize(host) : null;
    for (final address in resolved) {
      final reason = _denial(address, host: name, port: port);
      if (reason == null) {
        allowed.add(address);
      } else if (firstReason == null) {
        firstReason = reason;
        firstDenied = address;
      }
    }
    if (allowed.isEmpty) {
      throw FilteredHostException(
        host,
        firstReason ?? 'the host resolved to no address',
        address: firstDenied,
        remedy: remedy,
      );
    }
    return allowed;
  }

  // Why [address] is denied on [port] (null: allowed); [host] is the
  // allowed host name it was resolved from, or null for an address
  // literal.
  String? _denial(
    IpAddress address, {
    required String? host,
    required int? port,
  }) {
    final canonical = _canonicalAddress(address);
    final restricted = [
      for (final entry in restrictedBlocks)
        if (entry.block.contains(canonical)) entry,
    ];
    final ranges = [
      for (final entry in _ranges)
        if (entry.port == null || entry.port == port) entry.range,
    ];
    if (restricted.isEmpty) {
      final listed =
          host != null ||
          _anyHost ||
          ranges.any((range) => range.contains(canonical));
      if (!listed) {
        return port != null &&
                _ranges.any((entry) => entry.range.contains(canonical))
            ? 'the address $address is on the allow list, but not on port '
                  '$port'
            : 'the address $address is not on the allow list';
      }
    } else {
      final loopbackOfLocalhost =
          host != null &&
          _isLocalhost(host) &&
          _listsHostName(host, port) &&
          restricted.every((entry) => entry.kind == 'loopback');
      final opened =
          loopbackOfLocalhost ||
          ranges.any(
            (range) =>
                range.contains(canonical) &&
                restricted.every((entry) => entry.block.covers(range)),
          );
      if (!opened) {
        final kinds = {for (final entry in restricted) entry.kind}.join(', ');
        // Opened by an entry of another port: the list has it, not here.
        final onAnotherPort =
            port != null &&
            _ranges.any(
              (entry) =>
                  entry.range.contains(canonical) &&
                  restricted.every((r) => r.block.covers(entry.range)),
            );
        if (onAnotherPort) {
          return host == null
              ? 'the address $address ($kinds) is on the allow list, but '
                    'not on port $port'
              : 'it resolves to $address ($kinds), which is on the allow '
                    'list, but not on port $port';
        }
        return '${host == null ? 'the address' : 'it resolves to'} '
            '$address ($kinds), which is denied unless the address or a '
            'block within ${restricted.last.block} is on the allow list';
      }
    }
    if (filter case final filter? when !filter.matches(address)) {
      return 'the address $address does not match the InetAddressFilter';
    }
    return null;
  }

  @override
  String toString() {
    String onPort(String host, int? port) =>
        port == null ? host : '$host:$port';
    // An address with a port is written as one, in brackets for IPv6.
    String rangeOnPort(IpAddressRange range, int? port) {
      if (port == null) {
        return '$range';
      }
      final text = '${range.address}';
      return onPort(text.contains(':') ? '[$text]' : text, port);
    }

    final entries = [
      if (_anyHost) '*',
      ..._hosts,
      for (final MapEntry(key: host, value: ports) in _hostPorts.entries)
        for (final port in ports) '$host:$port',
      for (final entry in _suffixes) onPort('*${entry.suffix}', entry.port),
      for (final entry in _ranges) rangeOnPort(entry.range, entry.port),
    ];
    return 'AllowedAddresses(${entries.join(', ')})';
  }
}

/// Thrown when a transport with [AllowedAddresses] refuses a call: its
/// host, or every address the host resolved to, is not allowed. No request
/// was sent, and another try would fail the same way, so it is not
/// retryable.
///
/// ```dart
/// try {
///   await client.get().uri('http://169.254.169.254/latest').retrieve()
///       .body<String>();
/// } on ResourceAccessException catch (error) {
///   error.cause; // a FilteredHostException
/// }
/// ```
///
/// Spring (Java): Spring Boot 4.1's `FilteredHostException`.
class FilteredHostException extends HttpTransportException {
  /// The call to [host] was refused for [reason]; [address] is the address
  /// denied, when there was one, and [remedy] says how to allow it.
  FilteredHostException(
    this.host,
    this.reason, {
    this.address,
    this.remedy = 'add it to the AllowedAddresses of the HTTP transport',
  }) : super(
         'Outgoing call to "$host" denied: $reason; $remedy',
         isRetryable: false,
       );

  /// The host of the URL, as written (a name or an address literal).
  final String host;

  /// The address that was denied, or `null` when the host name itself is
  /// not on the list.
  final IpAddress? address;

  /// Why the call was refused.
  final String reason;

  /// How to allow it: the property or the list to change.
  final String remedy;

  @override
  String toString() => 'FilteredHostException: $message';
}
