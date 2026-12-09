import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/repository/sort.dart';
import 'package:spring_boot_starter_data/src/store/data_store.dart';

/// What a DTO projection reads of an entity: some of its columns, and of
/// some of its collections of children (`@MappedCollection`) what the
/// projection of a child reads.
///
/// ```dart
/// // class SectionCard { SectionCard(this.name, this.instruments); ... }
/// // class InstrumentName { InstrumentName(this.name); ... }
/// EntityProjection(
///   [section.property('name')!],
///   children: {
///     section.property('instruments')!: EntityProjection([
///       instrument.property('name')!,
///     ]),
///   },
/// );
/// ```
final class EntityProjection {
  /// Reads the columns of [properties] and the collections of [children].
  const EntityProjection(this.properties, {this.children = const {}});

  /// The properties of the entity that are columns, taken by their names.
  final List<PersistentProperty> properties;

  /// The collections of children taken, each with what it reads of a
  /// child: null for the whole child (the projection takes the child
  /// entity itself).
  final Map<PersistentProperty, EntityProjection?> children;
}

/// A [DataStore] that reads only what a DTO projection takes of an
/// entity: the rows of a derived find whose method returns a class of the
/// application instead of the entity:
///
/// ```dart
/// Future<List<SectionCard>> findByName(String name);
/// ```
///
/// A store without it reads the aggregates whole, and the repository
/// builds the projection from them; this one asks for fewer columns (the
/// REST API's `select=`, with the children embedded).
///
/// Spring (Java): the `ReturnedType` input properties a store module
/// selects for a DTO projection (`PartTreeJdbcQuery`).
abstract interface class ProjectingDataStore implements DataStore {
  /// The rows of [entity] that [criteria] matches (all for none), in the
  /// order of [sort], from [offset], at most [limit], with only what
  /// [projection] reads: each row holds the columns under the names of
  /// their properties, and every collection of children under its own name:
  /// its rows (by the names of the child's properties) as a list, in the
  /// order of the key for a `List`, or for a `Map` by key (the key as the
  /// map's type has it).
  Future<List<Map<String, Object?>>> findProjected<T extends Object>(
    PersistentEntity<T> entity,
    EntityProjection projection, {
    Criteria? criteria,
    Sort sort = Sort.unsorted,
    int? offset,
    int? limit,
    bool distinct = false,
  });
}
