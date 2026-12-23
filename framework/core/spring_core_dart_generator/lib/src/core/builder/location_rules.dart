import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_download.dart';

/// What every location of a configuration has to be, whatever reads it: a
/// `ResourceLocation` property, or a theme's file or image. Each problem is
/// told without the property, which the check names.
abstract final class LocationRules {
  static final _sha256 = RegExp(r'^[0-9a-fA-F]{64}$');

  /// The problem of the text [value] of a `sha256`.
  static String? sha256(String value) => _sha256.hasMatch(value)
      ? null
      : 'not a SHA-256 in hexadecimal (64 digits 0-9 and a-f)';

  /// The problem of the address [location] (`https://`, `github:`) of
  /// [property]: a malformed one, or one without TLS unless
  /// [insecureAllowed]. `null` for a location with another prefix.
  static String? address(
    String location, {
    required String property,
    required bool insecureAllowed,
  }) {
    if (!BuildDownload.isAddress(location)) {
      return null;
    }
    final Uri address;
    try {
      address = BuildDownload.address(location, property: property);
    } on ArgumentError catch (error) {
      return '${error.message} (${SecretNames.maskedUrl(location)})';
    }
    return insecureAllowed || !RemoteAddressPolicy.insecure(address)
        ? null
        : 'the connection to ${SecretNames.maskedUrl('$address')} is not '
              'secure: use https, or set ${RemoteAddressPolicy.property}=true '
              r'(${ALLOW_INSECURE:false} when the environment decides)';
  }

  /// Whether the text [value] of `spring.remote.allow-insecure` turns it
  /// on: what the start converts to `true`, or a placeholder only the start
  /// resolves.
  static bool allowsInsecure(String value) =>
      value.contains(r'${') || isTrue(value);

  /// Whether the start converts the text [value] to `true`.
  static bool isTrue(String value) =>
      const {'true', 'on', 'yes', '1'}.contains(value.trim().toLowerCase());
}
