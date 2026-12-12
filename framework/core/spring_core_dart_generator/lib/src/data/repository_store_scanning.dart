part of 'data_scanner.dart';

// What a data repository asks of its store beyond the CRUD and the derived
// finds, and the build's check that the store can do it:
//
//  * `@Procedure('name')`: a call of a database function, told to the starter
//    by a `ProcedureMethod` (see `ProcedureMethodModel`);
//  * a store's own query (an annotation whose class carries
//    `@QueryAnnotation`, the Supabase starter's `@PostgrestQuery`), told to
//    the starter by a `StoreQueryMethod` (see `StoreQueryMethodModel`) and
//    checked against the repository's store when the build knows it;
//  * `watch…By` (`Stream<List<T>>`: the result of the query, kept up to
//    date) and `changes…By` (`Stream<RowChange<T>>`: the changes of the
//    rows the conditions match), derived from the name as a find is;
//  * the capabilities the methods need (`StoreNeed`), written into the
//    generated class as `StoreRequirement`s and compared here with the
//    store when the build knows it (`DataStoreBuild`);
//  * `@Transactional` of any bean against the application's default store.
//
// ```dart
// @UseStore('documents')        // a store described without transactions
// abstract interface class Notes implements CrudRepository<Note, int> {
//   @Lock(LockMode.pessimisticWrite)
//   Future<Note?> findByTitle(String title);   // build error:
//   // Notes.findByTitle: @Lock needs a store with row locks, and the
//   // documents store is none: ...
// }
// ```

const _procedure = TypeChecker.fromUrl('$_dataAnnotations#Procedure');
const _queryAnnotation = TypeChecker.fromUrl(
  '$_dataAnnotations#QueryAnnotation',
);
const _queryAnnotationPart = TypeChecker.fromUrl(
  '$_dataAnnotations#QueryAnnotationPart',
);

// The prefixes of a derived find (`findByTitle`, `streamAllBy`).
const _findPrefixes = {'find', 'read', 'get', 'query', 'search', 'stream'};
const _useStore = TypeChecker.fromUrl('$_dataAnnotations#UseStore');
const _useDataSource = TypeChecker.fromUrl('$_dataAnnotations#UseDataSource');
const _rowChange = TypeChecker.fromUrl(
  'package:spring_boot_starter_data/src/store/row_change.dart#RowChange',
);

// An annotation whose class carries a mark of a store (`@QueryAnnotation`,
// `@QueryAnnotationPart`): the store, the name of its class, and whether
// it inserts the aggregates of its method (`@QueryAnnotation(inserts:
// true)`).
typedef _MarkedAnnotation = ({
  DartObject annotation,
  String store,
  String name,
  bool inserts,
});

extension _RepositoryStoreScanning on DataScanner {
  /// The `@Procedure` methods of [repository] and of its supertypes, each with
  /// its annotation; a method overridden further down is read once.
  Iterable<(MethodElement, DartObject)> _procedureMethods(
    ClassElement repository,
  ) sync* {
    final names = <String>{};
    for (final type in [
      repository.thisType,
      ...repository.thisType.allSupertypes,
    ]) {
      if (type.element.library.isInSdk) {
        continue;
      }
      for (final method in type.methods) {
        final name = method.name;
        if (method.isStatic || name == null || !names.add(name)) {
          continue;
        }
        if (_procedure.firstAnnotationOf(method) case final procedure?) {
          yield (method, procedure);
        }
      }
    }
  }

