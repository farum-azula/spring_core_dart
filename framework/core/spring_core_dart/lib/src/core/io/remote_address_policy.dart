import 'package:spring_core_dart/src/core/convert/data_size.dart';
import 'package:spring_core_dart/src/core/env/property_resolver.dart';
import 'package:spring_core_dart/src/core/log.dart';
import 'package:spring_core_dart/src/core/secret_names.dart';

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
///
/// A location outside the build is read into memory up to [maxBytes]
/// (`spring.remote.max-size`, 64 MB unless set, `-1` for no limit), or a
/// feature's smaller limit: a larger one fails as soon as that is known.
final class RemoteAddressPolicy {
  /// A policy that allows insecure connections when [allowInsecure] and
  /// reads at most [maxBytes] of a location, `null` for no limit.
  const RemoteAddressPolicy({
    this.allowInsecure = false,
    this.maxBytes = defaultMaxBytes,
  });

  /// Reads [property] and [maxSizeProperty] from [properties]: `false`
  /// and [defaultMaxBytes] when they are not set.
  factory RemoteAddressPolicy.of(PropertyResolver properties) {
    final maxSize = properties.getPropertyAs<DataSize>(maxSizeProperty);
    return RemoteAddressPolicy(
      allowInsecure:
          properties.getPropertyAs<bool>(property, defaultValue: false) ??
          false,
      maxBytes: switch (maxSize) {
        null => defaultMaxBytes,
        DataSize(isNegative: true) => null,
        final size => size.toBytes(),
      },
    );
  }

  /// The property that allows insecure connections.
  static const property = 'spring.remote.allow-insecure';

  /// The property of the most bytes read of a location.
  static const maxSizeProperty = 'spring.remote.max-size';

  /// The most bytes read of a location when [maxSizeProperty] is not set:
  /// 64 MB.
  static const int defaultMaxBytes = 64 * 1024 * 1024;

  static const _log = SpringLog('spring_core_dart.RemoteAddressPolicy');

  /// Whether insecure connections are allowed.
  final bool allowInsecure;

  /// The most bytes read of a location outside the build; `null` for no
  /// limit.
  final int? maxBytes;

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

  /// [locations] as `<address> (<property>)`, comma-separated, the
  /// password and the secret query parameters of an address masked.
  static String describe(Map<String, Uri> locations) => [
    for (final MapEntry(:key, :value) in locations.entries)
      '${SecretNames.maskedUrl('$value')} ($key)',
  ].join(', ');
}
