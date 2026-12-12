part of 'data_emitter.dart';

// The class of a data repository (see `RepositoryModel`): it extends the
// starter's `SimpleRepository` and writes one method for each of the
// interface's own, each a call of `RepositoryOperations`:
//
// ```dart
// class _$BookRepositoryImpl extends SimpleRepository<Book, int>
//     implements BookRepository {
//   _$BookRepositoryImpl(super.operations);
//
//   static _$BookRepositoryImpl $create(DependencyResolver r) =>
//       _$BookRepositoryImpl(r
//           .dependency<RepositoryFactory>()
//           .operations<Book, int>(
//             r'BookRepository',
//             queries: [_cards],
//             // What the methods need of the store (`@Query`, `@Procedure`,
//             // `@Lock`, a stream of changes, `@Transactional`).
//             requirements: const [
//               StoreRequirement(r'cards', DataStoreCapability.queries),
//             ],
//           ));
//
//   static const _findByTitleAndYear = PartTree(r'findByTitleAndYear', [
//     OrPart([Part(r'title'), Part(r'year')]),
//   ]);
//   static const _cards = QueryMethod(
//     r'cards',
//     Query(r'select title from books where year = :year'),
//     parameters: [r'year'],
//     element: ClassType<BookCard>(),
//   );
//   // A `:#{...}` expression the build compiles makes it a `static final`:
//   static final _sameTitle = QueryMethod(
//     r'sameTitle',
//     Query(r'select * from books where title = :#{#book.title}'),
//     parameters: [r'book'],
//     element: ClassType<Book>(),
//     expressions: [(arguments, context) => (arguments[0] as Book).title],
//   );
//
//   @override
//   Future<List<Book>> findByTitleAndYear(String title, int year) =>
//       this.operations.list(_findByTitleAndYear, [title, year]);
//
//   @override
//   Future<List<BookCard>> cards(int year) =>
//       this.operations.query<List<BookCard>>(_cards, [year]);
// }
// ```

extension _RepositoryEmitter on DataEmitter {
  /// The class of [model].
  Class repositoryClass(RepositoryModel model) {
    final element = model.type.element;
    final interfaceType = emission.type(model.type, element);
    final entity = emission.type(model.entityType, element);
    final id = emission.type(model.idType, element);
    final self = refer(model.className);
    final queries = [
      for (final method in model.methods)
        if (method is QueryMethodModel) method,
    ];
    final functions = [
      for (final method in model.methods)
        if (method is ProcedureMethodModel) method,
    ];
    final storeQueries = [
      for (final method in model.methods)
        if (method is StoreQueryMethodModel) method,
    ];
    // `this.operations`, so a parameter called `operations` cannot hide it.
    final operations = refer('this').property('operations');
    // `r.dependency<RepositoryFactory>().operations<T, ID>(r'X', ...)`.
    final created = refer('r')
        .property('dependency')
        .call([], {}, [_data('RepositoryFactory')])
        .property('operations')
        .call(
          [emission.string(element.name!)],
          {
            if (model.annotations.isNotEmpty)
              'annotations': literalConstList([
                for (final annotation in model.annotations)
                  emission.constant(annotation, element),
              ]),
            if (queries.isNotEmpty)
              'queries': literalList([
                for (final query in queries) refer(_staticName(query)),
              ]),
            if (functions.isNotEmpty)
              'functions': literalList([
                for (final function in functions) refer(_staticName(function)),
              ]),
            if (storeQueries.isNotEmpty)
              'storeQueries': literalList([
                for (final query in storeQueries) refer(_staticName(query)),
              ]),
            if (model.requirements.isNotEmpty)
              'requirements': literalConstList([
                for (final need in model.requirements)
                  _data('StoreRequirement').constInstance(
                    [
                      emission.string(need.method!),
                      _data(
                        'DataStoreCapability',
                      ).property(need.capability.name),
                    ],
                    {
                      if (need.usedBy case final usedBy?)
                        'usedBy': emission.string(usedBy),
                      if (need.fix case final fix?) 'fix': emission.string(fix),
                    },
                  ),
              ]),
          },
          [entity, id],
        );
    return Class(
      (c) => c
        ..docs.add(
          '/// Implements `${element.name}`: `SimpleRepository` has the CRUD '
          'methods.',
        )
        ..name = model.className
        ..extend = TypeReference(
          (t) => t
            ..symbol = 'SimpleRepository'
            ..url = _dataUrl
            ..types.addAll([entity, id]),
        )
        ..implements.add(interfaceType)
        ..constructors.add(
          Constructor(
            (k) => k.requiredParameters.add(
              Parameter(
                (p) => p
                  ..name = 'operations'
                  ..toSuper = true,
              ),
            ),
          ),
        )
        ..fields.addAll(
          [
            for (final method in model.methods)
              switch (method) {
                DerivedMethodModel() => Field(
                  (f) => f
                    ..static = true
                    ..modifier = FieldModifier.constant
                    ..name = _staticName(method)
                    ..assignment = _partTree(method.tree).code,
                ),
                QueryMethodModel() => _queryField(method, element),
                ProcedureMethodModel() => _procedureField(method, element),
                StoreQueryMethodModel() => _storeQueryField(method, element),
                LockedMethodModel() => null,
              },
          ].nonNulls,
        )
        ..methods.addAll([
          Method(
            (m) => m
              ..static = true
              ..name = r'$create'
              ..returns = self
              ..requiredParameters.add(
                Parameter(
                  (p) => p
                    ..name = 'r'
                    ..type = emission.spring('DependencyResolver'),
                ),
              )
              ..lambda = true
              ..body = self.newInstance([created]).code,
          ),
          for (final method in model.methods)
            _repositoryMethod(
              method,
              element,
              switch (method) {
                LockedMethodModel(:final lock) =>
                  operations
                      .property('findById')
                      .call(
                        [refer(method.member.parameters.first.name)],
                        {'lock': emission.constant(lock, element)},
                      ),
                QueryMethodModel(:final isStream) => _resultCall(
                  isStream ? 'queryStream' : 'query',
                  method,
                  operations,
                  element,
                ),
                ProcedureMethodModel() => _resultCall(
                  method.isStream ? 'procedureStream' : 'procedure',
                  method,
                  operations,
                  element,
                ),
                StoreQueryMethodModel() => _resultCall(
                  method.isStream ? 'storeQueryStream' : 'storeQuery',
                  method,
                  operations,
                  element,
                ),
                DerivedMethodModel() => _derivedCall(
                  method,
                  operations,
                  element,
                ),
              },
            ),
        ]),
    );
  }