  /// What the starter is told of the `@Procedure` method [member], or `null`
  /// when it has a problem (added to [problems]). The result is what a
  /// `@Query` may return, without a `Page` or a `Slice`; the parameters
  /// are the function's arguments, so none is a `Pageable` or a `Sort`.
  ProcedureMethodModel? _procedureMethod(
    String where,
    ProxyMember member, {
    required DartObject procedure,
    required DartObject? query,
    required DartObject? lock,
    required DartObject? modifying,
    required DartType valueType,
    required bool isFuture,
    required bool isStream,
    required InterfaceElement entity,
    required List<String> problems,
  }) {
    final before = problems.length;
    void problem(String reason) => problems.add('$where: $reason');
    final name = ConstantReader(procedure).peek('name');
    if (name == null || !name.isString || name.stringValue.trim().isEmpty) {
      problem('@Procedure has no function name');
    }
    if (query != null) {
      problem(
        '@Procedure and @Query on one method: it calls a database function or '
        'runs SQL, not both',
      );
    }
    if (modifying != null) {
      problem(
        '@Modifying is for a @Query: a function changes what it changes; '
        'return what it returns, or nothing (Future<void>)',
      );
    }
    if (lock != null) {
      problem(
        '@Lock is for the derived find methods and findById: a function '
        'takes its own locks',
      );
    }
    if (!isFuture && !isStream) {
      problems.add(_notAsynchronous(where, valueType));
    }
    _noWindowParameters(
      member,
      problem,
      (special) =>
          'every parameter of a @Procedure method is an argument of the '
          'function; give the function a limit, an offset or an order as '
          'arguments of its own',
    );
    final (shape, element) = _rowsResult(
      valueType,
      problem,
      isFuture: isFuture,
      entity: entity,
      noWindow: (shape) =>
          '@Procedure cannot return a $shape: a function is not windowed; '
          'return a List, or give the function a limit and an offset as '
          'arguments',
      noScroll:
          '@Procedure cannot return a Window: a function is not scrolled; '
          'return a List, or give the function the keys to continue after '
          'as arguments',
    );
    if (problems.length > before) {
      return null;
    }
    return ProcedureMethodModel(
      member,
      procedure: procedure,
      shape: shape,
      element: element,
    );
  }

  /// The annotations of the first of [declarations] (a method, then the
  /// declarations it overrides) that has any whose class carries
  /// `@QueryAnnotation`: a store's own query (`@PostgrestQuery`), each
  /// with the store that runs it and the name of its class.
  List<_MarkedAnnotation> _storeQueriesOf(
    List<MethodElement> declarations,
  ) => _markedAnnotationsOf(declarations, _queryAnnotation);

  /// The annotations of the first of [declarations] that has any whose
  /// class carries `@QueryAnnotationPart`: what completes a store's own
  /// query (`@PostgrestUpdate`), each with its store and the name of its
  /// class.
  List<_MarkedAnnotation> _storeQueryPartsOf(
    List<MethodElement> declarations,
  ) => _markedAnnotationsOf(declarations, _queryAnnotationPart);

  // The annotations of the first of [declarations] that has any whose
  // class carries [mark] (with a `store`).
  List<_MarkedAnnotation> _markedAnnotationsOf(
    List<MethodElement> declarations,
    TypeChecker mark,
  ) {
    for (final declaration in declarations) {
      final found = [
        for (final annotation in declaration.metadata.annotations)
          if (annotation.computeConstantValue() case final value?)
            if (value.type?.element case final InterfaceElement marked?)
              if (mark.firstAnnotationOfExact(marked, throwOnUnresolved: false)
                  case final markValue?)
                (
                  annotation: value,
                  store:
                      ConstantReader(markValue).peek('store')?.stringValue ??
                      '',
                  name: marked.displayName,
                  inserts:
                      ConstantReader(markValue).peek('inserts')?.boolValue ??
                      false,
                ),
      ];
      if (found.isNotEmpty) {
        return found;
      }
    }
    return const [];
  }

  /// The methods of [repository] and of its supertypes with a store's own
  /// query annotation, each with it; a method overridden further down is
  /// read once.
  Iterable<(MethodElement, DartObject)> _storeQueryMethods(
    ClassElement repository,
  ) sync* {
    final names = <String>{};
    for (final type in [
      repository.thisType,
      ...repository.thisType.allSupertypes,
    ]) {
      if (type.element.library.isInSdk) {
        continue;
      }
      for (final method in type.methods) {
        final name = method.name;
        if (method.isStatic || name == null || !names.add(name)) {
          continue;
        }
        if (_storeQueriesOf([method]).firstOrNull case final query?) {
          yield (method, query.annotation);
        }
      }
    }
  }

