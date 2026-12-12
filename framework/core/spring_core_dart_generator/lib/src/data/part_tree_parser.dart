import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/data/part_tree.dart';
import 'package:spring_core_dart_generator/src/data/part_tree_reader.dart';

export 'package:spring_core_dart_generator/src/data/part_tree_reader.dart'
    show QueryProblem;

// The types of spring_boot_starter_data a query method may take or return,
// matched by URL so the generator does not depend on the starter.
const _repositoryUrl = 'package:spring_boot_starter_data/src/repository';
const _sort = TypeChecker.fromUrl('$_repositoryUrl/sort.dart#Sort');
const _pageable = TypeChecker.fromUrl('$_repositoryUrl/page.dart#Pageable');
const _pageRequest = TypeChecker.fromUrl(
  '$_repositoryUrl/page.dart#PageRequest',
);
const _page = TypeChecker.fromUrl('$_repositoryUrl/page.dart#Page');
const _slice = TypeChecker.fromUrl('$_repositoryUrl/page.dart#Slice');
const _window = TypeChecker.fromUrl('$_repositoryUrl/scroll.dart#Window');
const _scrollPosition = TypeChecker.fromUrl(
  '$_repositoryUrl/scroll.dart#ScrollPosition',
);
const _offsetScrollPosition = TypeChecker.fromUrl(
  '$_repositoryUrl/scroll.dart#OffsetScrollPosition',
);
const _limit = TypeChecker.fromUrl('$_repositoryUrl/limit.dart#Limit');

/// A property the data layer stores for an entity: a field of the class
/// that is not `@Transient`.
final class StoredProperty implements PartTreeProperty {
  /// The property [name] of [type].
  StoredProperty(
    this.name,
    this.type, {
    this.isMappedCollection = false,
    this.isJson = false,
    this.isId = false,
    this.isVersion = false,
    this.creationAudit,
    this.column,
    this.referencedId,
  });

  @override
  final String name;

  /// The declared type, with nullability; for an `AggregateReference`, the
  /// reference type itself.
  final DartType type;

  @override
  final bool isMappedCollection;

  /// Whether it is one column of JSON (`@Json`), which a derived query
  /// can neither filter nor sort by.
  final bool isJson;

  /// Whether it is the `@Id`: an aggregate the store read has one, so a
  /// projection may take it as not nullable.
  final bool isId;

  /// Whether it is the `@Version`, which an optimistic lock compares.
  final bool isVersion;

  /// The audit annotation that sets it once, at the insert
  /// (`CreatedDate`, `CreatedBy`); null for none.
  final String? creationAudit;

  /// The column `@Column` gives; null for the name the naming strategy
  /// gives it.
  final String? column;

  @override
  bool get isString => type.isDartCoreString;

  /// For an `AggregateReference<X, ID>`, the type `ID`; `null` otherwise.
  final DartType? referencedId;
}

/// The entity of a repository as a derived query sees it: its name and the
/// properties it stores.
final class QueryEntity implements PartTreeEntity {
  /// The entity [element] with its stored [properties], in declaration
  /// order.
  QueryEntity(this.element, List<StoredProperty> properties)
    : properties = List.unmodifiable(properties),
      _byName = {for (final p in properties) p.name: p};

  /// The entity's class.
  final InterfaceElement element;

  @override
  String get name => element.name!;

  @override
  final List<StoredProperty> properties;

  final Map<String, StoredProperty> _byName;

  @override
  StoredProperty? property(String name) => _byName[name];

  @override
  Iterable<StoredProperty> get columns =>
      properties.where((p) => !p.isMappedCollection);

  /// Whether [type] is the entity's class (nullability aside).
  bool isEntity(DartType type) =>
      type is InterfaceType && type.element == element;
}

/// A parameter of a query method.
final class QueryParameter {
  /// The parameter [name] of [type].
  const QueryParameter(this.name, this.type);

  /// The name as the generated code writes it.
  final String name;

  /// The declared type.
  final DartType type;
}

