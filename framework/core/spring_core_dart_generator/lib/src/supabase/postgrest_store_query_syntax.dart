import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/data/data_schema.dart';
import 'package:spring_core_dart_generator/src/data/part_tree.dart';
import 'package:spring_core_dart_generator/src/data/part_tree_parser.dart';
import 'package:spring_core_dart_generator/src/data/store_query_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_query_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_update_syntax.dart';

/// The language of `@PostgrestQuery`, the Supabase store's own query: the
/// query parameters of the REST API, and of `@PostgrestUpdate`, the change
/// of its rows. The data part compiles the `:#{...}` expressions of both
/// as those of a `@Query`, reports the columns and resources the text
/// names that the migrations lack, and what the method does wrong
/// ([methodProblems]): the kinds of `count`, `exists`, `delete` and
/// `@PostgrestUpdate` together, a write without a filter, a result its
/// kind cannot give, a window beside a `Pageable`, a change of a column
/// the entity lacks, of an entity with `@Version`, a delete of an
/// aggregate. The starter checks the same when the repository is created.
///
/// ```dart
/// const syntax = PostgrestStoreQuerySyntax();
/// syntax.expressions('title=eq.:#{#title.trim()}'); // [#title.trim()]
/// ```
final class PostgrestStoreQuerySyntax extends StoreQuerySyntax {
  /// The syntax; it keeps no state.
  const PostgrestStoreQuerySyntax();

  @override
  String? textOf(DartObject annotation) =>
      annotation.getField('value')?.toStringValue();

  @override
  List<String> expressions(String text) =>
      PostgrestQuerySource.parse(text).expressions;

  @override
  List<String> partExpressions(DartObject part) => switch (textOf(part)) {
    final text? => PostgrestUpdateSource.parse(text).expressions,
    null => const [],
  };

  @override
  List<String> schemaProblems(
    String text, {
    required String where,
    required DataSchema schema,
    required String table,
  }) => [
    for (final problem in postgrestSchemaProblems(
      PostgrestQuerySource.parse(text),
      schema,
      table,
    ))
      '$where ${problem.message}',
  ];

  @override
  Iterable<String> objectParameters(StoreQueryMethodSource method) => [
    ?_updateOf(method)?.object,
  ];

  @override
  List<String> methodProblems(StoreQueryMethodSource method) {
    final check = _MethodCheck(method, _updateOf(method));
    final problems = <String>[];
    void problem(String reason) => problems.add('${method.where}: $reason');
    final kinds = [
      if (check.flag('count')) const _Count(),
      if (check.flag('exists')) const _Exists(),
      if (check.flag('delete')) const _Delete(),
      if (check.updates > 0) const _Update(),
    ];
    if (kinds.length > 1) {
      problem(
        '${kinds.map((k) => k.name).join(' and ')} on one method: a '
        '@PostgrestQuery reads, counts (count: true), tells whether a row '
        'matches (exists: true), deletes (delete: true) or changes '
        '(@PostgrestUpdate), one of them; keep one',
      );
    }
    if (check.updates > 1) {
      problem(
        '${check.updates} @PostgrestUpdate on one method: it makes one '
        'change; keep one',
      );
    }
    (kinds.firstOrNull ?? const _Read()).check(check, problems.add);
    return problems;
  }

  // The `@PostgrestUpdate` of [method], read; null for none.
  static PostgrestUpdateSource? _updateOf(StoreQueryMethodSource method) {
    for (final part in method.parts) {
      if (part.name == 'PostgrestUpdate') {
        final text = part.annotation.getField('value')?.toStringValue();
        return text == null ? null : PostgrestUpdateSource.parse(text);
      }
    }
    return null;
  }
}

// What the checks of a kind look at.
final class _MethodCheck {
  _MethodCheck(this.method, this.update)
    : source = PostgrestQuerySource.parse(method.text);

  final StoreQueryMethodSource method;
  final PostgrestUpdateSource? update;
  final PostgrestQuerySource source;

