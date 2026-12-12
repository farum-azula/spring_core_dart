part of 'data_scanner.dart';

// The `@Query` methods of a data repository, checked by the build. What
// the starter used to check when the application started is checked here,
// and what it still has to do (resolve `${property}` placeholders, run the
// expressions, bind, map) is told by a `QueryMethod`, which the build
// writes as a constant:
//
// ```dart
// @Query('select title from books where year = :year')
// Future<List<BookCard>> cards(int year);
//
// // Output:
// static const _cards = QueryMethod(
//   r'cards',
//   Query(r'select title from books where year = :year'),
//   parameters: [r'year'],
//   element: ClassType<BookCard>(),
// );
// ```
//
// The method's own problems (its signature against its annotation) are
// found while the repository is scanned. The text of the query needs the
// entities of the whole application and its schema, so it is checked once
// every library is scanned (see `_checkQueries`), and its problems join
// those of the repository in the one build error.

const _modifying = TypeChecker.fromUrl('$_dataAnnotations#Modifying');
const _column = TypeChecker.fromUrl('$_dataAnnotations#Column');
const _namingStrategy = TypeChecker.fromUrl(
  'package:spring_boot_starter_data/src/mapping/naming_strategy.dart'
  '#NamingStrategy',
);
const _jdbcDriver =
    'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
const _jdbcRow = TypeChecker.fromUrl('$_jdbcDriver#JdbcRow');
const _jdbcResult = TypeChecker.fromUrl('$_jdbcDriver#JdbcResult');

