import 'package:spring_boot_starter_web/src/ip_range.dart';
import 'package:spring_boot_starter_web/src/ratelimit/counted_address.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// Who sent a request, as the rate limiter counts it: the address a
/// bucket keyed by `ip` belongs to.
///
/// The default ([TrustedProxyClientAddressResolver]) is the connection's
/// own address, or what the trusted proxies say. An application whose
/// front end names the client another way declares a bean of this type.
///
/// ```dart
/// // Behind a gateway whose addresses are not known, which is the only
/// // way in and writes the client's address in a header of its own, in
/// // place of any the client sent.
/// @Component()
/// class GatewayAddress implements ClientAddressResolver {
///   @override
///   String? resolve(ServerHttpRequest request) =>
///       request.headers['X-Gateway-Client'];
/// }
/// ```
///
/// The limiter counts what a resolver returns in one spelling: without a
/// port or brackets, an IPv4 address mapped into IPv6 as that IPv4
/// address, and an IPv6 address by its network, the first
/// `spring.web.rate-limit.ipv6-prefix-length` bits (64 by default; see
/// `RequestRateLimiter.ipv6PrefixLength`). So `[2001:DB8::1]:443` and
/// `2001:db8:0:0::2` share a bucket, whichever resolver found them. A
/// value that is no address (a name, `unknown`, a list of addresses) is
/// counted as it is, a client of its own: return one address. Behind
/// proxies whose addresses are known, name them instead
/// (`spring.web.rate-limit.trusted-proxies`, `client-address-header`):
/// [TrustedProxyClientAddressResolver] then reads the header.
///
/// Spring (Java): Spring Cloud Gateway's `RemoteAddressResolver`
/// (`XForwardedRemoteAddressResolver.maxTrustedIndex`).
abstract interface class ClientAddressResolver {
  /// The client's address, or `null` when it is not known.
  String? resolve(ServerHttpRequest request);
}

/// The client's address behind reverse proxies that are known
/// (`spring.web.rate-limit.trusted-proxies`,
/// `spring.web.rate-limit.client-address-header`).
///
/// - A connection that does not come from one of `trustedProxies`: its
///   own address. Its headers are not read, so a client cannot choose the
///   bucket it is counted in.
/// - A connection from a trusted proxy: the entries of [header] are read
///   from the right. The last one was added by the proxy that connected;
///   when it names another trusted proxy, the one before it was added by
///   that proxy, and so on. The first entry that is not a trusted proxy
///   is the client. Everything to the left of it is what the client
///   itself sent, and is ignored.
/// - Without trusted proxies no header is ever read.
///
/// An entry that is no address ends the walk at the proxy before it. The
/// trusted proxies are compared by their whole address. The address is
/// returned whole, in one spelling (`2001:db8:0:0:0:0:0:1`, an IPv4
/// address mapped into IPv6 as that IPv4 address); the limiter counts an
/// IPv6 client by its network (`RequestRateLimiter.ipv6PrefixLength`).
///
/// ```dart
/// final addresses = TrustedProxyClientAddressResolver(
///   trustedProxies: ['173.245.48.0/20', '2400:cb00::/32'],
/// );
/// ```
final class TrustedProxyClientAddressResolver implements ClientAddressResolver {
  /// A resolver that believes [header] from [trustedProxies] (addresses
  /// and CIDR ranges). Throws an [ArgumentError] for a range that is
  /// none.
  TrustedProxyClientAddressResolver({
    List<String> trustedProxies = const [],
    this.header = 'X-Forwarded-For',
  }) : _trusted = [
         for (final range in trustedProxies)
           if (range.trim().isNotEmpty) IpRange.parse(range.trim()),
       ];

  /// The header the proxies put the client's address in.
  final String header;

  final List<IpRange> _trusted;

  /// Whether [address] is one of the trusted proxies.
  bool isTrusted(String? address) =>
      address != null && _trusted.any((r) => r.containsAddress(address));

  bool _isTrusted(List<int> address) =>
      _trusted.any((r) => r.contains(address));

  @override
  String? resolve(ServerHttpRequest request) {
    final peer = clientAddressBytes(request.remoteAddress ?? '');
    if (peer == null) {
      return request.remoteAddress;
    }
    if (_trusted.isEmpty || !_isTrusted(peer)) {
      return clientAddressText(peer);
    }
    var client = peer;
    final entries = [
      for (final value in request.headers.getAll(header))
        for (final part in value.split(','))
          if (part.trim().isNotEmpty) part.trim(),
    ];
    for (final entry in entries.reversed) {
      final address = clientAddressBytes(entry);
      if (address == null) {
        break;
      }
      client = address;
      if (!_isTrusted(address)) {
        break;
      }
    }
    return clientAddressText(client);
  }
}