  // `Notes.unpin: @PostgrestQuery`.
  String get at => '${method.where}: @${method.annotationName}';

  bool flag(String name) =>
      method.annotation.getField(name)?.toBoolValue() ?? false;

  int? get maxAffected =>
      method.annotation.getField('maxAffected')?.toIntValue();

  int get updates =>
      method.parts.where((part) => part.name == 'PostgrestUpdate').length;

  // The text's order and window, in the order of the text.
  List<String> get windowKeys => [
    for (final key in source.keys)
      if (const {'order', 'limit', 'offset'}.contains(key)) key,
  ];

  bool get returnsNothing => method.element == null;

  bool returnsOne(bool Function(DartType) type) =>
      method.shape == ResultShape.single &&
      method.element != null &&
      type(method.element!);

  bool get returnsRows => method.shape == ResultShape.list;

  // Whether the rows are read into something else than the entity: a
  // class of the application, or a simple type.
  bool get readsDto =>
      returnsRows &&
      method.element != null &&
      !method.entity.isEntity(method.element!);

  // What the method does, after "this method": `reads`.
  void noMaxAffected(String verb, void Function(String) problem) {
    if (maxAffected != null) {
      problem(
        '$at: maxAffected bounds a write (delete: true, or a '
        '@PostgrestUpdate), and this method $verb: remove it',
      );
    }
  }
}

// What a `@PostgrestQuery` does with the rows of its text, for its checks:
// the build's half of the starter's operations, with the same sentences.
sealed class _Kind {
  const _Kind();

  String get name;

  void check(_MethodCheck check, void Function(String) problem);
}

final class _Read extends _Kind {
  const _Read();

  @override
  String get name => 'a read';

  @override
  void check(_MethodCheck check, void Function(String) problem) {
    check.noMaxAffected('reads', problem);
    final pageable = check.method.pageable;
    if (pageable == null) {
      return;
    }
    for (final key in check.windowKeys) {
      problem(
        "${check.at} has $key beside the Pageable parameter '$pageable', "
        'which gives the order and the window: remove $key from the text, '
        'or the Pageable',
      );
    }
  }
}

// A count and a test of existence: one answer of a type, no window.
sealed class _OneAnswer extends _Kind {
  const _OneAnswer();

  String get flag;

  String get verb;

  String get resultName;

  String get gives;

  bool isResult(DartType type);

  @override
  void check(_MethodCheck check, void Function(String) problem) {
    check.noMaxAffected(verb, problem);
    if (!check.returnsOne(isResult)) {
      problem(
        '${check.at}: $flag gives $gives: the method returns '
        'Future<$resultName>',
      );
    }
    if (check.windowKeys.isNotEmpty) {
      problem(
        '${check.at}: $flag reads every row the filters match: no order, '
        'limit or offset (it has ${check.windowKeys.join(', ')})',
      );
    }
    if (check.method.pageable case final pageable?) {
      problem(
        "${check.at}: $flag takes no Pageable ('$pageable'): it reads every "
        'row the filters match',
      );
    }
  }
}

final class _Count extends _OneAnswer {
  const _Count();

  @override
  String get name => 'count';

  @override
  String get flag => 'count: true';

  @override
  String get verb => 'counts';

  @override
  String get resultName => 'int';

  @override
  String get gives => 'the number of rows the filters match';

  @override
  bool isResult(DartType type) => type.isDartCoreInt;
}

final class _Exists extends _OneAnswer {
  const _Exists();

  @override
  String get name => 'exists';

  @override
  String get flag => 'exists: true';

  @override
  String get verb => 'tells whether a row matches';

  @override
  String get resultName => 'bool';

  @override
  String get gives => 'whether a row matches the filters';

  @override
  bool isResult(DartType type) => type.isDartCoreBool;
}

// A write: a DELETE or a PATCH of the rows the filters match.
sealed class _Write extends _Kind {
  const _Write();

  // What it does to a row: `delete`, `change`.
  String get act;