  // The static field holding the `PartTree`, `QueryMethod`,
  // `ProcedureMethod` or `StoreQueryMethod` of [method].
  String _staticName(RepositoryMethodModel method) => '_${method.member.name}';

  // The `QueryMethod` of [method]: a constant, unless the type of what a
  // row becomes needs code (an enum with `@JsonValue`) or an expression is
  // compiled to a function.
  Field _queryField(QueryMethodModel method, Element element) {
    final member = method.member;
    final info = method.element == null
        ? null
        : emission.typeInfo(method.element!, element);
    final expressions = _queryExpressions(
      method.member,
      method.expressions,
      method.beans,
      element,
    );
    return Field(
      (f) => f
        ..static = true
        ..modifier =
            info?.$2 == false || expressions.any((e) => e != literalNull)
            ? FieldModifier.final$
            : FieldModifier.constant
        ..name = _staticName(method)
        ..assignment = _data('QueryMethod')
            .newInstance(
              [
                emission.string(member.name),
                emission.constant(method.query, element),
              ],
              {
                if (member.parameters.isNotEmpty)
                  'parameters': literalConstList([
                    for (final parameter in member.parameters)
                      emission.string(parameter.name),
                  ]),
                if (method.pageable case final index?)
                  'pageable': literalNum(index),
                if (method.sort case final index?) 'sort': literalNum(index),
                if (method.change == null && method.shape != ResultShape.list)
                  'shape': _data('QueryShape').property(method.shape.name),
                if (info != null) 'element': info.$1,
                if (method.change case final change?)
                  'change': _data('QueryChange').property(change.name),
                if (method.entities.isNotEmpty)
                  'entities': literalConstMap({
                    for (final MapEntry(:key, :value)
                        in method.entities.entries)
                      emission.string(key): emission.type(value, element),
                  }),
                if (expressions.isNotEmpty)
                  'expressions': expressions.any((e) => e != literalNull)
                      ? literalList(expressions)
                      : literalConstList(expressions),
                'extensionIds': ?_extensionIds(method.expressions),
              },
            )
            .code,
    );
  }

