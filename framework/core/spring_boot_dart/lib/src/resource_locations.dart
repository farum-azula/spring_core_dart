import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/src/properties/resource_location.dart';
import 'package:spring_core_dart/spring_core_dart.dart';

/// Locations of the configuration that cannot be read: an empty one, a
/// prefix nothing reads, an insecure address, a pin that is missing or
/// malformed, content whose SHA-256 is not the pinned one. It lists every
/// problem at once.
final class ResourceLocationException implements Exception {
  /// The exception for [problems], one sentence each, starting with the
  /// property.
  ResourceLocationException(Iterable<String> problems)
    : problems = List.unmodifiable(problems);

  /// What is wrong, one sentence per location.
  final List<String> problems;

  @override
  String toString() {
    if (problems.length == 1) {
      return 'ResourceLocationException: ${problems.single}';
    }
    final lines = [for (final problem in problems) '  - $problem'];
    return 'ResourceLocationException: ${problems.length} locations cannot '
        'be read:\n${lines.join('\n')}';
  }
}

/// Reads every [ResourceLocation] of the configuration, the one way: the
/// application context resolves its prefix (`resources:`, `file:`,
/// `https://`, `github:owner/repo/path@ref`, any prefix of a
/// `ProtocolResolver` bean such as the Supabase starter's
/// `supabase-storage:`), the application's `UrlFetcher` reads an address
/// (the RestClient starter's: the headers, timeouts and interceptors of the
/// HTTP service group whose base URL the address starts with), and the
/// content is checked against the location's `sha256`.
///
/// Every feature that reads a file named in the configuration (a theme, an
/// image, a WebAssembly module, an A2UI catalog, a 3D model) reads it
/// through this bean, so a prefix, a header or a pin works the same way
/// everywhere. An application's own properties do too:
///
/// ```dart
/// @Service()
/// class Reports {
///   Reports(this._locations, this._properties) {
///     _locations.check({'app.reports.logo': _properties.logo});
///   }
///
///   final ResourceLocations _locations;
///   final ReportsProperties _properties;
///
///   Future<Uint8List> logo() => _locations.readAsBytes(
///     _properties.logo,
///     property: 'app.reports.logo',
///   );
/// }
/// ```
///
/// A location outside the build (not `resources:`, `asset:` or
/// `package:`) of code, which runs in the application, must be pinned:
/// pass `pinned: true`. An `http://` address is refused unless
/// `spring.remote.allow-insecure` allows it, which also allows `https://`
/// with a certificate that is not valid.
///
/// Spring (Java): no counterpart; the nearest is the `ResourceLoader` that
/// resolves a property of type `Resource`.
final class ResourceLocations {
  /// The locations [loader] resolves, under [policy].
  const ResourceLocations(
    ResourceLoader loader, {
    this.policy = const RemoteAddressPolicy(),
  }) : _loader = loader;

  /// The locations [loader] resolves, under the policy of [properties]
  /// (`spring.remote.*`): the bean `SpringApplication` and
  /// `ApplicationContextRunner` register.
  factory ResourceLocations.of(
    ResourceLoader loader,
    PropertyResolver properties,
  ) => ResourceLocations(loader, policy: RemoteAddressPolicy.of(properties));

  /// The bean's name.
  static const beanName = 'resourceLocations';

  /// The prefixes of locations inside the build, which need no pin.
  static const inTheBuild = ['resources:', 'asset:', 'package:'];

  static final _digest = RegExp(r'^[0-9a-f]{64}$');

  static const _log = SpringLog('spring_boot_dart.ResourceLocations');

  final ResourceLoader _loader;

  /// Whether insecure connections are allowed.
  final RemoteAddressPolicy policy;

  /// Whether [location] is inside the build.
  static bool isInTheBuild(String location) =>
      inTheBuild.any(location.trim().startsWith);

  /// The SHA-256 of [bytes], in hexadecimal: the value a `sha256` key
  /// pins them to.
  static String digest(List<int> bytes) => Sha256.hex(Sha256.digest(bytes));

  /// The resource at [location], the value of [property]: a
  /// [ResourceLocationException] when it cannot be read (see [check]). An
  /// address is marked as one of the configuration, so the RestClient
  /// starter allows it. Reading the resource does not check its digest:
  /// read with [readAsBytes], or check the bytes with [verify].
  Resource resource(
    ResourceLocation location, {
    required String property,
    bool pinned = false,
  }) {
    final resolved = _resolve(location, property, pinned);
    if (resolved.problems.isNotEmpty) {
      throw ResourceLocationException(resolved.problems);
    }
    return resolved.resource!;
  }