  @override
  void check(_MethodCheck check, void Function(String) problem) {
    final at = check.at;
    final keys = check.source.keys;
    final maxAffected = check.maxAffected;
    if (check.source.filters.isEmpty) {
      problem(
        '$at: $name needs a filter, and the text has none: it would $act '
        'every row of the table. Write the filter of the rows to $act '
        '(id=eq.:id)',
      );
    }
    if (check.windowKeys.isNotEmpty) {
      problem(
        '$at: a write takes no order, limit or offset (it has '
        '${check.windowKeys.join(', ')}): the REST API leaves them out of a '
        'DELETE or a PATCH and would $act every row the filters match. '
        'Narrow the filters, or bound the write with maxAffected: n, which '
        'fails and changes nothing when more rows match',
      );
    }
    if (keys.contains('select') && !check.readsDto) {
      problem(
        '$at: select in a write reads the rows it returns into a class of '
        'yours: return Future<List<T>> of that class, or remove select (the '
        'entity comes back whole)',
      );
    }
    if (check.method.pageable case final pageable?) {
      problem(
        "$at: a write takes no Pageable ('$pageable'): it changes every row "
        'its filters match (maxAffected bounds how many)',
      );
    }
    if (!check.returnsNothing &&
        !check.returnsOne((type) => type.isDartCoreInt) &&
        !check.returnsRows) {
      problem(
        '$at: a write returns Future<void> (nothing), Future<int> (the '
        'number of rows changed) or Future<List<T>> (the rows)',
      );
    }
    if (maxAffected != null && maxAffected < 1) {
      problem('$at: maxAffected is $maxAffected: a bound is one row or more');
    }
  }
}

final class _Delete extends _Write {
  const _Delete();

  @override
  String get name => 'delete';

  @override
  String get act => 'delete';

  @override
  void check(_MethodCheck check, void Function(String) problem) {
    super.check(check, problem);
    final entity = check.method.entity;
    if (entity.properties.any((p) => p.isMappedCollection)) {
      problem(
        '${check.at}: ${entity.name} has a @MappedCollection: a root and its '
        'children are deleted together, in a transaction, and every call of '
        "the database's REST API is a transaction of its own. Delete the "
        'aggregate in one database function called with @Procedure, or use '
        'the SQL path (spring.supabase.db.url)',
      );
    }
  }
}

final class _Update extends _Write {
  const _Update();

  @override
  String get name => '@PostgrestUpdate';

  @override
  String get act => 'change';

  @override
  void check(_MethodCheck check, void Function(String) problem) {
    super.check(check, problem);
    final method = check.method;
    final entity = method.entity;
    final where = method.where;
    if (entity.properties.where((p) => p.isVersion).firstOrNull
        case final version?) {
      problem(
        '$where: @PostgrestUpdate changes ${entity.name}, which has @Version '
        '(${version.name}): the change cannot say version = version + 1, so '
        'the optimistic lock would be bypassed. Change it with save, or in '
        'a database function called with @Procedure',
      );
    }
    final update = check.update;
    if (update == null) {
      return;
    }
    final byColumn = <String, StoredProperty>{};
    var everyColumnKnown = true;
    for (final property in entity.columns) {
      final column = method.columnOf(property);
      if (column == null) {
        everyColumnKnown = false;
      } else {
        byColumn[column] = property;
      }
    }
    for (final column in update.columns) {
      final property = byColumn[column.name];
      if (property != null) {
        _checkValue(check, column, property, problem);
        continue;
      }
      if (entity.property(column.name) case final collection?
          when collection.isMappedCollection) {
        problem(
          '$where: @PostgrestUpdate sets ${column.name}, a @MappedCollection '
          'of ${entity.name}: a change through the REST API changes only the '
          "root's columns; change the children in a database function "
          'called with @Procedure',
        );
        continue;
      }
      if (!everyColumnKnown) {
        continue;
      }
      final near = closestName(column.name, byColumn.keys);
      problem(
        '$where: @PostgrestUpdate sets the column ${column.name}, which '
        '${entity.name} has no property for'
        '${near == null ? '' : "; did you mean '$near'?"} (its columns: '
        '${byColumn.keys.join(', ')})',
      );
    }
    if (update.object case final name?) {
      _checkObject(check, name, problem);
    }
  }

