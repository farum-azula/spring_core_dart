import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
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
/// kind cannot give, a window beside a `Pageable`, a `limit` beside a
/// `Limit` parameter, a window of rows to scroll, a change of a column
/// the entity lacks, of an entity with `@Version`, a delete of an
/// aggregate. The starter checks the same when the repository is created.
///
/// `@PostgrestInsert` has no text: its checks ([PostgrestInsertCheck]) are
/// of what it inserts, the key of its rows and what it does with a row
/// already there.
///
/// ```dart
/// const syntax = PostgrestStoreQuerySyntax();
/// syntax.expressions('title=eq.:#{#title.trim()}'); // [#title.trim()]
/// ```
final class PostgrestStoreQuerySyntax extends StoreQuerySyntax {
  /// The syntax; it keeps no state.
  const PostgrestStoreQuerySyntax();

  // The annotations of the store without a text, by the name of their
  // class: their methods are checked as a whole.
  static const _withoutText = {'PostgrestInsert': PostgrestInsertCheck()};

  @override
  String? textOf(DartObject annotation) =>
      _withoutText.containsKey(annotation.type?.element?.name)
      ? ''
      : annotation.getField('value')?.toStringValue();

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
    if (_withoutText[method.annotationName] case final check?) {
      return check.problems(method);
    }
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
    if (check.method.limit case final limit?
        when check.source.keys.contains('limit')) {
      problem(
        "${check.at} has limit beside the Limit parameter '$limit', which "
        'says how many rows to read: remove limit from the text, or the '
        'Limit',
      );
    }
    if (check.method.scrollPosition case final position?
        when pageable == null) {
      _checkScroll(check, position, problem);
    }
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