/// Reads a repository method's name as a query (`findTop5ByTitleContaining
/// IgnoreCaseAndYearGreaterThanOrderByYearDesc`) into a [PartTreeModel],
/// and checks it against the entity, the method's parameters and its return
/// type, so that a wrong method is an error of the build.
///
/// [parse] is structural: the name's grammar and the existence of every
/// property (stored in the entity's own table). [validate] needs the
/// method's signature: parameter count and types, `IgnoreCase`, the return
/// type. Both throw a [QueryProblem] for the first mistake.
///
/// Grammar, as Spring's `PartTree`:
///
/// * subject: `find|read|get|query|search|stream` (find), `count`,
///   `exists`, `delete|remove`; then optional words, `Distinct`, and for
///   find `First`/`Top` with an optional number; then `By`.
/// * predicate: split at `OrderBy`, then at `Or`, then at `And`, only where
///   an upper-case letter follows (`OrderNumber` and `Android` stay whole).
///   `AllIgnoreCase` / `AllIgnoringCase` anywhere in the predicate applies
///   to every `String` part. Each part is `<Property><Keyword>?`, with
///   `IgnoreCase` / `IgnoringCase` allowed in it.
/// * order: `OrderBy<Property>(Asc|Desc)?` repeated.
///
/// ```dart
/// final tree = const PartTreeParser().parse('findByTitelContaining', book);
/// // throws: No property 'titel' found for type 'Book'; did you mean
/// // 'title'? Available properties: id, title, year.
/// ```
///
/// Spring (Java): `PartTree`, `Part` and `OrderBySource` of
/// `org.springframework.data.repository.query.parser`.
final class PartTreeParser {
  /// A parser.
  const PartTreeParser();

  /// Whether [methodName] starts like a derived query (see
  /// [PartTreeReader.isDerivedQuery]).
  static bool isDerivedQuery(String methodName) =>
      PartTreeReader.isDerivedQuery(methodName);

  /// Parses [methodName] into a [PartTreeModel] for [entity]; see
  /// [PartTreeReader.parse]. Throws a [QueryProblem] for a name that is no
  /// derived query, names no stored property, or filters or sorts by a
  /// `@Json` property.
  PartTreeModel parse(String methodName, QueryEntity entity) {
    final tree = const PartTreeReader().parse(methodName, entity);
    void refuseJson(String name, String what) {
      if (entity.property(name)?.isJson ?? false) {
        throw QueryProblem(
          "property '$name' cannot be used $what: it is a @Json property, "
          'one JSON value no derived query compares; use @Query with the '
          "database's JSON operators on a SQL store, or @Procedure",
          property: name,
        );
      }
    }

    for (final part in tree.parts) {
      refuseJson(part.property, 'in a condition');
    }
    for (final order in tree.sort) {
      refuseJson(order.property, 'in OrderBy');
    }
    return tree;
  }

  /// Whether a parameter of [type] is a `Pageable` (or `PageRequest`),
  /// which windows the result instead of filtering it.
  static bool isPageable(DartType type) =>
      _pageable.isExactlyType(type) || _pageRequest.isExactlyType(type);

  /// Whether a parameter of [type] is a `Sort`, which orders the result.
  static bool isSort(DartType type) => _sort.isExactlyType(type);

  /// Whether a parameter of [type] is a `ScrollPosition` (or one of its
  /// kinds), where the `Window` a find returns starts.
  static bool isScrollPosition(DartType type) =>
      _scrollPosition.isAssignableFromType(type);

  /// Whether a parameter of [type] is an `OffsetScrollPosition`: a
  /// position by index, which needs no sort keys that are never null.
  static bool isOffsetScrollPosition(DartType type) =>
      _offsetScrollPosition.isExactlyType(type);

  /// Whether a parameter of [type] is a `Limit`, the most results a
  /// query reads.
  static bool isLimit(DartType type) => _limit.isExactlyType(type);

  /// Whether a parameter of [type] is one of the parameters a query
  /// method takes besides the arguments of its conditions: a `Pageable`,
  /// a `Sort`, a `Limit` or a `ScrollPosition`.
  static bool isSpecial(DartType type) =>
      isPageable(type) ||
      isSort(type) ||
      isLimit(type) ||
      isScrollPosition(type);

  /// The shape a result of [type] has: the type inside the `Future` of a
  /// find method, or the `Stream` itself.
  static ResultShape shapeOf(DartType type) =>
      wrapped(type)?.$1 ?? ResultShape.single;

