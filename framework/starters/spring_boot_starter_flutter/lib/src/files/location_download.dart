import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter/src/files/conditional_request.dart';

/// A file read from a location of the themes (a theme's `location`, an
/// image's): its [bytes] and, for an address, the [headers] of the
/// answer, by lowercase name.
///
/// Internal to the starter.
final class LocationDownload {
  /// A file of [bytes], with the answer's [headers].
  const LocationDownload(this.bytes, {this.headers = const {}});

  /// The content.
  final Uint8List bytes;

  /// The headers of the answer, by lowercase name; none for a location
  /// that is not an address.
  final Map<String, String> headers;

  /// The value of the header [name], whatever its case.
  String? header(String name) => headers[name.toLowerCase()];

  /// Reads [location], the value of [property], through [locations]: the
  /// prefixes of the application context, its `UrlFetcher` and
  /// `spring.remote.allow-insecure`. An address is asked with a `GET`
  /// carrying [headers] (`Accept`) and the [validators] of a cache
  /// ([askWithValidators]): `null` stands for a `304 Not Modified`. Any
  /// other location is read whole.
  ///
  /// Throws a [ResourceLocationException] for a location that cannot be
  /// read or content that is not the one pinned by its `sha256`, a
  /// [DataBufferLimitException] for an address whose answer is larger than
  /// [maxBytes] (or `spring.remote.max-size`) as soon as that is known, and
  /// a `StateError` for an answer that is not a success or another file of
  /// more than [maxBytes].
  static Future<LocationDownload?> read(
    ResourceLocations locations,
    ResourceLocation location, {
    required String property,
    required int maxBytes,
    Map<String, String> headers = const {},
    Map<String, String> validators = const {},
  }) async {
    final resource = locations.resource(location, property: property);
    final LocationDownload download;
    if (resource is UrlResource) {
      final answer = await askWithValidators(
        validators,
        (validators) => resource.fetch(
          headers: {...headers, ...validators},
          maxBytes: maxBytes,
        ),
      );
      if (answer.status == 304) {
        return null;
      }
      if (answer.status < 200 || answer.status > 299) {
        throw StateError('the server answered ${answer.status}');
      }
      download = LocationDownload(answer.bytes, headers: answer.headers);
    } else {
      final bytes = await resource.readAsBytes();
      download = LocationDownload(bytes);
    }
    final size = download.bytes.length;
    if (size > maxBytes) {
      throw StateError('the file is $size bytes; the limit is $maxBytes');
    }
    locations.verify(download.bytes, location, property: property);
    return download;
  }
}
