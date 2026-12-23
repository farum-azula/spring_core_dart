import 'package:spring_core_dart/spring_core_dart.dart';

/// A place a file is read from, written in the configuration: its
/// [location], any location the application context reads (`resources:`,
/// `https://`, `github:owner/repo/path@ref`, `supabase-storage:` of the
/// Supabase starter, a prefix of an application's own `ProtocolResolver`
/// bean), and the [sha256] its content must have.
///
/// A property of this type is read through the `ResourceLocations` bean,
/// so every place in the configuration works the same way: the same
/// prefixes, the same HTTP client (the RestClient starter's, with the
/// headers of the HTTP service group whose base URL the address starts
/// with), the same pin and `spring.remote.allow-insecure`. A plain value
/// is a location without a pin:
///
/// ```yaml
/// app:
///   reports:
///     template: supabase-storage:reports/template.html
///     logo:
///       location: https://cdn.example.com/private/logo.png
///       sha256: 9f2c...
/// ```
///
/// ```dart
/// @ConfigurationProperties('app.reports')
/// class ReportsProperties {
///   const ReportsProperties({required this.template, required this.logo});
///
///   final ResourceLocation template;
///   final ResourceLocation logo;
/// }
/// ```
///
/// A block of a feature that has keys of its own besides these two (a
/// WebAssembly module's `memory`, a theme's `refresh`) implements this
/// type, so the build and the editor know its keys are a location.
///
/// Spring (Java): no counterpart; a Spring Boot property of type
/// `Resource` takes a location and nothing else.
@Introspected()
class ResourceLocation {
  /// The place [location], pinned to [sha256] when given.
  const ResourceLocation({required this.location, this.sha256});

  /// Where the file is.
  final String location;

  /// The SHA-256 of the file's content, in hexadecimal: content with
  /// another digest is refused.
  final String? sha256;

  @override
  bool operator ==(Object other) =>
      other is ResourceLocation &&
      other.location == location &&
      other.sha256 == sha256;

  @override
  int get hashCode => Object.hash(location, sha256);

  /// The [location], the password and the secret query parameters of an
  /// address masked: it is part of messages.
  @override
  String toString() => SecretNames.maskedUrl(location);
}