extension _QueryScanning on DataScanner {
  /// What the starter is told of the `@Query` method [member], or `null`
  /// when it has a problem (added to [problems]); its text is added to
  /// [queries].
  QueryMethodModel? _queryMethod(
    String where,
    ProxyMember member, {
    required DartObject query,
    required DartObject? lock,
    required DartObject? modifying,
    required DartType valueType,
    required bool isFuture,
    required bool isStream,
    required InterfaceElement entity,
    required List<String> problems,
    required List<QueryText> queries,
  }) {
    final before = problems.length;
    void problem(String reason) => problems.add('$where: $reason');
    final reader = ConstantReader(query);
    final sql = reader.peek('value')?.stringValue ?? '';
    final countQuery = reader.peek('countQuery');
    final count = countQuery != null && countQuery.isString
        ? countQuery.stringValue
        : null;
    final rowMapper = reader.peek('rowMapper');
    final extractor = reader.peek('resultSetExtractor');
    final hasMapper = rowMapper != null && !rowMapper.isNull;
    final hasExtractor = extractor != null && !extractor.isNull;

    // ---- the annotation
    if (sql.trim().isEmpty) {
      problem(
        reader.peek('name')?.isNull == false
            ? 'named queries (@Query(name: ...)) are not supported yet; give '
                  'the SQL as the value'
            : '@Query has no SQL',
      );
    }
    if (hasMapper && hasExtractor) {
      problem('@Query has both rowMapper and resultSetExtractor: use one');
    }
    for (final (what, function, parameter, type) in [
      ('rowMapper', rowMapper, 'JdbcRow', _jdbcRow),
      ('resultSetExtractor', extractor, 'JdbcResult', _jdbcResult),
    ]) {
      if (function != null &&
          !function.isNull &&
          !_takes(function.objectValue, type)) {
        final shown = function.objectValue.type?.getDisplayString();
        problem(
          'the $what is ${IndefiniteArticle.before('$shown')}: '
          'it must be a function that takes a $parameter (a static method or '
          'a top-level function)',
        );
      }
    }

    // ---- the method
    if (!isFuture && !isStream) {
      problems.add(_notAsynchronous(where, valueType));
    }
    if (lock != null) {
      problem(
        '@Lock is for the derived find methods and findById; in a @Query '
        'write the lock in the SQL (select ... for update) and call it in a '
        'transaction',
      );
    }
    int? pageable;
    int? sort;
    final names = <String>[];
    for (final (index, parameter) in member.parameters.indexed) {
      if (PartTreeParser.isPageable(parameter.type)) {
        if (pageable != null) {
          problem('more than one Pageable parameter');
        }
        pageable = index;
      } else if (PartTreeParser.isSort(parameter.type)) {
        if (sort != null) {
          problem('more than one Sort parameter');
        }
        sort = index;
      } else if (PartTreeParser.isScrollPosition(parameter.type)) {
        problem(
          "the parameter '${parameter.name}' is a ScrollPosition: a @Query "
          'is not scrolled; scroll with a derived query that returns a '
          'Window (findFirst20ByOrderByCreatedAtDesc(ScrollPosition '
          'position)), or page the @Query with a Pageable',
        );
      } else if (PartTreeParser.isLimit(parameter.type)) {
        problem(
          "the parameter '${parameter.name}' is a Limit, and a @Query is not "
          'limited by one (as in Spring Data JDBC): write limit :max in the '
          'SQL with an int parameter, or use a derived query '
          '(findByAuthorOrderByCreatedAtDesc(String author, Limit limit))',
        );
      } else {
        names.add(parameter.name);
      }
    }

    var shape = ResultShape.single;
    DartType? element;
    ModifyingResult? change;
    if (modifying != null) {
      change = switch (valueType) {
        VoidType() => ModifyingResult.nothing,
        _ when valueType.isDartCoreInt => ModifyingResult.rows,
        _ when valueType.isDartCoreBool => ModifyingResult.any,
        _ => null,
      };
      if (change == null) {
        problem(
          '@Modifying returns the rows changed (Future<int>), whether any '
          'changed (Future<bool>) or nothing (Future<void>), not '
          '${valueType.getDisplayString()}',
        );
      }
      if (hasMapper || hasExtractor) {
        problem('@Modifying has no result to map: drop the rowMapper');
      }
      if (pageable != null) {
        problem('@Modifying cannot take a Pageable');
      }
    } else {
      if (valueType is VoidType) {
        problem(
          'the method returns nothing: a change needs @Modifying, a read a '
          'result type',
        );
      }
      final wrapped = PartTreeParser.wrapped(valueType);
      shape = wrapped?.$1 ?? ResultShape.single;
      element = wrapped?.$2 ?? valueType;
      if (shape == ResultShape.stream && isFuture) {
        problem(
          'a Stream is already asynchronous: return Stream<'
          '${element.getDisplayString()}>, not a Future of it',
        );
      }
      if ((shape == ResultShape.page || shape == ResultShape.slice) &&
          pageable == null) {
        problem(
          'a ${shape.name} needs a Pageable parameter (the window to read)',
        );
      }
      if (shape == ResultShape.window) {
        problem(
          'a @Query cannot return a Window: scroll with a derived query '
          '(findFirst20ByOrderByCreatedAtDesc(ScrollPosition position)), or '
          'return a Slice with a Pageable',
        );
      }
      if (hasExtractor) {
        if (shape != ResultShape.single &&
            shape != ResultShape.list &&
            shape != ResultShape.set) {
          problem(
            'a resultSetExtractor gives the whole result: return what it '
            'returns, or a List or Set of it, not a ${shape.name}',
          );
        }
        if (pageable != null) {
          problem(
            'a resultSetExtractor reads the whole result: it cannot be '
            'paged',
          );
        }
      }
      if (!hasMapper && !hasExtractor && valueType is! VoidType) {
        if (_unreadable(element, entity) case final reason?) {
          problem(reason);
        }
      }
    }
    if (count != null && shape != ResultShape.page) {
      problem('countQuery is for a method that returns a Page');
    }
    if (problems.length > before) {
      return null;
    }
    final model = QueryMethodModel(
      member,
      query: query,
      shape: shape,
      element: element,
      change: change,
      pageable: pageable,
      sort: sort,
    );
    queries.add(
      QueryText(
        where,
        [('', sql), if (count != null) (' (countQuery)', count)],
        names,
        model,
      ),
    );
    return model;
  }