  /// What the starter is told of the method [member] with the store's
  /// query [found] (more than one is a problem) and the annotations that
  /// complete it ([parts], of the same store), or `null` when it has a
  /// problem (added to [problems]). Checked as a `@Procedure` method is:
  /// the result is what a `@Query` may return; one parameter may be a
  /// `Pageable`, which a `Page` or a `Slice` needs, and none a `Sort`.
  /// The text itself, and what the store does with a `Pageable`, are the
  /// store's to check.
  StoreQueryMethodModel? _storeQueryMethod(
    String where,
    ProxyMember member, {
    required List<_MarkedAnnotation> found,
    required List<_MarkedAnnotation> parts,
    required DartObject? procedure,
    required DartObject? query,
    required DartObject? lock,
    required DartObject? modifying,
    required DartType valueType,
    required bool isFuture,
    required bool isStream,
    required InterfaceElement entity,
    required List<String> problems,
  }) {
    final before = problems.length;
    void problem(String reason) => problems.add('$where: $reason');
    final storeQuery = found.first;
    final name = storeQuery.name;
    if (found.length > 1) {
      problem(
        '${found.map((q) => '@${q.name}').join(' and ')} on one method: '
        'it runs one query; keep one',
      );
    }
    if (storeQuery.store.trim().isEmpty) {
      problem(
        '@$name is marked @QueryAnnotation without a store: name the store '
        "that runs it, @QueryAnnotation('supabase')",
      );
    }
    if (query != null) {
      problem(
        '@$name and @Query on one method: it runs the query of the '
        '${storeQuery.store} store or SQL, not both',
      );
    }
    if (procedure != null) {
      problem(
        '@$name and @Procedure on one method: it runs the query of the '
        '${storeQuery.store} store or calls a database function, not both',
      );
    }
    if (modifying != null) {
      problem(
        '@Modifying is for a @Query: @$name says in its own attributes '
        'what it does; remove @Modifying',
      );
    }
    if (lock != null) {
      problem(
        '@Lock is for the derived find methods and findById: @$name takes '
        'no lock',
      );
    }
    for (final part in parts) {
      if (part.store != storeQuery.store) {
        problem(
          '@${part.name} completes the query of the ${part.store} store, '
          'and @$name is one of the ${storeQuery.store} store: they do not '
          'go together',
        );
      }
    }
    if (!isFuture && !isStream) {
      problems.add(_notAsynchronous(where, valueType));
    }
    final pageables = [
      for (final parameter in member.parameters)
        if (PartTreeParser.isPageable(parameter.type)) parameter.name,
    ];
    if (pageables.length > 1) {
      problem(
        '${pageables.length} Pageable parameters (${pageables.join(', ')}): '
        'one gives the order and the window; keep one',
      );
    }
    for (final parameter in member.parameters) {
      if (PartTreeParser.isSort(parameter.type)) {
        problem(
          "the parameter '${parameter.name}' is a Sort: every parameter of a "
          '@$name method is an argument of its text, or the one Pageable; '
          'write the order in the text, or take a Pageable',
        );
      }
    }
    final positions = [
      for (final parameter in member.parameters)
        if (PartTreeParser.isScrollPosition(parameter.type)) parameter,
    ];
    final limits = [
      for (final parameter in member.parameters)
        if (PartTreeParser.isLimit(parameter.type)) parameter.name,
    ];
    if (limits.length > 1) {
      problem(
        '${limits.length} Limit parameters (${limits.join(', ')}): one says '
        'how many rows to read; keep one',
      );
    }
    if (limits.isNotEmpty && pageables.isNotEmpty) {
      problem(
        "the Limit '${limits.first}' and the Pageable '${pageables.first}' "
        'both cut the rows, and a Pageable already defines a limit, its page '
        'size: keep one',
      );
    }
    final (shape, element) = _rowsResult(
      valueType,
      problem,
      isFuture: isFuture,
      entity: entity,
      noWindow: pageables.isNotEmpty
          ? null
          : (shape) =>
                '@$name returns a $shape without a Pageable parameter: add '
                'one, or return a List and give the text its window',
      noScroll: positions.isNotEmpty || pageables.isNotEmpty
          ? null
          : '@$name returns a Window without a ScrollPosition parameter: '
                'add one (ScrollPosition.keyset() reads the first window) or '
                'a Pageable (the window of a page), or return a List and give '
                'the text its window',
    );
    _checkStoreScroll(name, positions, shape, valueType, problem);
    // An annotation that inserts takes the aggregates as its one
    // parameter; what they may be is the store's to check.
    final inserted = storeQuery.inserts ? member.parameters : null;
    if (inserted != null && inserted.length != 1) {
      final one = IndefiniteArticle.before(entity.displayName);
      problem(
        '@$name inserts the aggregates of its one parameter, and the method '
        'has ${inserted.length}: take one, $one or a List of them',
      );
    }
    if (problems.length > before) {
      return null;
    }
    return StoreQueryMethodModel(
      member,
      annotation: storeQuery.annotation,
      store: storeQuery.store,
      annotationName: name,
      shape: shape,
      element: element,
      parts: [for (final part in parts) part.annotation],
      partNames: [for (final part in parts) part.name],
      pageable: pageables.firstOrNull,
      scrollPosition: positions.firstOrNull?.name,
      limit: limits.firstOrNull,
      inserts: inserted?.single.name,
    );
  }