  // A window: the text's order is the scroll's, its limit (or the Limit
  // parameter) the size of a window; where it starts is the position's.
  // Beside a Pageable, the page gives the order and the size instead.
  void _checkScroll(
    _MethodCheck check,
    String position,
    void Function(String) problem,
  ) {
    final keys = check.source.keys;
    if (keys.contains('offset')) {
      problem(
        '${check.at} has offset beside the ScrollPosition parameter '
        "'$position', which says where the window starts: remove offset "
        'from the text',
      );
    }
    if (!keys.contains('order')) {
      problem(
        '${check.at} returns a Window and has no order: a keyset position '
        'continues after the sort keys of the last row, and an offset one '
        'needs the same order every time. Add order= to the text '
        '(order=created_at.desc, or order=id for the order of the ids)',
      );
      return;
    }
    final type = check.method.parameters
        .where((parameter) => parameter.name == position)
        .firstOrNull
        ?.type;
    if (type == null || PartTreeParser.isOffsetScrollPosition(type)) {
      return;
    }
    final method = check.method;
    for (final column in check.source.columns) {
      if (column.use != PostgrestColumnUse.ordered || column.path.isNotEmpty) {
        continue;
      }
      final property = method.entity.properties
          .where(
            (p) => !p.isMappedCollection && method.columnOf(p) == column.name,
          )
          .firstOrNull;
      if (property == null ||
          property.isId ||
          property.type.nullabilitySuffix != NullabilitySuffix.question) {
        continue;
      }
      problem(
        '${check.at}: keyset scrolling needs sort keys that are never null, '
        "and ${column.name} ('${property.name}') is "
        '${property.type.getDisplayString()}: a null has no place to '
        'continue after. Order by a column that cannot be null, or take an '
        "OffsetScrollPosition ('$position')",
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
    if (check.method.limit case final limit?) {
      problem(
        "${check.at}: $flag takes no Limit ('$limit'): it reads every row "
        'the filters match',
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
    if (check.method.limit case final limit?) {
      problem(
        "$at: a write takes no Limit ('$limit'): it changes every row its "
        'filters match (maxAffected bounds how many)',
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

/// The build's checks of a `@PostgrestInsert` method, the starter's
/// sentences: its one parameter is the entity or a `List` (an `Iterable`)
/// of them, its result one the insert gives (for a list `Future<void>`,
/// `Future<List<T>>` or `Future<int>`; for one entity `Future<void>`,
/// `Future<T?>` or `Future<bool>`), each `onConflict` a column of the
/// entity, named once; a merge names its key, and goes into no entity
/// with `@Version`, `@CreatedDate` or `@CreatedBy`, nor on other columns
/// than an id that is always set; no aggregate root, no
/// `@PostgrestUpdate` beside it.
///
/// ```dart
/// @PostgrestInsert(onConflict: ['taken'], duplicates: Duplicates.merge)
/// Future<List<Reading>> record(List<Reading> readings);
/// // Readings.record: @PostgrestInsert names the column taken in
/// // onConflict, which Reading has no property for; did you mean
/// // 'taken_at'? (its columns: id, sensor, value, taken_at)
/// ```
final class PostgrestInsertCheck {
  /// The check; it keeps no state.
  const PostgrestInsertCheck();

  /// The problems of [method], each a sentence after
  /// `Repository.method: @PostgrestInsert`.
  List<String> problems(StoreQueryMethodSource method) {
    final at = '${method.where}: @PostgrestInsert';
    final problems = <String>[];
    void problem(String reason) => problems.add('$at $reason');
    final entity = method.entity;
    final name = entity.name;
    final annotation = method.annotation;
    final onConflict = [
      for (final value
          in annotation.getField('onConflict')?.toListValue() ??
              const <DartObject>[])
        ?value.toStringValue(),
    ];
    final duplicates = annotation.getField('duplicates');
    final merges =
        (duplicates?.variable?.name ??
            duplicates?.getField('_name')?.toStringValue()) ==
        'merge';
    for (final part in method.parts) {
      problem(
        'inserts rows, and @${part.name} changes the rows of a '
        '@PostgrestQuery: remove @${part.name}',
      );
    }
    _checkParameterAndResult(method, problem);
    if (entity.properties.any((p) => p.isMappedCollection)) {
      problem(
        'inserts $name, which has a @MappedCollection: a root and its '
        'children are written together, in a transaction, and every call of '
        "the database's REST API is a transaction of its own. Write the "
        'aggregate in one database function called with @Procedure, or use '
        'the SQL path (spring.supabase.db.url)',
      );
    }
    final byColumn = <String, StoredProperty>{};
    var everyColumnKnown = true;
    for (final property in entity.columns) {
      if (method.columnOf(property) case final column?) {
        byColumn[column] = property;
      } else {
        everyColumnKnown = false;
      }
    }
    final columns = byColumn.keys.join(', ');
    final seen = <String>{};
    for (final column in onConflict) {
      if (!seen.add(column)) {
        problem('names the column $column twice in onConflict');
        continue;
      }
      if (byColumn.containsKey(column) || !everyColumnKnown) {
        continue;
      }
      if (entity.property(column) case final property?
          when !property.isMappedCollection) {
        problem(
          'names $column in onConflict, the property of the column '
          '${method.columnOf(property)}: onConflict names columns, as the '
          'REST API does (its columns: $columns)',
        );
        continue;
      }
      final near = closestName(column, byColumn.keys);
      problem(
        'names the column $column in onConflict, which $name has no '
        'property for${near == null ? '' : "; did you mean '$near'?"} (its '
        'columns: $columns)',
      );
    }
    if (merges) {
      _checkMerge(method, onConflict, problem);
    }
    return problems;
  }

  // The one parameter: the entity or an Iterable of them; and a result
  // the insert gives for it.
  static void _checkParameterAndResult(
    StoreQueryMethodSource method,
    void Function(String) problem,
  ) {
    final entity = method.entity;
    final name = entity.name;
    final parameter = method.parameters.singleOrNull;
    if (parameter == null) {
      return;
    }
    final type = parameter.type;
    final one =
        type.nullabilitySuffix == NullabilitySuffix.none &&
        entity.isEntity(type);
    final many =
        type is InterfaceType &&
        type.nullabilitySuffix == NullabilitySuffix.none &&
        (type.isDartCoreList ||
            type.isDartCoreIterable ||
            type.isDartCoreSet) &&
        type.typeArguments.length == 1 &&
        type.typeArguments.single.nullabilitySuffix == NullabilitySuffix.none &&
        entity.isEntity(type.typeArguments.single);
    if (!one && !many) {
      problem(
        "inserts its parameter '${parameter.name}' "
        '(${type.getDisplayString()}), which is neither $name nor a List of '
        '$name: take the rows to insert',
      );
      return;
    }
    final element = method.element;
    final returnsNothing = element == null;
    final single = method.shape == ResultShape.single;
    final gives = many
        ? returnsNothing ||
              (method.shape == ResultShape.list &&
                  entity.isEntity(element) &&
                  element.nullabilitySuffix == NullabilitySuffix.none) ||
              (single && element.isDartCoreInt)
        : returnsNothing ||
              (single &&
                  entity.isEntity(element) &&
                  element.nullabilitySuffix == NullabilitySuffix.question) ||
              (single && element.isDartCoreBool);
    if (gives) {
      return;
    }
    problem(
      many
          ? 'inserts a list of $name, and returns Future<void> (nothing), '
                'Future<List<$name>> (the rows written) or Future<int> (how '
                'many were written)'
          : 'inserts one $name, and returns Future<void> (nothing), '
                'Future<$name?> (the row written, null when it was not) or '
                'Future<bool> (whether it was written)',
    );
  }

  // What a merge on [onConflict] gets wrong.
  static void _checkMerge(
    StoreQueryMethodSource method,
    List<String> onConflict,
    void Function(String) problem,
  ) {
    final entity = method.entity;
    final name = entity.name;
    if (onConflict.isEmpty) {
      problem(
        'merges without onConflict: name the columns a row already there is '
        "found by (onConflict: ['id']), those of a unique constraint or of the "
        'primary key',
      );
    }
    if (entity.properties.where((p) => p.isVersion).firstOrNull
        case final version?) {
      problem(
        'merges into $name, which has @Version (${version.name}): the merge '
        'cannot say version = version + 1, so the optimistic lock would be '
        'bypassed. Skip the rows already there (Duplicates.ignore), or change '
        'them with save',
      );
    }
    final created = [
      for (final property in entity.columns)
        if (property.creationAudit case final audit?)
          '@$audit (${property.name})',
    ];
    if (created.isNotEmpty) {
      problem(
        'merges into $name, which has ${created.join(' and ')}: a merge sets '
        'every column it sends, so a row already there would lose when and by '
        'whom it was created. Skip the rows already there (Duplicates.ignore), '
        'or change them with save or @PostgrestUpdate',
      );
    }
    final id = entity.properties.where((p) => p.isId).firstOrNull;
    final idColumn = id == null ? null : method.columnOf(id);
    if (id != null &&
        idColumn != null &&
        onConflict.isNotEmpty &&
        !onConflict.contains(idColumn) &&
        id.type.nullabilitySuffix == NullabilitySuffix.none) {
      problem(
        'merges on ${onConflict.join(', ')}, and the id of $name (${id.name}) '
        'is always set: a merge sets every column it sends, so the row '
        "already there would take the new row's id. Merge on the id "
        "(onConflict: ['$idColumn']), or make the id nullable for the "
        'database to give it',
      );
    }
  }
}