  // Whether [function], the value of a `rowMapper` or `resultSetExtractor`,
  // can be called with one argument of the type [parameter] stands for:
  // it takes one positional parameter that accepts it, and nothing else is
  // required.
  bool _takes(DartObject function, TypeChecker parameter) {
    final type = function.type;
    if (type is! FunctionType) {
      return false;
    }
    final positional = [
      for (final p in type.formalParameters)
        if (p.isPositional) p,
    ];
    if (positional.isEmpty ||
        type.formalParameters.where((p) => p.isRequiredPositional).length > 1 ||
        type.formalParameters.any((p) => p.isRequiredNamed)) {
      return false;
    }
    final accepted = positional.first.type;
    return accepted is DynamicType ||
        accepted.isDartCoreObject ||
        parameter.isExactlyType(accepted);
  }

  // Why rows cannot become [element] when no `rowMapper` or
  // `resultSetExtractor` maps them, or `null` when they can: the entity of
  // the repository, a column type, a `Map<String, Object?>`, or a class the
  // build describes (an entity of another repository, a DTO).
  String? _unreadable(DartType element, InterfaceElement entity) {
    if (element is DynamicType) {
      return 'the result type is not known (dynamic): return the entity, a '
          'class of yours, a column type or a Map, or give a rowMapper';
    }
    if (element is! InterfaceType) {
      return '${element.getDisplayString()} cannot be built from rows: '
          'return the entity, a class of yours, a column type or a '
          'Map<String, Object?>, or give a rowMapper';
    }
    if (element.element == entity || _isColumnType(element)) {
      return null;
    }
    if (element.isDartCoreMap) {
      final [key, value] = element.typeArguments;
      return key.isDartCoreString &&
              (value is DynamicType || value.isDartCoreObject)
          ? null
          : 'a row as a map is a Map<String, Object?>, not '
                '${element.getDisplayString()}';
    }
    if (element.element.library.isInSdk ||
        _aggregateReference.isExactlyType(element)) {
      return '${element.getDisplayString()} cannot be built from rows: it is '
          'no column type, no Map<String, Object?> and no class of yours; '
          'return the entity, a class of yours, a column type or a Map, or '
          'give a rowMapper';
    }
    return null;
  }

  // What one column holds: a number, text, bool, DateTime, BigInt, bytes
  // or an enum.
  bool _isColumnType(InterfaceType type) {
    for (final candidate in [type, ...type.allSupertypes]) {
      final element = candidate.element;
      final library = element.library.uri.toString();
      if (library == 'dart:core' &&
          const {
            'num',
            'String',
            'bool',
            'DateTime',
            'BigInt',
            'Enum',
          }.contains(element.name)) {
        return true;
      }
      if (library == 'dart:typed_data' && element.name == 'Uint8List') {
        return true;
      }
    }
    return false;
  }