  // Adds to [problem] what is wrong with the ScrollPosition parameters
  // ([positions]) of a method of the store's annotation [name]: more than
  // one, one that is nullable, one for a result that is no Window.
  void _checkStoreScroll(
    String name,
    List<ProxyParameter> positions,
    ResultShape shape,
    DartType valueType,
    void Function(String reason) problem,
  ) {
    if (positions.length > 1) {
      problem(
        '${positions.length} ScrollPosition parameters '
        '(${positions.map((p) => p.name).join(', ')}): one says where the '
        'Window starts; keep one',
      );
    }
    final position = positions.firstOrNull;
    if (position == null) {
      return;
    }
    if (position.type.nullabilitySuffix == NullabilitySuffix.question) {
      problem(
        "the ScrollPosition parameter '${position.name}' must not be "
        'nullable: ScrollPosition.keyset() (or ScrollPosition.offset()) '
        'reads the first window',
      );
    }
    if (shape != ResultShape.window) {
      problem(
        "the ScrollPosition parameter '${position.name}' says where a "
        'Window starts, and @$name returns '
        '${valueType is VoidType ? 'nothing' : valueType.getDisplayString()}'
        ': return a Window (a Future of it), or remove the parameter',
      );
    }
  }

  // The text of [model] when it runs a store's own query whose language
  // the store's part registered, kept for the check at the end of the
  // scan: its expressions and the columns it names.
  StoreQueryText? _storeQueryText(
    String where,
    RepositoryMethodModel model,
    InterfaceElement entity,
  ) {
    if (model is! StoreQueryMethodModel) {
      return null;
    }
    final syntax = data.storeQuerySyntaxes[model.store];
    final text = syntax?.textOf(model.annotation);
    if (syntax == null || text == null) {
      return null;
    }
    return StoreQueryText(where, text, entity, model, syntax);
  }

  // Adds a problem for each parameter of [member] that is a `Pageable`, a
  // `Sort`, a `Limit` or a `ScrollPosition`, for a method whose parameters
  // are all arguments ([why]).
  void _noWindowParameters(
    ProxyMember member,
    void Function(String reason) problem,
    String Function(String special) why,
  ) {
    for (final parameter in member.parameters) {
      final special = PartTreeParser.isPageable(parameter.type)
          ? 'Pageable'
          : PartTreeParser.isSort(parameter.type)
          ? 'Sort'
          : PartTreeParser.isLimit(parameter.type)
          ? 'Limit'
          : PartTreeParser.isScrollPosition(parameter.type)
          ? 'ScrollPosition'
          : null;
      if (special != null) {
        problem(
          "the parameter '${parameter.name}' is a $special: ${why(special)}",
        );
      }
    }
  }

