import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart' show Catalog, CatalogApi;
import 'package:spring_boot_dart/spring_boot_dart.dart'
    show DefaultResourceLoader, InitializingBean, ResourceLoader;
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show HttpMethod, HttpRequest, HttpTransport;

/// The catalog documents of other parties an `A2uiAgent` knows beside the
/// application's (`spring.ai.a2ui.catalogs`): read once, when the
/// application starts, and kept.
///
/// A `resources:` location is read from the application's resources, with
/// no network. An `https://` URL is read through the [HttpTransport] only
/// when its origin is one of the allowed origins
/// (`spring.ai.a2ui.remote-catalogs.allowed-origins`), and at most
/// `maxBytes` of it (`spring.ai.a2ui.remote-catalogs.max-size`): a
/// catalog's text goes into the model's system prompt, so one from a URL
/// is untrusted input. Any other location, a URL of another origin, a
/// document too large, one that cannot be read, is no A2UI catalog
/// document or repeats a catalog's id fails the start with a `StateError`
/// that names it and the property to change.
///
/// ```dart
/// // Declarative: the starter's a2uiCatalogDocuments bean, of
/// // spring.ai.a2ui.catalogs, given to its a2uiAgent bean.
/// //
/// // Programmatic: documents of the resources, read before an agent is made.
/// Future<A2uiAgent> notesAgent(
///   ChatClient chat,
///   A2uiCatalogSchema catalog,
/// ) async {
///   final documents = A2uiCatalogDocuments(['resources:a2ui/notes.json']);
///   await documents.afterPropertiesSet();
///   return A2uiAgent(chat, catalog, catalogs: documents.catalogs);
/// }
/// ```
final class A2uiCatalogDocuments implements InitializingBean {
  /// The documents of [locations], read by [afterPropertiesSet]: those of
  /// `resources:` with [resources] (a `DefaultResourceLoader` by default),
  /// those of `https://` with `transport`, of [allowedOrigins] only, at
  /// most [maxBytes] each.
  A2uiCatalogDocuments(
    List<String> locations, {
    ResourceLoader? resources,
    this._transport,
    Iterable<String> allowedOrigins = const [],
    this.maxBytes = 256 * 1024,
  }) : locations = List.unmodifiable(locations),
       _resources = resources ?? DefaultResourceLoader(),
       allowedOrigins = Set.unmodifiable(allowedOrigins.map(_origin));

  /// The locations of the documents, as given.
  final List<String> locations;

  /// The https origins whose documents are read.
  final Set<String> allowedOrigins;

  /// The largest document read from a URL, in bytes.
  final int maxBytes;

  final ResourceLoader _resources;
  final HttpTransport? _transport;
  final _catalogs = <CatalogApi>[];

  /// The catalogs read, in the order of [locations]; empty until
  /// [afterPropertiesSet] has run.
  List<CatalogApi> get catalogs => List.unmodifiable(_catalogs);

  /// Reads every document of [locations], once.
  @override
  Future<void> afterPropertiesSet() async {
    if (_catalogs.isNotEmpty) {
      return;
    }
    final read = <CatalogApi>[];
    for (final location in locations) {
      final document = await _read(location.trim());
      final CatalogApi catalog;
      try {
        catalog = Catalog.fromJson(
          (jsonDecode(document) as Map<Object?, Object?>).cast(),
        );
      } on Object catch (error) {
        throw StateError(
          'The A2UI catalog $location of spring.ai.a2ui.catalogs is no A2UI '
          'catalog document: ${'$error'.split('\n').first}',
        );
      }
      if (read.any((other) => other.id == catalog.id)) {
        throw StateError(
          'Two A2UI catalogs of spring.ai.a2ui.catalogs have the id '
          '${catalog.id}: list each once',
        );
      }
      read.add(catalog);
    }
    _catalogs.addAll(read);
  }

  Future<String> _read(String location) async {
    if (location.startsWith('resources:')) {
      final resource = _resources.getResource(location);
      if (!resource.exists()) {
        throw StateError(
          'The A2UI catalog $location of spring.ai.a2ui.catalogs is not in '
          "the application's resources (lib/resources/)",
        );
      }
      return resource.readAsStringSync();
    }
    final url = Uri.tryParse(location);
    if (url == null || url.scheme != 'https' || url.host.isEmpty) {
      throw StateError(
        'The A2UI catalog $location of spring.ai.a2ui.catalogs is no '
        'resources: location and no https:// URL',
      );
    }
    if (!allowedOrigins.contains(url.origin)) {
      throw StateError(
        'The A2UI catalog $location of spring.ai.a2ui.catalogs is of the '
        'origin ${url.origin}, which '
        'spring.ai.a2ui.remote-catalogs.allowed-origins does not allow: add '
        "it there to read the catalog (its text goes into the model's "
        'prompt)',
      );
    }
    final transport =
        _transport ??
        (throw StateError(
          'The A2UI catalog $location of spring.ai.a2ui.catalogs is a URL, '
          'and there is no HttpTransport bean to read it with',
        ));
    final response = await transport.stream(
      HttpRequest(method: HttpMethod.get, url: url),
    );
    if (!response.isSuccess) {
      await response.body.drain<void>().catchError((Object _) {});
      throw StateError(
        'The A2UI catalog $location of spring.ai.a2ui.catalogs could not be '
        'read: HTTP ${response.statusCode.value}',
      );
    }
    final bytes = <int>[];
    await for (final chunk in response.body) {
      bytes.addAll(chunk);
      if (bytes.length > maxBytes) {
        throw StateError(
          'The A2UI catalog $location of spring.ai.a2ui.catalogs is over '
          'spring.ai.a2ui.remote-catalogs.max-size ($maxBytes bytes)',
        );
      }
    }
    return utf8.decode(bytes);
  }

  // [origin] as `https://host[:port]`; anything else is refused.
  static String _origin(String origin) {
    final uri = Uri.tryParse(origin.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError.value(
        origin,
        'allowedOrigins (spring.ai.a2ui.remote-catalogs.allowed-origins)',
        'is not an https origin (https://host or https://host:port)',
      );
    }
    return uri.origin;
  }
}