  /// Checks [tree] (from [parse]) against the method's [parameters] and
  /// [returnType] (the type inside the `Future`, or the `Stream` or the
  /// type itself of a method that is no `Future`; [isFuture] says which);
  /// throws a [QueryProblem] for the first problem. Without [checkReturn]
  /// the return type is the caller's to check (a `watch…By` or a
  /// `changes…By` method, whose stream is none of a find's results).
  ///
  /// Parameters:
  ///
  /// * `Sort`, `Pageable`, `Limit` and `ScrollPosition` parameters,
  ///   anywhere, are special, as Spring Data's `Parameters` has them: at
  ///   most one of each, only for a find method (not count, exists,
  ///   delete); never a `Pageable` beside a `Sort` (put the sort in the
  ///   `Pageable`) or a `Limit` (a `Pageable` has its size). A `Pageable`
  ///   is allowed with `First`/`Top`, a `Limit` is not (Spring Data's
  ///   reference: they may not be mixed).
  /// * The other parameters, in declaration order, are consumed by the
  ///   parts in order, `argumentCount` each; their number must match
  ///   exactly. Named parameters are taken in declaration order too.
  /// * `IgnoreCase` needs a `String` property; `True`/`False` a `bool`;
  ///   `Like`, `NotLike`, `StartingWith`, `EndingWith`, `Containing` and
  ///   `NotContaining` a `String` property and a `String` parameter;
  ///   `In`/`NotIn` a `List`, `Set` or `Iterable` parameter whose elements
  ///   fit the property; the others a parameter that fits the property:
  ///   the same type (nullability ignored), `num`/`int`/`double` with each
  ///   other, for an `AggregateReference` property the reference or its id
  ///   type, and a `dynamic` or `Object` parameter always fits.
  ///
  /// Return type:
  ///
  /// * count: `int`; exists: `bool`;
  /// * delete: `void`, `int` (the number deleted) or `List<Entity>` (the
  ///   deleted aggregates);
  /// * find: `Entity` (nullable: at most one result, null for none;
  ///   non-nullable: exactly one, the store throws when there is none),
  ///   `List`, `Set`, `Iterable` or `Stream` of the entity, or `Page` /
  ///   `Slice` of it: a `Page` needs a `Pageable` parameter, a `Slice` a
  ///   `Pageable` or a `Limit` (its first slice). `Stream` is not
  ///   wrapped in a `Future`. In place of the entity, a class of the
  ///   application ([isProjection]): a DTO projection, whose properties
  ///   the caller checks against the entity's;
  /// * a `Window` of the entity (or of a projection) when the method
  ///   takes a `ScrollPosition` or a `Pageable` (the window at the page's
  ///   offset, as Spring Data reads it), and only then for a
  ///   `ScrollPosition`; with a `ScrollPosition` and no `Pageable`, in an
  ///   order (the name's `OrderBy` or a `Sort` parameter) whose keys are
  ///   never null unless the parameter is an `OffsetScrollPosition`.
  void validate(
    PartTreeModel tree,
    QueryEntity entity,
    List<QueryParameter> parameters, {
    required DartType returnType,
    required bool isFuture,
    bool checkReturn = true,
  }) {
    final kind = tree.subject.kind;
    QueryParameter? pageable;
    QueryParameter? sort;
    QueryParameter? position;
    QueryParameter? limit;
    final queryParameters = <QueryParameter>[];
    for (final parameter in parameters) {
      if (isPageable(parameter.type)) {
        if (pageable != null) {
          throw QueryProblem('it has more than one Pageable parameter');
        }
        pageable = parameter;
      } else if (isSort(parameter.type)) {
        if (sort != null) {
          throw QueryProblem('it has more than one Sort parameter');
        }
        sort = parameter;
      } else if (isScrollPosition(parameter.type)) {
        if (position != null) {
          throw QueryProblem(
            'it has more than one ScrollPosition parameter: one says where '
            'the Window starts; keep one',
          );
        }
        position = parameter;
      } else if (isLimit(parameter.type)) {
        if (limit != null) {
          throw QueryProblem(
            'it has more than one Limit parameter: one says how many '
            'results to read; keep one',
          );
        }
        limit = parameter;
      } else {
        queryParameters.add(parameter);
      }
    }
    if (pageable != null && sort != null) {
      throw QueryProblem(
        'it has a Pageable and a Sort parameter; sort in the Pageable '
        'instead',
      );
    }
    if (limit != null && pageable != null) {
      throw QueryProblem(
        "it has a Pageable ('${pageable.name}') and a Limit "
        "('${limit.name}'), and a Pageable already defines a limit, its "
        'page size: keep one',
      );
    }
    if (limit != null && tree.subject.maxResults != null) {
      throw QueryProblem(
        'the name limits the results with First/Top, and the method takes '
        "a Limit ('${limit.name}'): they may not be mixed; drop First/Top "
        'from the name, or the Limit',
      );
    }
    if ((pageable ?? sort) != null && kind != SubjectKind.find) {
      throw QueryProblem(
        'a Sort or Pageable parameter is only allowed on a find method, '
        'not on ${kind.name}',
      );
    }
    if (limit != null && kind != SubjectKind.find) {
      throw QueryProblem(
        "a Limit ('${limit.name}') cuts the results of a find method, and "
        '${kind.name} reads every row its conditions match: remove it',
      );
    }
    if (position != null && kind != SubjectKind.find) {
      throw QueryProblem(
        "a ScrollPosition ('${position.name}') says where the Window of a "
        'find method starts, and ${kind.name} reads every row its '
        'conditions match: remove it',
      );
    }

    if (queryParameters.length != tree.parameterCount) {
      throw QueryProblem(
        'the name needs ${tree.parameterCount} parameter(s) besides Sort, '
        'Pageable, Limit and ScrollPosition, but the method declares '
        '${queryParameters.length}',
      );
    }
    var index = 0;
    for (final part in tree.parts) {
      final property = entity.property(part.property);
      if (property == null) {
        throw PartTreeReader.unknownProperty(part.property, entity);
      }
      final args = queryParameters.sublist(
        index,
        index + part.kind.argumentCount,
      );
      index += part.kind.argumentCount;
      _validatePart(part, property, args);
    }

    if (checkReturn) {
      _validateReturn(
        tree,
        entity,
        returnType,
        isFuture: isFuture,
        hasPageable: pageable != null,
        hasLimit: limit != null,
      );
      if (kind == SubjectKind.find) {
        _validateScroll(tree, entity, returnType, position, sort, pageable);
      }
    }
  }