  /// Reads [location], the value of [property], and checks its content
  /// against the pinned `sha256`; with [pinned], a location outside the
  /// build must have one, and the exception names the digest of what was
  /// read, to pin after checking it.
  ///
  /// A location outside the build is read up to `spring.remote.max-size`
  /// ([RemoteAddressPolicy.maxBytes]), or to [maxBytes] when that is
  /// smaller (a negative one is none), the value of the feature's
  /// [maxSizeProperty]: an address fails as soon as its answer is known to
  /// be larger, any other location once read.
  Future<Uint8List> readAsBytes(
    ResourceLocation location, {
    required String property,
    bool pinned = false,
    int? maxBytes,
    String? maxSizeProperty,
  }) async {
    final found = resource(location, property: property);
    final most = policy.maxBytes;
    final own =
        maxBytes != null && maxBytes >= 0 && (most == null || maxBytes < most);
    final limit = own ? maxBytes : most;
    final limitProperty = own
        ? maxSizeProperty ?? property
        : RemoteAddressPolicy.maxSizeProperty;
    // Read as any other resource, so an address a cache keeps comes from it.
    final limited = found is UrlResource
        ? found.asConfigured(
            allowInsecure: policy.allowInsecure,
            maxBytes: limit,
            sha256: _pin(location),
          )
        : found;
    final Uint8List bytes;
    try {
      bytes = await limited.readAsBytes();
    } on DataBufferLimitException catch (error) {
      // A client may have a smaller limit of its own.
      final allowing = error.limit == limit ? limitProperty : 'its client';
      throw ResourceLocationException([
        _tooLarge(location, property, error.limit, allowing),
      ]);
    }
    if (limit != null &&
        bytes.length > limit &&
        !isInTheBuild(location.location)) {
      throw ResourceLocationException([
        _tooLarge(location, property, limit, limitProperty),
      ]);
    }
    verify(bytes, location, property: property, pinned: pinned);
    return bytes;
  }

  // The digest [location] is pinned to, `null` without one.
  static String? _pin(ResourceLocation location) =>
      switch (location.sha256?.trim().toLowerCase()) {
        null || '' => null,
        final digest => digest,
      };

  static String _tooLarge(
    ResourceLocation location,
    String property,
    int limit,
    String allowing,
  ) =>
      '$property (${_shown(location)}) is larger than $limit bytes, the '
      'most $allowing allows';

  // The location as a message shows it: the password and the secret query
  // parameters of an address masked.
  static String _shown(ResourceLocation location) =>
      SecretNames.maskedUrl(location.location.trim());

  /// [readAsBytes] decoded with [encoding].
  Future<String> readAsString(
    ResourceLocation location, {
    required String property,
    bool pinned = false,
    int? maxBytes,
    String? maxSizeProperty,
    Encoding encoding = utf8,
  }) async {
    final bytes = await readAsBytes(
      location,
      property: property,
      pinned: pinned,
      maxBytes: maxBytes,
      maxSizeProperty: maxSizeProperty,
    );
    return encoding.decode(bytes);
  }

  /// Forgets the copy a cache keeps of [location] (the Flutter starter keeps
  /// an address it has read), so that the next read asks the server.
  ///
  /// Call it when the content turns out to be no file of its kind: a host
  /// that once answers 200 with an error would otherwise give that error for
  /// as long as the copy is kept. It does nothing for a location that is
  /// pinned, whose content is the one its `sha256` names, nor for one that no
  /// cache keeps. A copy that cannot be removed is logged.
  ///
  /// ```dart
  /// final text = await locations.readAsString(rates, property: 'app.rates');
  /// try {
  ///   return Rates.parse(text);
  /// } on FormatException {
  ///   await locations.evict(rates);
  ///   rethrow;
  /// }
  /// ```
  Future<void> evict(ResourceLocation location) async {
    if (_pin(location) != null) {
      return;
    }
    try {
      final resource = _loader.getResource(location.location.trim());
      if (resource is UrlResource) {
        await resource.evict();
      }
    } on Object catch (error) {
      _log.warning(
        () => 'The copy of ${_shown(location)} was not removed: $error',
      );
    }
  }