  /// Checks the texts of the `@Query` methods of every repository scanned,
  /// now that all entities and beans are known: the parameters, the
  /// placeholders, the names of tables and columns, against the schema the
  /// migrations and init scripts among the module's [resources] say. Every
  /// problem joins the ones of its repository in one error, and the
  /// descriptors learn their expressions and entities.
  void _checkQueries(Map<String, String> resources) {
    if (data.repositoryChecks.isEmpty) {
      return;
    }
    final schema = _dataSchema(resources);
    // A store's own query reads the store's schema too: the migrations its
    // part found outside the module's resources (`supabase/migrations/`).
    late final storeSchema = data.schemaVariants.isEmpty
        ? schema
        : _dataSchema(resources, data.schemaVariants);
    final checker = QueryTextChecker(schema);
    // The `@Table` classes only: a DTO of the same name is no entity.
    final classes = {
      for (final entity in data.entities)
        if (_table.hasAnnotationOf(entity.element))
          entity.element.name!: entity.type,
    };
    final beans = _expressionBeans();
    for (final check in data.repositoryChecks) {
      for (final query in check.queries) {
        final entities = <String, InterfaceType>{};
        final expressions = <QueryExpressionModel>[];
        final sources = <String>[];
        for (final (label, text) in query.texts) {
          final where = '${query.where}$label';
          final result = checker.check(
            text,
            where: where,
            names: query.names,
            problem: check.problems.add,
          );
          for (final name in result.entities) {
            entities[name] = classes[name]!;
          }
          for (final name in result.unresolved) {
            if (_visibleEntity(check.element, name, where, check.problems)
                case final type?) {
              entities[name] = type;
            }
          }
          for (final expression in result.expressions) {
            sources.add(expression);
            expressions.add(
              _compileExpression(
                expression,
                check,
                query.model.member,
                where,
                beans,
              ),
            );
          }
        }
        query.model
          ..expressions = expressions
          ..beans = beans
          ..entities = {
            for (final name in entities.keys.toList()..sort())
              name: entities[name]!,
          };
        _needSpelIntrospection(check, query.model.member, expressions, beans);
        _checkCachedCallerQuery(
          check,
          query.where,
          query.model.member,
          sources,
        );
      }
      for (final query in check.storeQueries) {
        _checkStoreQuery(query, check, storeSchema, beans);
      }
      if (check.problems.isNotEmpty) {
        scan.collectErrors(
          () => _failRepository(check.name, check.problems, check.element),
        );
      }
    }
  }

  // Checks [query], the text of a store's own query (`@PostgrestQuery`), as
  // a `@Query` text is: its `:#{...}` expressions compile with the method's
  // parameters and the application's beans (the descriptor learns them),
  // and what it names is in [schema], on the table of the repository's
  // entity. The problems join those of [check].
  void _checkStoreQuery(
    StoreQueryText query,
    RepositoryCheck check,
    DataSchema schema,
    Map<String, InterfaceType> beans,
  ) {
    final model = query.model;
    final sources = [
      ...query.syntax.expressions(query.text),
      for (final part in model.parts) ...query.syntax.partExpressions(part),
    ];
    final expressions = [
      for (final expression in sources)
        _compileExpression(
          expression,
          check,
          model.member,
          query.where,
          beans,
        ),
    ];
    model
      ..expressions = expressions
      ..beans = beans;
    _needSpelIntrospection(check, model.member, expressions, beans);
    _checkCachedCallerQuery(check, query.where, model.member, sources);
    final entityElement = query.entity;
    if (entityElement is ClassElement) {
      final method = StoreQueryMethodSource(
        where: query.where,
        text: query.text,
        annotation: model.annotation,
        annotationName: model.annotationName,
        parts: [
          for (final (index, part) in model.parts.indexed)
            (annotation: part, name: model.partNames[index]),
        ],
        shape: model.shape,
        element: model.element,
        parameters: [
          for (final parameter in model.member.parameters)
            (name: parameter.name, type: parameter.type),
        ],
        pageable: model.pageable,
        scrollPosition: model.scrollPosition,
        limit: model.limit,
        inserts: model.inserts,
        entity: _queryEntity(entityElement),
        customNaming: module.beans.any(
          (bean) => _namingStrategy.isAssignableFromType(bean.type),
        ),
      );
      check.problems.addAll(query.syntax.methodProblems(method));
      // The classes whose objects the starter reads property by property.
      for (final name in query.syntax.objectParameters(method)) {
        for (final parameter in method.parameters) {
          if (parameter.name == name) {
            scan.collectErrors(
              () => scan.introspection.need(
                parameter.type,
                check.element,
                IntrospectionNeed.read,
              ),
            );
          }
        }
      }
    }
    final entity = schema
        .entities(query.entity.name!)
        .where((e) => e.library == query.entity.library.uri.toString())
        .firstOrNull;
    final table = entity == null ? null : schema.tableOf(entity);
    if (table != null) {
      check.problems.addAll(
        query.syntax.schemaProblems(
          query.text,
          where: '${query.where}: @${model.annotationName}',
          schema: schema,
          table: table.name,
        ),
      );
    }
  }