  // The `ProcedureMethod` of [method]: a constant, unless the type of what a
  // row becomes needs code (an enum with `@JsonValue`).
  Field _procedureField(ProcedureMethodModel method, Element element) {
    final member = method.member;
    final info = method.element == null
        ? null
        : emission.typeInfo(method.element!, element);
    return Field(
      (f) => f
        ..static = true
        ..modifier = info?.$2 == false
            ? FieldModifier.final$
            : FieldModifier.constant
        ..name = _staticName(method)
        ..assignment = _data('ProcedureMethod')
            .newInstance(
              [
                emission.string(member.name),
                emission.constant(method.procedure, element),
              ],
              {
                if (member.parameters.isNotEmpty)
                  'parameters': literalConstList([
                    for (final parameter in member.parameters)
                      emission.string(parameter.name),
                  ]),
                if (method.element != null && method.shape != ResultShape.list)
                  'shape': _data('QueryShape').property(method.shape.name),
                if (info != null) 'element': info.$1,
              },
            )
            .code,
    );
  }

  // The `StoreQueryMethod` of [method]: a constant, unless the type of
  // what a row becomes needs code (an enum with `@JsonValue`) or an
  // expression is compiled to a function.
  Field _storeQueryField(StoreQueryMethodModel method, Element element) {
    final member = method.member;
    final info = method.element == null
        ? null
        : emission.typeInfo(method.element!, element);
    final expressions = _queryExpressions(
      member,
      method.expressions,
      method.beans,
      element,
    );
    final compiled = expressions.any((e) => e != literalNull);
    return Field(
      (f) => f
        ..static = true
        ..modifier = info?.$2 == false || compiled
            ? FieldModifier.final$
            : FieldModifier.constant
        ..name = _staticName(method)
        ..assignment = _data('StoreQueryMethod')
            .newInstance(
              [
                emission.string(member.name),
                emission.constant(method.annotation, element),
              ],
              {
                'store': emission.string(method.store),
                'annotationName': emission.string(method.annotationName),
                if (member.parameters.isNotEmpty)
                  'parameters': literalConstList([
                    for (final parameter in member.parameters)
                      emission.string(parameter.name),
                  ]),
                if (method.element != null && method.shape != ResultShape.list)
                  'shape': _data('QueryShape').property(method.shape.name),
                if (info != null) 'element': info.$1,
                if (compiled) 'expressions': literalList(expressions),
                'extensionIds': ?_extensionIds(method.expressions),
                if (method.parts.isNotEmpty)
                  'parts': literalConstList([
                    for (final part in method.parts)
                      emission.constant(part, element),
                  ]),
                if (method.pageable case final pageable?)
                  'pageable': emission.string(pageable),
                if (method.scrollPosition case final position?)
                  'scrollPosition': emission.string(position),
                if (method.limit case final limit?)
                  'limit': emission.string(limit),
                if (method.inserts case final inserts?)
                  'inserts': emission.string(inserts),
              },
            )
            .code,
    );
  }

  // The ids of the extensions the compiled [expressions] read, for the
  // startup checks (`extensionIds: const {'security'}`); null for none.
  Expression? _extensionIds(List<QueryExpressionModel> expressions) {
    final ids = {
      for (final expression in expressions)
        if (expression.compiled) ...expression.extensionIds,
    };
    return ids.isEmpty
        ? null
        : literalConstSet({for (final id in ids) emission.string(id)});
  }

  // The `expressions` of the method [member], one for each `:#{...}` of
  // [expressions]: `null` for one the starter interprets, else the
  // library's function of the `SpelInput` of the call, shared by the places
  // that compiled the same expression with the same types.
  List<Expression> _queryExpressions(
    ProxyMember member,
    List<QueryExpressionModel> expressions,
    Map<String, InterfaceType> beans,
    Element element,
  ) => [
    for (final expression in expressions)
      if (expression.compiled)
        switch (compileQueryExpression(
          expression.text,
          repository: element.library!,
          member: member,
          beans: beans,
          cast: (value, type) => value.asA(emission.anyType(type, element)),
          extensions: data.queryExtensions,
        )) {
          SpelCompiled(:final code) => emission.compiledSpelFunction(
            expression.text,
            code,
          ),
          _ => throw StateError(
            'The expression :#{${expression.text}} compiled when the '
            'repository was scanned, not now.',
          ),
        }
      else
        literalNull,
  ];