  // A find returns a Window when it takes a ScrollPosition or a Pageable
  // (whose offset is where the window starts), and takes a ScrollPosition
  // only then; scrolled from a ScrollPosition, in an order the build knows
  // of (the name's OrderBy, a Sort parameter, or the Pageable's at run
  // time), whose keys are never null when the position may be a keyset
  // one.
  void _validateScroll(
    PartTreeModel tree,
    QueryEntity entity,
    DartType returnType,
    QueryParameter? position,
    QueryParameter? sort,
    QueryParameter? pageable,
  ) {
    final window = wrapped(returnType)?.$1 == ResultShape.window;
    if (window && position == null && pageable == null) {
      throw QueryProblem(
        'a method returning a Window needs a ScrollPosition parameter, '
        'where the window starts (ScrollPosition.keyset() reads the first '
        'one), or a Pageable, whose page it reads',
      );
    }
    if (position == null) {
      return;
    }
    if (!window) {
      throw QueryProblem(
        "the ScrollPosition parameter '${position.name}' says where a "
        'Window starts, and the method returns ${_show(returnType)}: return '
        'Window<${entity.name}> (a Future of it), or remove the parameter',
      );
    }
    if (position.type.nullabilitySuffix == NullabilitySuffix.question) {
      throw QueryProblem(
        "the ScrollPosition parameter '${position.name}' must not be "
        'nullable: ScrollPosition.keyset() (or ScrollPosition.offset()) '
        'reads the first window',
      );
    }
    if (tree.sort.isEmpty && sort == null && pageable == null) {
      throw QueryProblem(
        'a Window needs an order: a keyset position continues after the '
        'sort keys of the last row, and an offset one needs the same order '
        'every time; add OrderBy to the name (OrderByCreatedAtDesc, or '
        'OrderById for the order of the ids) or a Sort parameter',
      );
    }
    if (isOffsetScrollPosition(position.type)) {
      return;
    }
    for (final order in tree.sort) {
      final property = entity.property(order.property);
      if (property != null &&
          !property.isId &&
          property.type.nullabilitySuffix == NullabilitySuffix.question) {
        throw QueryProblem(
          'keyset scrolling needs sort keys that are never null, and '
          "'${property.name}' is ${_show(property.type)}: a null has no "
          'place to continue after. Order by a property that cannot be '
          "null, or take an OffsetScrollPosition ('${position.name}')",
          property: property.name,
        );
      }
    }
  }

