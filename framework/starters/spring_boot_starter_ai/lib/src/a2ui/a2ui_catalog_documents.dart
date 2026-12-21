import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart' show Catalog, CatalogApi;
import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        DefaultResourceLoader,
        InitializingBean,
        ResourceLocation,
        ResourceLocations;

/// The catalog documents of other parties an `A2uiAgent` knows beside the
/// application's (`spring.ai.a2ui.catalogs`): read once, when the
/// application starts, and kept.
///
/// Each is a [ResourceLocation] read through the `ResourceLocations` bean,
/// as every location of the configuration: `resources:`, `https://` (with
/// the HTTP service group whose base URL it starts with, under the
/// RestClient starter), `github:`, a `ProtocolResolver` bean's prefix. Its
/// `sha256` pins it. A document from outside the build is at most
/// `maxBytes` (`spring.ai.a2ui.remote-catalogs.max-size`): a catalog's
/// text goes into the model's system prompt. A location that cannot be
/// read, a document too large, one that is no A2UI catalog document or
/// repeats a catalog's id fails the start, naming it and the property to
/// change; every location is checked before any is read.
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
///   final documents = A2uiCatalogDocuments([
///     const ResourceLocation(location: 'resources:a2ui/notes.json'),
///   ]);
///   await documents.afterPropertiesSet();
///   return A2uiAgent(chat, catalog, catalogs: documents.catalogs);
/// }
/// ```
final class A2uiCatalogDocuments implements InitializingBean {
  /// The documents of [locations], read by [afterPropertiesSet] through
  /// `resources` (the `ResourceLocations` of a `DefaultResourceLoader` by
  /// default), at most [maxBytes] each from outside the build.
  A2uiCatalogDocuments(
    List<ResourceLocation> locations, {
    ResourceLocations? resources,
    this.maxBytes = 256 * 1024,
  }) : locations = List.unmodifiable(locations),
       _resources = resources ?? ResourceLocations(DefaultResourceLoader());

  /// The property the locations are read from.
  static const property = 'spring.ai.a2ui.catalogs';

  /// The locations of the documents, as given.
  final List<ResourceLocation> locations;

  /// The largest document read from outside the build, in bytes.
  final int maxBytes;

  final ResourceLocations _resources;
  final _catalogs = <CatalogApi>[];

  /// The catalogs read, in the order of [locations]; empty until
  /// [afterPropertiesSet] has run.
  List<CatalogApi> get catalogs => List.unmodifiable(_catalogs);

  /// Reads every document of [locations], once.
  @override
  Future<void> afterPropertiesSet() async {
    if (_catalogs.isNotEmpty || locations.isEmpty) {
      return;
    }
    _resources.check({
      for (final (index, location) in locations.indexed)
        '$property[$index]': location,
    });
    final read = <CatalogApi>[];
    for (final (index, location) in locations.indexed) {
      final name = '$property[$index]';
      final bytes = await _resources.readAsBytes(location, property: name);
      if (bytes.length > maxBytes &&
          !ResourceLocations.isInTheBuild(location.location)) {
        throw StateError(
          'The A2UI catalog $location of $name is over '
          'spring.ai.a2ui.remote-catalogs.max-size ($maxBytes bytes)',
        );
      }
      final CatalogApi catalog;
      try {
        catalog = Catalog.fromJson(
          (jsonDecode(utf8.decode(bytes)) as Map<Object?, Object?>).cast(),
        );
      } on Object catch (error) {
        throw StateError(
          'The A2UI catalog $location of $name is no A2UI catalog '
          "document: ${'$error'.split('\n').first}",
        );
      }
      if (read.any((other) => other.id == catalog.id)) {
        throw StateError(
          'Two A2UI catalogs of $property have the id ${catalog.id}: list '
          'each once',
        );
      }
      read.add(catalog);
    }
    _catalogs.addAll(read);
  }
}
