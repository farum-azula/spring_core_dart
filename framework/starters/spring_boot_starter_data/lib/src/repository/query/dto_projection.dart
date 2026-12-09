import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/row_mapper.dart';
import 'package:spring_boot_starter_data/src/jdbc/sql_dialect.dart';
import 'package:spring_boot_starter_data/src/mapping/entity_converter.dart';
import 'package:spring_boot_starter_data/src/mapping/mapping_context.dart';
import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/repository/query/query_result_mapper.dart';
import 'package:spring_boot_starter_data/src/store/projecting_data_store.dart';

/// A class a derived find returns instead of its entity: a DTO projection
/// (Spring Data's class-based projection). Its properties take the values
/// of the entity's properties of the same names; a collection of children
/// (`@MappedCollection`) may hold a projection of the child in turn.
///
/// ```dart
/// // The entity Section(id, name, instruments) and its children
/// // Instrument(id, name, family):
/// class SectionCard {
///   SectionCard(this.name, this.instruments);
///
///   final String name;
///   final List<InstrumentName> instruments;
/// }
///
/// class InstrumentName {
///   InstrumentName(this.name);
///
///   final String name;
/// }
///
/// // Future<List<SectionCard>> findByName(String name);
/// ```
///
/// A store that is a [ProjectingDataStore] reads only what the projection
/// takes ([shape]) and the rows become the class ([fromRows]); any other
/// store reads the aggregates whole, and each becomes the class
/// ([fromEntity]).
///
/// Spring (Java): the `DtoInstantiatingConverter` of Spring Data, with the
/// input properties of the `ReturnedType`.
final class DtoProjection {
  DtoProjection._(
    this.where,
    this.entity,
    this._taken,
    this._fromValues,
    this._fromStoreRow,
  );

  /// The projection of [entity] into [type] for the method [where]
  /// (`SectionRepository.findByName`), or null after adding to [problems]
  /// a property of the class that names no property of the entity.
  ///
  /// [reader] converts the values of a store's rows (the SQL dialect, the
  /// REST API's JSON); [introspector] and [mappingContext] describe the
  /// classes.
  static DtoProjection? of({
    required String where,
    required TypeInfo<Object?> type,
    required PersistentEntity<Object> entity,
    required EntityConverter converter,
    required Introspector introspector,
    required List<String> problems,
    ColumnValueReader? reader,
    RelationalMappingContext? mappingContext,
  }) {
    final before = problems.length;
    QueryResultMapper mapper(ColumnValueReader? reader) => QueryResultMapper.of(
      where: where,
      element: type,
      entity: entity,
      converter: converter,
      introspector: introspector,
      problems: problems,
      reader: reader,
      mappingContext: mappingContext,
    );
    final fromStore = mapper(reader);
    if (problems.length > before) {
      return null;
    }
    if (fromStore.kind != QueryResultKind.dto) {
      problems.add(
        '$where: ${type.type} is no class of the application, so it is no '
        'projection of ${entity.type}',
      );
      return null;
    }
    // The types of the class's properties, as its description has them.
    final types = <String, TypeInfo<Object?>?>{
      if (fromStore.described case final described?)
        for (final property in described.properties)
          property.name: property.type
      else if (introspector.forType(type.type) case final bean?)
        for (final property in bean.properties)
          property.name: property.typeInfo,
    };
    final taken = <_Taken>[];
    for (final name in fromStore.dtoProperties) {
      final property = entity.property(name);
      if (property == null) {
        problems.add(
          '$where: ${type.type}.$name names no property of ${entity.type}: '
          'a projection takes the properties of the entity by name '
          '(${entity.properties.map((p) => p.name).join(', ')})',
        );
        continue;
      }
      DtoProjection? child;
      final childEntity = property.childEntity;
      final element = switch (types[name] ?? property.type) {
        ListType<Object?>(:final element) ||
        SetType<Object?>(:final element) => element,
        MapType<Object?, Object?>(:final value) => value,
        _ => null,
      };
      if (childEntity != null &&
          element != null &&
          element.type != childEntity.type) {
        child = of(
          where: '$where ($name)',
          type: element,
          entity: childEntity,
          converter: converter,
          introspector: introspector,
          problems: problems,
          reader: reader,
          mappingContext: mappingContext,
        );
      }
      taken.add(_Taken(name, property, child));
    }
    if (problems.length > before) {
      return null;
    }
    return DtoProjection._(
      where,
      entity,
      taken,
      mapper(null).rowMapper(),
      fromStore.rowMapper(),
    );
  }

  /// The method, for messages.
  final String where;

  /// The entity projected.
  final PersistentEntity<Object> entity;

  final List<_Taken> _taken;

  // Builds the class from the values of the entity, as they are.
  final RowMapper<Object?> _fromValues;

  // Builds the class from a store's row, converting the values.
  final RowMapper<Object?> _fromStoreRow;

  late final List<String> _names = [for (final taken in _taken) taken.name];

  /// What a [ProjectingDataStore] reads for it.
  late final EntityProjection shape = EntityProjection(
    [
      for (final taken in _taken)
        if (!taken.property.isMappedCollection) taken.property,
    ],
    children: {
      for (final taken in _taken)
        if (taken.property.isMappedCollection)
          taken.property: taken.child?.shape,
    },
  );

  /// The class built from [instance], an aggregate of [entity] as the store
  /// read it.
  Object? fromEntity(Object instance) => _fromValues(
    JdbcRow(_names, [
      for (final taken in _taken)
        _children(taken, taken.property.getValue(instance), fromRows: false),
    ]),
  );

  /// The classes built from [rows], the rows a [ProjectingDataStore] read
  /// for [shape].
  List<Object?> fromRows(
    List<Map<String, Object?>> rows,
    EntityConverter converter,
  ) => [for (final row in rows) _fromRow(row, converter)];

  Object? _fromRow(Map<String, Object?> row, EntityConverter converter) =>
      _fromStoreRow(
        JdbcRow(_names, [
          for (final taken in _taken)
            if (taken.property.isMappedCollection)
              _children(
                taken,
                row[taken.name],
                fromRows: true,
                converter: converter,
              )
            else
              row[taken.name],
        ]),
      );

  // The children of [taken] in [value] (instances of the child entity, or
  // the rows a store read) as the class's collection holds them: the
  // projections of the children, or the children themselves.
  Object? _children(
    _Taken taken,
    Object? value, {
    required bool fromRows,
    EntityConverter? converter,
  }) {
    if (value == null || !taken.property.isMappedCollection) {
      return value;
    }
    final child = taken.child;
    final childEntity = taken.property.childEntity!;
    Object? one(Object? item) => switch (item) {
      final Map<String, Object?> row when fromRows =>
        child?._fromRow(row, converter!) ??
            converter!.read<Object>(childEntity, row),
      final Object instance when child != null => child.fromEntity(instance),
      _ => item,
    };
    return switch (value) {
      final Map<Object?, Object?> map => {
        for (final MapEntry(:key, value: item) in map.entries) key: one(item),
      },
      final Set<Object?> set => {for (final item in set) one(item)},
      final Iterable<Object?> list => [for (final item in list) one(item)],
      _ => throw MappingException(
        '$where: ${taken.name} holds $value, not the children of '
        '${entity.type}',
      ),
    };
  }

  @override
  String toString() => 'DtoProjection($where)';
}

// A property of the class, the property of the entity it takes, and the
// projection of a child for a collection that holds one.
final class _Taken {
  _Taken(this.name, this.property, this.child);

  final String name;
  final PersistentProperty property;
  final DtoProjection? child;
}
