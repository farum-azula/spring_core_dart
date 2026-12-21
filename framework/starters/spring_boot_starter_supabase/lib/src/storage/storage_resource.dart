import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/src/storage/storage_template.dart';

/// An object of a Supabase Storage bucket seen as a `Resource`: what a
/// `supabase-storage:<bucket>/<path>` location gives.
///
/// Anything that takes a location reads it the way it reads a file: a
/// WebAssembly module of `spring_ffi_core`, a template, `@Value` with a
/// `Resource` parameter, `context.getResource(...)`.
///
/// ```yaml
/// spring:
///   ffi:
///     modules:
///       thumbnails:
///         location: supabase-storage:modules/thumbnails.wasm
///         sha256: 9f2c...
/// ```
///
/// ```dart
/// @Component()
/// class Terms {
///   Terms(@Value('supabase-storage:legal/terms.md') this.text);
///   final Resource text;
///
///   Future<String> read() => text.readAsString();
/// }
/// ```
///
/// The object is downloaded when it is read, through the
/// [StorageTemplate] bean: as the service role when
/// `spring.supabase.service-role-key` is set (a server reading its own
/// private buckets), otherwise with the caller's credentials (the anon key
/// at start). Reading is asynchronous only. [exists] cannot ask the
/// project synchronously and returns `true`; reading a missing object
/// fails with a `StorageException`.
///
/// Spring has no counterpart; it is a `ProtocolResolver` of the kind
/// Spring Cloud AWS registers for `s3://`.
final class SupabaseStorageResource extends AbstractResource {
  /// The object at [path] of [bucket], downloaded with the template
  /// `storage` returns, as the service role when [serviceRole] is `true`.
  SupabaseStorageResource({
    required this.bucket,
    required this.path,
    required this._storage,
    this.serviceRole = false,
  });

  /// The bucket the object is in.
  final String bucket;

  /// The object's path in [bucket] (`modules/thumbnails.wasm`).
  final String path;

  /// Whether the object is read as the service role.
  final bool serviceRole;

  final StorageTemplate Function() _storage;

  @override
  bool exists() => true;

  @override
  String? get filename => path.split('/').last;

  @override
  String get description => 'Supabase Storage object [$bucket/$path]';

  @override
  Uri? get uri => Uri(
    scheme: SupabaseStorageProtocolResolver.scheme,
    path: '$bucket/$path',
  );

  @override
  Future<Uint8List> readAsBytes() {
    final storage = _storage();
    final template = serviceRole ? storage.asServiceRole() : storage;
    return template.downloadBytes(bucket, path);
  }

  @override
  Resource createRelative(String relativePath) {
    final slash = path.lastIndexOf('/');
    final directory = slash < 0 ? '' : path.substring(0, slash + 1);
    return SupabaseStorageResource(
      bucket: bucket,
      path: '$directory$relativePath',
      storage: _storage,
      serviceRole: serviceRole,
    );
  }
}

/// Turns `supabase-storage:<bucket>/<path>` locations into
/// [SupabaseStorageResource]s.
///
/// The starter declares one as the `supabaseStorageProtocolResolver` bean,
/// and the application context asks every `ProtocolResolver` bean, so
/// every location of the configuration (a WebAssembly module, a theme, an
/// A2UI catalog, a `@Value` resource) may name Storage; applications do
/// not create it. It reads as the service role when
/// `spring.supabase.service-role-key` is set. A location without a bucket
/// or a path (`supabase-storage:modules`, `supabase-storage:/a.wasm`) is
/// an `ArgumentError`.
final class SupabaseStorageProtocolResolver implements ProtocolResolver {
  /// A resolver whose resources download with the template `storage`
  /// returns, as the service role when [serviceRole] is `true`.
  const SupabaseStorageProtocolResolver({
    required this._storage,
    this.serviceRole = false,
  });

  /// The scheme of the locations it handles, `supabase-storage`.
  static const scheme = 'supabase-storage';

  /// The prefix of the locations it handles, `supabase-storage:`.
  static const prefix = '$scheme:';

  /// The property whose presence makes the resources read as the service
  /// role.
  static const serviceRoleKeyProperty = 'spring.supabase.service-role-key';

  /// Whether its resources are read as the service role.
  final bool serviceRole;

  final StorageTemplate Function() _storage;

  @override
  Resource? resolve(String location, ResourceLoader resourceLoader) {
    if (!location.startsWith(prefix)) {
      return null;
    }
    final object = location.substring(prefix.length);
    final slash = object.indexOf('/');
    if (slash <= 0 || slash == object.length - 1) {
      throw ArgumentError.value(
        location,
        'location',
        'a Supabase Storage location is $prefix<bucket>/<path>',
      );
    }
    return SupabaseStorageResource(
      bucket: object.substring(0, slash),
      path: object.substring(slash + 1),
      storage: _storage,
      serviceRole: serviceRole,
    );
  }
}