  // `this.operations.query<R>(_x, [args])`, `...queryStream<E>(...)`, and
  // the same for a database function: `procedure<R>`, `procedureStream<E>`.
  Expression _resultCall(
    String operation,
    RepositoryMethodModel method,
    Expression operations,
    Element element,
  ) {
    final member = method.member;
    final returnType = member.returnType;
    // `Future<R>` gives `R`; a `Stream<E>` gives `E`.
    final valueType =
        returnType is InterfaceType &&
            (returnType.isDartAsyncFuture || returnType.isDartAsyncStream)
        ? returnType.typeArguments.single
        : returnType;
    return operations
        .property(operation)
        .call(
          [
            refer(_staticName(method)),
            _argumentList([
              for (final parameter in member.parameters) parameter.name,
            ]),
          ],
          {},
          [emission.anyType(valueType, element)],
        );
  }

  // `this.operations.list(_x, [args], sort: s)`; a page takes its
  // `Pageable` as the third argument, the others by name, with the
  // `Limit` and a window's `ScrollPosition`.
  Expression _derivedCall(
    DerivedMethodModel method,
    Expression operations,
    Element element,
  ) {
    final paged = method.operation == DerivedOperation.page;
    final projection = method.projection;
    // A DTO projection: `listAs<Card>(…, projection: const ClassType<Card>())`.
    return operations
        .property(
          projection == null
              ? method.operation.name
              : '${method.operation.name}As',
        )
        .call(
          [
            refer(_staticName(method)),
            _argumentList(method.arguments),
            if (paged) refer(method.pageable!),
          ],
          {
            if (projection != null)
              'projection': emission.typeInfo(projection, element).$1,
            if (method.scrollPosition case final position?)
              'position': refer(position),
            if (!paged)
              if (method.pageable case final pageable?)
                'pageable': refer(pageable),
            if (method.sort case final sort?) 'sort': refer(sort),
            if (method.limit case final limit?) 'limit': refer(limit),
            if (method.lock case final lock?)
              'lock': emission.constant(lock, element),
          },
          [?(projection == null ? null : emission.type(projection, element))],
        );
  }

  Expression _argumentList(List<String> names) => names.isEmpty
      ? literalConstList([])
      : literalList([for (final name in names) refer(name)]);

  // The method of [method]'s signature with [body] as its arrow body.
  Method _repositoryMethod(
    RepositoryMethodModel method,
    Element element,
    Expression body,
  ) {
    final member = method.member;
    return Method(
      (m) => m
        ..annotations.add(refer('override'))
        ..name = member.name
        ..returns = emission.anyType(member.returnType, element)
        ..requiredParameters.addAll([
          for (final parameter in member.parameters)
            if (!parameter.isNamed && parameter.isRequired)
              emission.parameter(parameter, element),
        ])
        ..optionalParameters.addAll([
          for (final parameter in member.parameters)
            if (parameter.isNamed || !parameter.isRequired)
              emission.parameter(parameter, element),
        ])
        ..lambda = true
        ..body = body.code,
    );
  }

  // The `PartTree` of a method name, without what is the default (a plain
  // find, no order, a simple property).
  Expression _partTree(PartTreeModel tree) => _data('PartTree').newInstance(
    [
      emission.string(tree.methodName),
      literalList([
        for (final or in tree.predicate)
          _data('OrPart').newInstance([
            literalList([
              for (final part in or.parts)
                _data('Part').newInstance([
                  emission.string(part.property),
                  // `ignoreCase` is the third positional parameter.
                  if (part.kind != PartKind.simpleProperty || part.ignoreCase)
                    _data('PartType').property(part.kind.name),
                  if (part.ignoreCase) literalTrue,
                ]),
            ]),
          ]),
      ]),
    ],
    {
      if (!tree.subject.isDefault)
        'subject': _data('Subject').newInstance(
          [_data('SubjectKind').property(tree.subject.kind.name)],
          {
            if (tree.subject.maxResults case final max?)
              'maxResults': literalNum(max),
            if (tree.subject.distinct) 'distinct': literalTrue,
          },
        ),
      if (tree.sort.isNotEmpty)
        'sort': _data('Sort').newInstance([
          literalList([
            for (final order in tree.sort)
              _data('SortOrder').newInstanceNamed(
                order.descending ? 'desc' : 'asc',
                [emission.string(order.property)],
              ),
          ]),
        ]),
    },
  );
}