  /// Checks [bytes] read from [location], the value of [property], against
  /// its `sha256`: a [ResourceLocationException] when they differ, or,
  /// with [pinned], when a location outside the build has none (it names
  /// the digest of [bytes]).
  void verify(
    List<int> bytes,
    ResourceLocation location, {
    required String property,
    bool pinned = false,
  }) {
    final expected = _pin(location);
    if (expected == null) {
      if (pinned && !isInTheBuild(location.location)) {
        final problem =
            '$property comes from outside the build (${_shown(location)}) '
            'without a sha256: set $property.sha256 to ${digest(bytes)} '
            'after checking that this is the file you expect';
        throw ResourceLocationException([problem]);
      }
      return;
    }
    final actual = digest(bytes);
    if (actual != expected) {
      final problem =
          '$property (${_shown(location)}) has the SHA-256 $actual, not the '
          '$expected of $property.sha256';
      throw ResourceLocationException([problem]);
    }
  }

  /// Checks [locations], by property, all at once: a
  /// [ResourceLocationException] lists every one that is empty, has a
  /// prefix nothing reads, a `sha256` that is not 64 hexadecimal digits,
  /// an `http://` address while `spring.remote.allow-insecure` is off, or,
  /// for a property in [pinned], no `sha256` outside the build. Allowed
  /// insecure addresses are logged as a warning. Nothing is read.
  void check(
    Map<String, ResourceLocation> locations, {
    Set<String> pinned = const {},
  }) {
    final problems = <String>[];
    final insecure = <String, Uri>{};
    for (final MapEntry(key: property, value: location) in locations.entries) {
      final resolved = _resolve(
        location,
        property,
        pinned.contains(property),
        insecureAllowed: true,
      );
      problems.addAll(resolved.problems);
      if (resolved.resource
          case UrlResource(
            :final url,
          )
          when RemoteAddressPolicy.insecure(url)) {
        insecure[property] = url;
      }
    }
    if (insecure.isNotEmpty && !policy.allowInsecure) {
      problems.add(
        'the connection is not secure: '
        '${RemoteAddressPolicy.describe(insecure)}. Use https, or set '
        '${RemoteAddressPolicy.property}=true to allow insecure connections',
      );
    }
    if (problems.isNotEmpty) {
      throw ResourceLocationException(problems);
    }
    policy.check(insecure);
  }

  _Resolved _resolve(
    ResourceLocation location,
    String property,
    bool pinned, {
    bool insecureAllowed = false,
  }) {
    final problems = <String>[];
    final path = location.location.trim();
    if (path.isEmpty) {
      return _Resolved(null, [
        '$property has no location: set $property.location',
      ]);
    }
    final sha256 = _pin(location);
    if (sha256 != null && !_digest.hasMatch(sha256)) {
      problems.add(
        '$property.sha256 is not a SHA-256 in hexadecimal (64 digits '
        '0-9 and a-f)',
      );
    }
    if (pinned && sha256 == null && !isInTheBuild(path)) {
      problems.add(
        '$property comes from outside the build (${_shown(location)}) '
        'without a sha256: set $property.sha256 to the SHA-256 of the file '
        'you expect',
      );
    }
    Resource resource;
    try {
      resource = _loader.getResource(path);
    } on FormatException catch (error) {
      // Its text quotes the address, password and all.
      problems.add(
        '$property (${_shown(location)}) is not a valid address: '
        '${error.message}. Percent-encode a #, /, ? or @ of its user or '
        'password',
      );
      return _Resolved(null, problems);
    }
    if (resource is DescriptiveResource) {
      problems.add(
        'nothing reads $property (${_shown(location)}): '
        '${resource.description}. A ProtocolResolver bean serves a prefix of '
        'your own',
      );
      return _Resolved(null, problems);
    }
    if (resource is UrlResource) {
      if (!insecureAllowed &&
          !policy.allowInsecure &&
          RemoteAddressPolicy.insecure(resource.url)) {
        problems.add(
          'the connection to $property '
          '(${SecretNames.maskedUrl('${resource.url}')}) is not secure: use '
          'https, or set ${RemoteAddressPolicy.property}=true to allow '
          'insecure connections',
        );
      }
      resource = resource.asConfigured(
        allowInsecure: policy.allowInsecure,
        maxBytes: policy.maxBytes,
        sha256: sha256,
      );
    }
    return _Resolved(resource, problems);
  }
}

final class _Resolved {
  const _Resolved(this.resource, this.problems);

  final Resource? resource;

  final List<String> problems;
}
