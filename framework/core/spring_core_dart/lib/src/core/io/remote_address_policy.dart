import 'package:spring_core_dart/src/core/env/property_resolver.dart';
import 'package:spring_core_dart/src/core/log.dart';

/// A location of the configuration that is not secure while insecure
/// connections are not allowed: the application does not start.
final class InsecureConnectionException implements Exception {
  /// The [locations] that are not secure: the address each property
  /// names, by property.
  InsecureConnectionException(this.locations);

  /// The addresses that are not secure, by property.
  final Map<String, Uri> locations;

  @override
  String toString() =>
      'InsecureConnectionException: the connection is not secure: '
      '${RemoteAddressPolicy.describe(locations)}. Use https, or set '
      '${RemoteAddressPolicy.property}=true to allow insecure connections '
      '(http, and https with an invalid certificate).';
}

/// Whether the locations of the configuration (a theme, an image, a
/// WebAssembly module, a page loader) may use insecure connections:
/// `http://`, and `https://` with a certificate that is expired,
/// self-signed or for another host. Not by default: an insecure location
/// stops the start. With `spring.remote.allow-insecure=true` they work,
/// and a warning lists them.
///
/// ```yaml
/// spring:
///   remote:
///     allow-insecure: true   # a theme server of the local network
/// ```
///
/// A browser checks certificates by itself: on the web only `http://` is
/// allowed this way.
final class RemoteAddressPolicy {
  /// A policy that allows insecure connections when [allowInsecure].
  const RemoteAddressPolicy({this.allowInsecure = false});

  /// Reads [property] from [properties]; `false` when it is not set.
  factory RemoteAddressPolicy.of(PropertyResolver properties) =>
      RemoteAddressPolicy(
        allowInsecure:
            properties.getPropertyAs<bool>(property, defaultValue: false) ??
            false,
      );

  /// The property that allows insecure connections.
  static const property = 'spring.remote.allow-insecure';

  static const _log = SpringLog('spring_core_dart.RemoteAddressPolicy');

  /// Whether insecure connections are allowed.
  final bool allowInsecure;

  /// Whether [url] is reached over a connection that is not encrypted
  /// (`http:`).
  static bool insecure(Uri url) => url.scheme == 'http';

  /// Checks [locations], the address each property names: throws an
  /// [InsecureConnectionException] naming the insecure ones unless they
  /// are allowed; then logs a warning that lists them. Returns the
  /// insecure ones.
  Map<String, Uri> check(Map<String, Uri> locations) {
    final found = {
      for (final MapEntry(:key, :value) in locations.entries)
        if (insecure(value)) key: value,
    };
    if (found.isEmpty) {
      return const {};
    }
    if (!allowInsecure) {
      throw InsecureConnectionException(found);
    }
    _log.warning(
      () => 'Insecure connections are allowed ($property): ${describe(found)}',
    );
    return found;
  }

  /// [locations] as `<address> (<property>)`, comma-separated.
  static String describe(Map<String, Uri> locations) => [
    for (final MapEntry(:key, :value) in locations.entries) '$value ($key)',
  ].join(', ');
}