  // The shape of the result [valueType] of a method whose rows have no
  // mapper of their own, and what one row becomes (`null` for nothing,
  // `Future<void>`); a stream in a future, a page or a slice ([noWindow],
  // null when the method has the window for one) and a type rows cannot
  // become are problems.
  (ResultShape, DartType?) _rowsResult(
    DartType valueType,
    void Function(String reason) problem, {
    required bool isFuture,
    required InterfaceElement entity,
    required String Function(String shape)? noWindow,
    required String? noScroll,
  }) {
    if (valueType is VoidType) {
      return (ResultShape.single, null);
    }
    final wrapped = PartTreeParser.wrapped(valueType);
    final shape = wrapped?.$1 ?? ResultShape.single;
    final element = wrapped?.$2 ?? valueType;
    if (shape == ResultShape.stream && isFuture) {
      problem(
        'a Stream is already asynchronous: return Stream<'
        '${element.getDisplayString()}>, not a Future of it',
      );
    }
    if ((shape == ResultShape.page || shape == ResultShape.slice) &&
        noWindow != null) {
      problem(noWindow(shape.name));
    }
    if (shape == ResultShape.window && noScroll != null) {
      problem(noScroll);
    }
    if (_unreadable(element, entity) case final reason?) {
      // Such rows have no mapper of their own.
      problem(reason.replaceAll(', or give a rowMapper', ''));
    }
    return (shape, element);
  }

  /// The model of the derived method [member] whose name starts with
  /// `watch` or `changes` ([prefix]), or `null` when it has a problem
  /// (added to [problems]).
  ///
  /// * `watch…By…` returns `Stream<List<Entity>>`: the result of the query
  ///   of its name (conditions, `First`/`Top`, `Distinct`, `OrderBy`, a
  ///   `Sort` or a `Pageable` parameter), emitted again after every change
  ///   that concerns it.
  /// * `changes…By…` returns `Stream<RowChange<Entity>>`: the changes of
  ///   the rows its conditions match; it is no result, so it has no order
  ///   and no window.
  /// * Nothing after `By` means every row: `watchAllBy()`,
  ///   `changesAllBy()`, as `findAllBy()` does.
  DerivedMethodModel? _liveMethod(
    String where,
    ProxyMember member, {
    required String prefix,
    required DartObject? lock,
    required QueryEntity entity,
    required List<QueryParameter> parameters,
    required List<String> problems,
  }) {
    final watching = prefix == 'watch';
    final before = problems.length;
    void problem(String reason) => problems.add('$where: $reason');
    const parser = PartTreeParser();
    final PartTreeModel tree;
    try {
      tree = parser.parse(member.name, entity);
      parser.validate(
        tree,
        entity,
        parameters,
        returnType: member.returnType,
        isFuture: false,
        checkReturn: false,
      );
    } on QueryProblem catch (found) {
      problem(found.reason);
      return null;
    }
    final expected = watching
        ? 'Stream<List<${entity.name}>>'
        : 'Stream<RowChange<${entity.name}>>';
    if (!_isLiveResult(member.returnType, entity, watching: watching)) {
      problem(
        watching
            ? 'a watch method keeps the result of its query up to date: it '
                  'returns $expected, not '
                  '${member.returnType.getDisplayString()}'
            : 'a changes method reports the changes of the rows its '
                  'conditions match: it returns $expected, not '
                  '${member.returnType.getDisplayString()}',
      );
    }
    if (lock != null) {
      problem(
        '@Lock is for the derived find methods and findById: a $prefix '
        'method reads outside the transaction of its caller',
      );
    }
    final pageable = parameters
        .where((p) => PartTreeParser.isPageable(p.type))
        .firstOrNull;
    final sort = parameters
        .where((p) => PartTreeParser.isSort(p.type))
        .firstOrNull;
    if (!watching &&
        (pageable != null ||
            sort != null ||
            tree.sort.isNotEmpty ||
            tree.subject.maxResults != null ||
            tree.subject.distinct)) {
      problem(
        'a changes method reports changes, not a result: no First, Top, '
        'Distinct or OrderBy in its name, and no Sort or Pageable '
        'parameter (a watch method has them)',
      );
    }
    for (final parameter in parameters) {
      if (PartTreeParser.isScrollPosition(parameter.type)) {
        problem(
          "the parameter '${parameter.name}' is a ScrollPosition: a $prefix "
          'method follows every row of its query; scroll with a find that '
          'returns a Window',
        );
      }
      if (PartTreeParser.isLimit(parameter.type)) {
        problem(
          watching
              ? "the parameter '${parameter.name}' is a Limit: a watch method "
                    'cuts its result with First/Top in its name or a '
                    'Pageable (PageRequest.of(0, n))'
              : "the parameter '${parameter.name}' is a Limit: a changes "
                    'method reports changes, not a result; remove it',
        );
      }
    }
    if (problems.length > before) {
      return null;
    }
    return DerivedMethodModel(
      member,
      tree: tree,
      operation: watching ? DerivedOperation.watch : DerivedOperation.changes,
      arguments: [
        for (final parameter in parameters)
          if (!PartTreeParser.isPageable(parameter.type) &&
              !PartTreeParser.isSort(parameter.type))
            parameter.name,
      ],
      sort: sort?.name,
      pageable: pageable?.name,
    );
  }