  // The parameter that is the value of [column] (`"done": :done`), whose
  // type is the one of the column's [property].
  static void _checkValue(
    _MethodCheck check,
    PostgrestUpdateColumn column,
    StoredProperty property,
    void Function(String) problem,
  ) {
    final method = check.method;
    final parameter = method.parameters
        .where((p) => p.name == column.parameter)
        .firstOrNull;
    if (parameter == null || _sameType(parameter.type, property.type)) {
      return;
    }
    problem(
      '${method.where}: @PostgrestUpdate writes the parameter '
      "'${parameter.name}' (${parameter.type.getDisplayString()}) to "
      '${column.name}, the column of ${method.entity.name}.${property.name} '
      '(${property.type.getDisplayString()}): pass a value of that type',
    );
  }

  // The class of the parameter [name], the whole change: each of its
  // properties is a column of the entity, of the type of the entity's
  // property.
  static void _checkObject(
    _MethodCheck check,
    String name,
    void Function(String) problem,
  ) {
    final method = check.method;
    final entity = method.entity;
    final where = method.where;
    final parameter = method.parameters
        .where((p) => p.name == name)
        .firstOrNull;
    if (parameter == null) {
      return;
    }
    final type = parameter.type;
    if (type is! InterfaceType ||
        type.element.library.isInSdk ||
        type.isDartCoreObject) {
      problem(
        "$where: @PostgrestUpdate writes the parameter '$name' as a whole "
        'object, and ${type.getDisplayString()} is no class of yours: pass '
        'a class whose properties are the columns to change',
      );
      return;
    }
    final columns = [
      for (final property in entity.columns) property.name,
    ];
    final properties = _readableProperties(type);
    if (properties.isEmpty) {
      problem(
        "$where: @PostgrestUpdate writes the parameter '$name' as a whole "
        'object, and ${type.element.displayName} has no public property to '
        'write',
      );
    }
    for (final (propertyName, propertyType) in properties) {
      final target = entity.property(propertyName);
      if (target == null || target.isMappedCollection) {
        final near = closestName(propertyName, columns);
        problem(
          '$where: @PostgrestUpdate writes '
          '${type.element.displayName}.$propertyName, which is no column of '
          '${entity.name}${near == null ? '' : "; did you mean '$near'?"} '
          '(the properties of a change are properties of the entity, by '
          'name: ${columns.join(', ')})',
        );
        continue;
      }
      if (!_sameType(propertyType, target.type)) {
        problem(
          '$where: @PostgrestUpdate writes '
          '${type.element.displayName}.$propertyName '
          '(${propertyType.getDisplayString()}) to ${entity.name}.'
          '$propertyName (${target.type.getDisplayString()}): give it the '
          "entity's type",
        );
      }
    }
  }

  // The public instance properties of [type] with a getter, its own and
  // those of its superclasses, as its description reads them.
  static List<(String, DartType)> _readableProperties(InterfaceType type) {
    final seen = <String>{};
    final found = <(String, DartType)>[];
    for (final current in [type, ...type.allSupertypes]) {
      if (current.isDartCoreObject || current.element.library.isInSdk) {
        continue;
      }
      for (final getter in current.getters) {
        final name = getter.name;
        if (name == null ||
            getter.isStatic ||
            !getter.isPublic ||
            !seen.add(name)) {
          continue;
        }
        found.add((name, getter.returnType));
      }
    }
    return found;
  }

  // Whether a value of [value] is one of [target], nullability aside.
  static bool _sameType(DartType value, DartType target) =>
      _shown(value) == _shown(target) ||
      target is DynamicType ||
      target.isDartCoreObject;

  static String _shown(DartType type) =>
      type.getDisplayString().replaceAll('?', '');
}