  // What the starter interprets of [expressions], the ones of a method
  // [member] of [check], reads the properties and calls the methods of the
  // method's arguments through their introspection, and so of the beans
  // it names (`@catalog.lookup(...)`); what the build compiled needs none.
  void _needSpelIntrospection(
    RepositoryCheck check,
    ProxyMember member,
    List<QueryExpressionModel> expressions,
    Map<String, InterfaceType> beans,
  ) {
    if (expressions.every((expression) => expression.compiled)) {
      return;
    }
    for (final parameter in member.parameters) {
      scan.collectErrors(
        () => scan.introspection.need(
          parameter.type,
          check.element,
          IntrospectionNeed.spel,
        ),
      );
    }
    for (final expression in expressions) {
      if (expression.compiled) {
        continue;
      }
      for (final name in _beanNamesIn(expression.text)) {
        if (beans[name] case final type?) {
          scan.collectErrors(
            () => scan.introspection.need(
              type,
              check.element,
              IntrospectionNeed.spel,
            ),
          );
        }
      }
    }
  }

  // The class a `{Name}` placeholder names that is no `@Table` class of this
  // module: the class [name] as the library of [repository] sees it. An
  // entity of another module or package is written into the descriptor
  // through it; a class that is no `@Table` is a problem; a name that
  // nothing in sight has is left to the run time, which fails when the
  // repository is created and says so.
  InterfaceType? _visibleEntity(
    ClassElement repository,
    String name,
    String where,
    List<String> problems,
  ) {
    final found = repository.library.firstFragment.scope.lookup(name).getter;
    if (found is! ClassElement) {
      return null;
    }
    if (!_table.hasAnnotationOf(found)) {
      problems.add('$where: {$name}: no @Table class $name in the application');
      return null;
    }
    return found.isPublic && found.typeParameters.isEmpty
        ? found.thisType
        : null;
  }

  // The names of the beans `@name` and `@'name'` an expression text
  // mentions (a string that holds one is taken for it: it only describes a
  // class more).
  static Iterable<String> _beanNamesIn(String text) => [
    for (final match in RegExp(
      r"@(?:([A-Za-z_]\w*)|'([^']+)')",
    ).allMatches(text))
      match[1] ?? match[2]!,
  ];

  // The beans of the application by name (and alias) that a compiled
  // expression may name with their type: those of a public class the
  // generated code can write; a factory bean gives another object.
  Map<String, InterfaceType> _expressionBeans() => {
    for (final bean in module.beans)
      if (bean.factoryObjectTypes == null && bean.type.element.isPublic)
        for (final name in [bean.name, ...bean.aliases]) name: bean.type,
  };

  // Compiles [text], an expression of the method [member], to learn
  // whether the build writes it: what the compiler finds wrong (a typo in
  // a property, an unknown variable, a syntax error) is a problem of the
  // repository; what it leaves to the interpreter stays interpreted.
  QueryExpressionModel _compileExpression(
    String text,
    RepositoryCheck check,
    ProxyMember member,
    String where,
    Map<String, InterfaceType> beans,
  ) {
    // The run time resolves `${property}` placeholders in the whole text,
    // the expression's too: the text it evaluates is not the one written.
    if (text.contains(r'${')) {
      return QueryExpressionModel(text, compiled: false);
    }
    final result = compileQueryExpression(
      text,
      repository: check.element.library,
      member: member,
      beans: beans,
      cast: (value, type) => value,
      extensions: data.queryExtensions,
    );
    if (result is SpelInvalid) {
      for (final problem in result.problems) {
        check.problems.add(
          '$where: the expression :#{$text} is invalid: ${problem.message}',
        );
      }
    }
    // The run time has no count of a compiled expression's operations: one
    // the interpreter's default limit could refuse stays interpreted.
    final compiled =
        data.compilesExpressions &&
        result is SpelCompiled &&
        result.operations <= spel.SpelParserConfiguration.defaultMaxOperations;
    return QueryExpressionModel(
      text,
      compiled: compiled,
      extensionIds: compiled ? result.extensions : const {},
    );
  }