  // `Stream<List<Entity>>` for a watch method, `Stream<RowChange<Entity>>`
  // for a changes method: nothing nullable, nothing else.
  bool _isLiveResult(
    DartType returned,
    QueryEntity entity, {
    required bool watching,
  }) {
    bool plain(DartType type) =>
        type is InterfaceType &&
        type.nullabilitySuffix == NullabilitySuffix.none;
    if (!plain(returned) ||
        !(returned as InterfaceType).isDartAsyncStream ||
        returned.typeArguments.length != 1) {
      return false;
    }
    final inner = returned.typeArguments.single;
    if (!plain(inner) ||
        (inner as InterfaceType).typeArguments.length != 1 ||
        !(watching ? inner.isDartCoreList : _rowChange.isExactlyType(inner))) {
      return false;
    }
    final row = inner.typeArguments.single;
    return plain(row) && entity.isEntity(row);
  }

  /// What the method [model] of a repository needs of its store.
  Iterable<StoreNeed> _needsOf(RepositoryMethodModel model) sync* {
    final name = model.member.name;
    switch (model) {
      case LockedMethodModel():
        yield StoreNeed(name, StoreCapability.locks);
      case QueryMethodModel():
        yield StoreNeed(name, StoreCapability.queries);
      case ProcedureMethodModel():
        yield StoreNeed(name, StoreCapability.functions);
      case StoreQueryMethodModel():
        // The store is checked by name (`_checkStoreQueries`), not by a
        // capability.
        break;
      case DerivedMethodModel(:final lock, :final operation):
        if (lock != null) {
          yield StoreNeed(name, StoreCapability.locks);
        }
        if (operation == DerivedOperation.watch ||
            operation == DerivedOperation.changes) {
          yield StoreNeed(name, StoreCapability.changes);
        }
    }
  }

  /// Whether a declaration of [method] in [hierarchy] (the interface or
  /// one it extends) is `@Transactional`.
  bool _transactionalMethod(
    MethodElement method,
    List<InterfaceType> hierarchy,
  ) => [
    method,
    for (final type in hierarchy)
      for (final other in type.element.methods)
        if (other.name == method.name && !other.isStatic) other,
  ].any(DataStoreBuild.isTransactional);

  /// Adds to [problems] what the repository [name] needs ([needs]) and its
  /// store lacks, when the build knows the store: its `@UseStore`, the SQL
  /// store with a `@UseDataSource`, else the application's default store.
  void _checkStore(
    String name,
    ClassElement element,
    List<StoreNeed> needs,
    List<String> problems,
  ) {
    final store = needs.isEmpty ? null : _storeOf(element);
    if (store == null) {
      return;
    }
    for (final need in needs) {
      final problem = data.stores.problem(name, need, store);
      if (problem != null && !problems.contains(problem)) {
        problems.add(problem);
      }
    }
  }

  /// Adds to [problems] the store queries among [methods] that the store
  /// of the repository [element] (called [name]) does not run, when the
  /// build knows the store: `@PostgrestQuery` on a repository of the SQL
  /// store.
  void _checkStoreQueries(
    String name,
    ClassElement element,
    List<RepositoryMethodModel> methods,
    List<String> problems,
  ) {
    final queries = methods.whereType<StoreQueryMethodModel>();
    final store = queries.isEmpty ? null : _storeOf(element);
    if (store == null) {
      return;
    }
    for (final query in queries) {
      if (query.store != store.name) {
        problems.add(
          '$name.${query.member.name}: @${query.annotationName} is a query '
          'of the ${query.store} store, and $name is on the ${store.name} '
          'store: put the repository on that store '
          "(@UseStore('${query.store}')), or write the query for this one "
          '(@Query, a derived query)',
        );
      }
    }
  }