  void _validatePart(
    PartModel part,
    StoredProperty property,
    List<QueryParameter> args,
  ) {
    final kind = part.kind;
    final propertyType = _show(property.type);
    final keyword = part.keyword ?? kind.keywords.last;
    final label = "'${property.name}' ($propertyType)";
    final condition = part.keyword == null ? label : '$label with $keyword';
    if (part.ignoreCase && !_isString(property.type)) {
      throw QueryProblem(
        "IgnoreCase needs a String property, but '${property.name}' is "
        '$propertyType',
      );
    }
    switch (kind) {
      case PartKind.isTrue || PartKind.isFalse:
        if (!property.type.isDartCoreBool) {
          throw QueryProblem(
            "True/False need a bool property, but '${property.name}' is "
            '$propertyType',
          );
        }
      case PartKind.like ||
          PartKind.notLike ||
          PartKind.startingWith ||
          PartKind.endingWith ||
          PartKind.containing ||
          PartKind.notContaining:
        if (!_isString(property.type)) {
          throw QueryProblem(
            '$keyword needs a String property, but $label is not',
          );
        }
        if (!_isString(args.single.type)) {
          throw QueryProblem(
            "parameter '${args.single.name}' (${_show(args.single.type)}) "
            'must be a String for $keyword on $label',
          );
        }
      case PartKind.in_ || PartKind.notIn:
        final element = _elementOf(args.single.type);
        if (element == null) {
          throw QueryProblem(
            "parameter '${args.single.name}' (${_show(args.single.type)}) "
            'must be a List, Set or Iterable for $keyword on $label',
          );
        }
        if (!_fits(property, element)) {
          throw QueryProblem(
            "the elements of parameter '${args.single.name}' "
            '(${_show(element)}) do not fit $condition',
          );
        }
      case PartKind.between ||
          PartKind.isNotNull ||
          PartKind.isNull ||
          PartKind.lessThan ||
          PartKind.lessThanEqual ||
          PartKind.greaterThan ||
          PartKind.greaterThanEqual ||
          PartKind.negatingSimpleProperty ||
          PartKind.simpleProperty:
        for (final arg in args) {
          if (!_fits(property, arg.type)) {
            throw QueryProblem(
              "parameter '${arg.name}' (${_show(arg.type)}) does not fit "
              '$condition',
            );
          }
        }
    }
  }

  void _validateReturn(
    PartTreeModel tree,
    QueryEntity entity,
    DartType returnType, {
    required bool isFuture,
    required bool hasPageable,
    required bool hasLimit,
  }) {
    final entityName = entity.name;
    switch (tree.subject.kind) {
      case SubjectKind.count:
        if (!returnType.isDartCoreInt) {
          throw QueryProblem('a count method must return int');
        }
      case SubjectKind.exists:
        if (!returnType.isDartCoreBool) {
          throw QueryProblem('an exists method must return bool');
        }
      case SubjectKind.delete:
        final shaped = wrapped(returnType);
        final list =
            returnType.isDartCoreList &&
            shaped != null &&
            entity.isEntity(shaped.$2);
        if (returnType is! VoidType && !returnType.isDartCoreInt && !list) {
          throw QueryProblem(
            'a delete method must return void, int (the number deleted) '
            'or List<$entityName>',
          );
        }
      case SubjectKind.find:
        if (entity.isEntity(returnType) || isProjection(returnType)) {
          return;
        }
        final element = wrapped(returnType);
        if (element == null ||
            !(entity.isEntity(element.$2) || isProjection(element.$2))) {
          throw QueryProblem(
            'a find method must return $entityName or a class of yours '
            'that takes some of its properties (a DTO projection), or a '
            'List, Set, Iterable, Stream, Page, Slice or Window of one, not '
            '${_show(returnType)}',
          );
        }
        switch (element.$1) {
          case ResultShape.stream when isFuture:
            throw QueryProblem(
              'a Stream is already asynchronous: return '
              'Stream<${_show(element.$2)}>, not a Future of it',
            );
          case ResultShape.page when !hasPageable:
            throw QueryProblem(
              'a method returning Page needs a Pageable parameter, the page '
              'to read and count',
            );
          case ResultShape.slice when !hasPageable && !hasLimit:
            throw QueryProblem(
              'a method returning Slice needs a Pageable parameter, or a '
              'Limit for its first slice',
            );
          case ResultShape.list ||
              ResultShape.set ||
              ResultShape.stream ||
              ResultShape.page ||
              ResultShape.slice ||
              ResultShape.single ||
              ResultShape.window:
        }
    }
  }