  // Adds to [check] the problem of the method [member] ([where]), whose
  // query expressions are [sources], when a cache annotation caches it
  // with a key that does not read the user its query reads (see
  // `cachedCallerQueryProblems`).
  void _checkCachedCallerQuery(
    RepositoryCheck check,
    String where,
    ProxyMember member,
    Iterable<String> sources,
  ) {
    check.problems.addAll(
      cachedCallerQueryProblems(
        where,
        expressions: sources,
        methodAnnotations: member.mergedAnnotations,
        repository: check.element,
        parameters: [for (final parameter in member.parameters) parameter.name],
        extensions: data.queryExtensions,
      ),
    );
  }

  // The tables and columns the application's entities, migrations and
  // init scripts (among [resources]) say, and the [variants] of schemas
  // found elsewhere.
  DataSchema _dataSchema(
    Map<String, String> resources, [
    List<List<String>> variants = const [],
  ]) {
    final sources = SchemaSources.find(resources);
    // Migrations of several databases: any one of them may be the schema.
    return DataSchema.fromScripts([...sources.variants, ...variants])
      ..reliable = sources.reliable
      ..addEntities(
        [
          for (final entity in data.entities)
            if (_table.hasAnnotationOf(entity.element))
              _entityDescription(entity),
        ],
        customNaming: module.beans.any(
          (bean) => _namingStrategy.isAssignableFromType(bean.type),
        ),
      );
  }
}

// What the schema knows of [entity]: its table, and how each property is
// stored (a column, a mapped collection, nothing).
EntityDescription _entityDescription(EntityModel entity) {
  final table = ConstantReader(_table.firstAnnotationOf(entity.element));
  DartObject? annotation(EntityPropertyModel property, TypeChecker checker) {
    for (final a in property.annotations) {
      if (a.type != null && checker.isAssignableFromType(a.type!)) {
        return a;
      }
    }
    return null;
  }

  String? string(DartObject? object, String field) {
    final value = object == null ? null : ConstantReader(object).peek(field);
    return value != null && value.isString ? value.stringValue : null;
  }

  return EntityDescription(
    entity.element.name!,
    entity.element.library.uri.toString(),
    [
      for (final property in entity.properties)
        if (annotation(property, _transient) != null)
          EntityProperty(property.name, EntityPropertyKind.transient)
        else if (annotation(property, _mappedCollection) case final collection?)
          EntityProperty(
            property.name,
            EntityPropertyKind.collection,
            idColumn: string(collection, 'idColumn'),
            keyColumn: string(collection, 'keyColumn'),
            child: _childClassName(property.type),
          )
        else
          EntityProperty(
            property.name,
            EntityPropertyKind.column,
            column: string(annotation(property, _column), 'value'),
          ),
    ],
    table: table.peek('value')?.isString == true
        ? table.peek('value')!.stringValue
        : null,
  );
}

// The class a `@MappedCollection` holds: `C` of `List<C>`, `Set<C>`,
// `Map<K, C>`, or the type itself.
String? _childClassName(DartType type) {
  if (type is! InterfaceType) {
    return null;
  }
  final inner = type.typeArguments.isEmpty ? type : type.typeArguments.last;
  return inner is InterfaceType ? inner.element.name : null;
}