  /// The described store of the repository [element], or null when the
  /// build cannot tell or does not know it.
  DescribedStore? _storeOf(ClassElement element) {
    if (data.stores.stores.isEmpty) {
      return null;
    }
    final useStore = _useStore.firstAnnotationOf(element);
    return data.stores.storeOf(
      useStore: useStore == null
          ? null
          : ConstantReader(useStore).peek('value')?.stringValue,
      usesDataSource: _useDataSource.hasAnnotationOf(element),
    );
  }

  /// Adds to [problems] the collection properties of [entity] (and of the
  /// children of its mapped collections) that the store of the repository
  /// [element] has no column for, when the build knows the store and the
  /// store says so (`collectionsNeedJson`: the SQL store): a `Map`, a
  /// `Set`, or a `List` of anything but simple values, with neither
  /// `@Json` nor `@MappedCollection`. Bytes (`List<int>`, `Uint8List`) are
  /// a column; a list of simple values may be one (an array of
  /// PostgreSQL), so the store decides when the repository is created.
  void _checkCollections(
    ClassElement element,
    ClassElement entity,
    List<String> problems,
  ) {
    if (!(_storeOf(element)?.collectionsNeedJson ?? false)) {
      return;
    }
    final root = _queryEntity(entity);
    final entities = [
      root,
      for (final property in root.properties)
        if (property.isMappedCollection)
          if (_childClass(property.type) case final child?) _queryEntity(child),
    ];
    for (final checked in entities) {
      for (final property in checked.columns) {
        if (property.isJson ||
            property.referencedId != null ||
            !_needsJson(property.type)) {
          continue;
        }
        final shown = property.type.getDisplayString();
        final problem = DataStoreBuild.collectionProblem(
          '${checked.name}.${property.name}',
          shown.endsWith('?') ? shown.substring(0, shown.length - 1) : shown,
        );
        if (!problems.contains(problem)) {
          problems.add(problem);
        }
      }
    }
  }

  // The class of the children of a mapped collection of [type]: the
  // element of a list or a set, the value of a map, else the type itself.
  ClassElement? _childClass(DartType type) {
    if (type is! InterfaceType) {
      return null;
    }
    final child =
        type.isDartCoreList || type.isDartCoreSet || type.isDartCoreMap
        ? type.typeArguments.last
        : type;
    return switch (child.element) {
      final ClassElement element => element,
      _ => null,
    };
  }

  // Whether a property of [type] is a collection no SQL database has a
  // column for.
  bool _needsJson(DartType type) {
    if (type is! InterfaceType) {
      return false;
    }
    if (type.isDartCoreMap || type.isDartCoreSet) {
      return true;
    }
    return type.isDartCoreList && !_isSimple(type.typeArguments.single);
  }

  // What a column, or an element of an array column, holds.
  bool _isSimple(DartType type) =>
      type.isDartCoreInt ||
      type.isDartCoreDouble ||
      type.isDartCoreNum ||
      type.isDartCoreBool ||
      type.isDartCoreString ||
      type.element is EnumElement ||
      (type is InterfaceType &&
          type.element.library.isDartCore &&
          const {'DateTime', 'BigInt'}.contains(type.element.name));

  /// Fails the beans whose `@Transactional` has no transaction to run in:
  /// the application's default store is described without transactions
  /// and the annotation names no transaction manager. A repository is
  /// checked with its own store, not here.
  void _checkTransactionalBeans() {
    if (data.stores.stores.isEmpty) {
      return;
    }
    for (final bean in module.beans) {
      final element = bean.type.element;
      if (bean.creation is RepositoryCreation) {
        continue;
      }
      if (data.stores.transactionalProblem(element) case final problem?) {
        scan.collectErrors(
          () => throw InvalidGenerationSource(
            problem,
            element: element,
            todo:
                'Select a store with transactions, name a transaction '
                'manager in @Transactional, or remove the annotation.',
          ),
        );
      }
    }
  }
}