  /// Whether a find may return [type] in place of the entity: a class of
  /// the application, not generic (a DTO projection, whose properties
  /// name properties of the entity).
  static bool isProjection(DartType type) =>
      type is InterfaceType &&
      type.element is ClassElement &&
      type.typeArguments.isEmpty &&
      !type.element.library.isInSdk;

  /// The shape of a collection-like [type] (`List`, `Set`, `Iterable`,
  /// `Page`, `Slice`, `Stream`) and the type of its elements; `null` for
  /// anything else.
  static (ResultShape, DartType)? wrapped(DartType type) {
    if (type is! InterfaceType) {
      return null;
    }
    if (type.typeArguments.length != 1) {
      return null;
    }
    final element = type.typeArguments.single;
    if (type.isDartCoreList) {
      return (ResultShape.list, element);
    }
    if (type.isDartCoreSet) {
      return (ResultShape.set, element);
    }
    if (_page.isAssignableFromType(type)) {
      return (ResultShape.page, element);
    }
    if (_slice.isAssignableFromType(type)) {
      return (ResultShape.slice, element);
    }
    if (_window.isAssignableFromType(type)) {
      return (ResultShape.window, element);
    }
    if (_isSubtype(type, (t) => t.isDartAsyncStream)) {
      return (ResultShape.stream, element);
    }
    if (_isSubtype(type, (t) => t.isDartCoreIterable)) {
      return (ResultShape.list, element);
    }
    return null;
  }

  static bool _isSubtype(InterfaceType type, bool Function(DartType) test) =>
      test(type) || type.allSupertypes.any(test);

  // The type of the elements of a collection parameter (`In`); `dynamic`
  // fits anything; null when it is no collection.
  DartType? _elementOf(DartType type) {
    if (type is DynamicType) {
      return type;
    }
    if (type is! InterfaceType) {
      return null;
    }
    if (type.isDartCoreIterable) {
      return type.typeArguments.firstOrNull ?? type;
    }
    for (final supertype in type.allSupertypes) {
      if (supertype.isDartCoreIterable) {
        return supertype.typeArguments.firstOrNull;
      }
    }
    return null;
  }

  bool _fits(StoredProperty property, DartType value) {
    if (_typeFits(property.type, value)) {
      return true;
    }
    final id = property.referencedId;
    return id != null && _typeFits(id, value);
  }

  bool _typeFits(DartType target, DartType value) {
    if (value is DynamicType || target is DynamicType) {
      return true;
    }
    return _sameType(target, value) ||
        value.isDartCoreObject ||
        (_isNumber(target) && _isNumber(value));
  }

  // The same class with the same type arguments, nullability aside.
  bool _sameType(DartType a, DartType b) {
    if (a is InterfaceType && b is InterfaceType) {
      if (a.element != b.element ||
          a.typeArguments.length != b.typeArguments.length) {
        return false;
      }
      for (var i = 0; i < a.typeArguments.length; i++) {
        if (!_sameType(a.typeArguments[i], b.typeArguments[i])) {
          return false;
        }
      }
      return true;
    }
    return a == b;
  }

  bool _isNumber(DartType type) =>
      type.isDartCoreInt || type.isDartCoreDouble || type.isDartCoreNum;

  bool _isString(DartType type) => type.isDartCoreString;

  String _show(DartType type) => type.getDisplayString();
}
