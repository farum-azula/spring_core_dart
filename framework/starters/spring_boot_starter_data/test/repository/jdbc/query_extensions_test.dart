// The EvaluationContextExtensions of the queries' SpEL, with fake
// extensions: what a bare name reads (a property, a function, a member of
// the root object), the id that reaches one extension alone (refused when
// it is a property the extension gives), that a name two extensions give
// is refused whatever their order (an extension that gives `principal`
// beside Spring Security's), what a compiled expression
// reaches through its input, that every call asks the extension again, the
// check of the start that refuses an expression reading such a name (before
// the first query, for a factory without a container), and the startup
// check of the extensions compiled expressions read. Spring
// Security's extension is tested in spring_security_core, and the build's
// checks in the generator.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../../mapping/support.dart' as mapped;
import 'support.dart';

// The root object of [_ShelfExtension]: the shelf a reader stands at.
final class Shelf {
  Shelf(this.from, this.label);

  final int from;
  final String label;

  int until(int years) => from + years;
}

// A shelf the test moves: each evaluation asks for the current one.
final class _ShelfExtension extends EvaluationContextExtension {
  _ShelfExtension(this.shelf);

  Shelf shelf;
  int roots = 0;

  @override
  String get extensionId => 'shelf';

  @override
  Map<String, Object?> get properties => {'label': 'property'};

  @override
  Map<String, Object> get functions => {
    'twice': (int year) => year * 2,
    'oldest': VarargsFunction((List<Object?> years) => years.cast<int>().min),
  };

  @override
  Shelf get rootObject {
    roots++;
    return shelf;
  }

  // Dart has no reflection: the extension says how a Shelf is read.
  @override
  void customize(StandardEvaluationContext context) => context
    ..addPropertyAccessor(
      FunctionPropertyAccessor<Shelf>(
        getters: {'from': (shelf) => shelf.from, 'label': (s) => s.label},
      ),
    )
    ..addMethodResolver(
      FunctionMethodResolver<Shelf>({
        'until': (shelf, args) => shelf.until(args.single! as int),
      }),
    );
}

// Another extension, asked after [_ShelfExtension].
final class _YearExtension extends EvaluationContextExtension {
  const _YearExtension();

  @override
  String get extensionId => 'year';

  @override
  Map<String, Object?> get properties => {'from': 1984, 'latest': 1999};
}

extension on Iterable<int> {
  int get min => reduce((a, b) => a < b ? a : b);
}

// A user an extension gives.
final class _User {
  const _User(this.username);

  final String username;
}

// Gives the properties it is made with, and reads the name of a [_User].
final class _Given extends EvaluationContextExtension {
  const _Given(this.extensionId, this.properties);

  @override
  final String extensionId;

  @override
  final Map<String, Object?> properties;

  @override
  void customize(StandardEvaluationContext context) =>
      context.addPropertyAccessor(
        FunctionPropertyAccessor<_User>(
          getters: {'username': (user) => user.username},
        ),
      );
}

void main() {
  setUpAll(() => SpringLog.handler = (_) {});

  group('the interpreter', () {
    final parser = SpelExpressionParser();

    Object? evaluate(
      String text,
      List<EvaluationContextExtension> extensions, [
      List<Object?> arguments = const [],
      List<String> parameters = const [],
    ]) {
      final context = QueryExpressionContext(
        entityName: '"books"',
        methodName: 'find',
        extensions: extensions,
      );
      return parser
          .parseExpression(text)
          .getValue(
            context.evaluationContext(
              arguments,
              parameters: parameters,
              introspector: Introspector.shared,
            ),
          );
    }

    test('reads a property, calls a function and a member of the root', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      expect(evaluate('from', [shelf]), 1960);
      expect(evaluate('until(9)', [shelf]), 1969);
      expect(evaluate('twice(from)', [shelf]), 3920);
      expect(evaluate('oldest(1999, 1965, 1984)', [shelf]), 1965);
      // A property hides a member of the root of the same name.
      expect(evaluate('label', [shelf]), 'property');
    });

    test('a name two extensions give is refused in either order; the id '
        'reaches one extension alone', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      const year = _YearExtension();
      for (final extensions in [
        [year, shelf],
        [shelf, year],
      ]) {
        expect(
          () => evaluate('from', extensions),
          throwsA(
            isA<SpelEvaluationException>().having(
              (e) => e.message,
              'message',
              contains(
                "'from' is given by more than one EvaluationContextExtension",
              ),
            ),
          ),
        );
      }
      expect(evaluate('shelf.from', [year, shelf]), 1960);
      expect(evaluate('year.from', [shelf, year]), 1984);
      expect(evaluate('shelf.until(1)', [year, shelf]), 1961);
      expect(evaluate('latest', [shelf, year]), 1999);
    });

    test('an extension that gives principal too makes principal.username '
        "fail, not read the other extension's", () {
      const security = _Given('security', {'principal': _User('alice')});
      const tenant = _Given('tenant', {
        'principal': _User('value-from-other-extension'),
        'tenantId': 7,
      });
      for (final extensions in [
        [tenant, security],
        [security, tenant],
      ]) {
        expect(
          () => evaluate('principal.username', extensions),
          throwsA(
            isA<SpelEvaluationException>().having(
              (e) => e.message,
              'message',
              allOf(
                contains("'principal' is given by more than one"),
                contains('tenant.principal'),
                contains('security.principal'),
              ),
            ),
          ),
        );
      }
      expect(
        evaluate('security.principal.username', [tenant, security]),
        'alice',
      );
      expect(evaluate('tenantId', [tenant, security]), 7);
    });

    test("an extension's id that is a property it gives is refused, read "
        'alone or through the id', () {
      const tenant = _Given('tenant', {'tenant': 'acme'});
      for (final text in ['tenant', "tenant + ':1'", 'tenant.tenant']) {
        expect(
          () => evaluate(text, [tenant]),
          throwsA(
            isA<SpelEvaluationException>().having(
              (e) => e.message,
              'message',
              contains(
                "'tenant' is the id of the EvaluationContextExtension "
                "'tenant' and a property it gives",
              ),
            ),
          ),
          reason: text,
        );
      }
    });

    test('a bare name of the expression only: an argument keeps its own', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      final other = Shelf(1000, 'argument');
      expect(evaluate('#root.from', [shelf], [other]), 1960);
      expect(evaluate('#other.from', [shelf], [other], ['other']), 1000);
      expect(evaluate('#other.label', [shelf], [other], ['other']), 'argument');
      expect(evaluate('#other.from + from', [shelf], [other], ['other']), 2960);
    });

    test('without the extension the name is unknown', () {
      expect(
        () => evaluate('from', const []),
        throwsA(isA<SpelEvaluationException>()),
      );
    });

    test('asks the root object once for each evaluation', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      expect(evaluate('from + until(1)', [shelf]), 3921);
      expect(shelf.roots, 1);
      shelf.shelf = Shelf(2000, 'moved');
      expect(evaluate('from', [shelf]), 2000);
      expect(shelf.roots, 2);
    });
  });

  group('the input of a compiled expression', () {
    test('gives the extension of an id', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      final input = QueryExpressionContext(
        entityName: '"books"',
        methodName: 'find',
        extensions: [const _YearExtension(), shelf],
      ).input(const []);
      expect(input.extension('shelf'), same(shelf));
      expect(
        () => input.extension('security'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains(
                'A compiled expression uses the EvaluationContextExtension '
                '"security", which is not given to what evaluates it (its '
                'extensions: year, shelf)',
              ),
              contains('keep its bean in the context'),
            ),
          ),
        ),
      );
    });
  });

  group('the startup check', () {
    test('names a method whose compiled expressions read a missing '
        'extension', () {
      final problems = const QueryExtensionValidator().validate(
        'NoteRepository',
        queries: const [
          QueryMethod(
            'findMine',
            Query('select * from notes where owner = :#{principal}'),
            element: ClassType<Object>(),
            extensionIds: {'security'},
          ),
          QueryMethod(
            'findAll',
            Query('select * from notes'),
            element: ClassType<Object>(),
          ),
        ],
        storeQueries: const [],
        extensions: [_ShelfExtension(Shelf(1960, 'root'))],
      );
      expect(problems, [
        allOf(
          startsWith('NoteRepository.findMine: '),
          contains('the EvaluationContextExtension "security"'),
          contains('its extensions: shelf'),
          contains('spring_security_core registers "security"'),
        ),
      ]);
    });

    test('passes when the application has every extension', () {
      expect(
        const QueryExtensionValidator().validate(
          'ShelfRepository',
          queries: const [
            QueryMethod(
              'fromShelf',
              Query('select * from books where year >= :#{from}'),
              element: ClassType<Object>(),
              extensionIds: {'shelf'},
            ),
          ],
          storeQueries: const [],
          extensions: [_ShelfExtension(Shelf(1960, 'root'))],
        ),
        isEmpty,
      );
    });

    test(
      'stops the creation of the repository with its other problems',
      () => withJdbc((jdbc) async {
        final factory = RepositoryFactory(
          mappingContext: jdbc.factory.mappingContext,
          converter: jdbc.factory.converter,
          jdbcDataSources: jdbc.factory.jdbcDataSources,
          validators: const [QueryExtensionValidator()],
        );
        expect(
          () => factory.operations<Book, int>(
            'ShelfRepository',
            annotations: const [UseStore('jdbc')],
            queries: [
              QueryMethod(
                'fromShelf',
                const Query('select * from books where year >= :#{from}'),
                element: const ClassType<Book>(),
                expressions: [
                  (input) =>
                      (input.extension('shelf').rootObject! as Shelf).from,
                ],
                extensionIds: const {'shelf'},
              ),
            ],
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                startsWith('Invalid repository ShelfRepository:'),
                contains('ShelfRepository.fromShelf: its compiled'),
                contains('its extensions: none'),
              ),
            ),
          ),
        );
      }),
    );
  });

  group('a repository', () {
    RepositoryFactory factoryFor(
      Jdbc jdbc,
      List<EvaluationContextExtension> extensions,
    ) => RepositoryFactory(
      mappingContext: jdbc.factory.mappingContext,
      converter: jdbc.factory.converter,
      jdbcDataSources: jdbc.factory.jdbcDataSources,
      extensions: extensions,
    );

    test(
      'runs compiled and interpreted expressions, each call reading the '
      'extension again',
      () => withJdbc((jdbc) async {
        await seedBooks(jdbc.sqlAuthors, jdbc.sqlBooks);
        final shelf = _ShelfExtension(Shelf(1980, 'root'));
        const interpreted = QueryMethod(
          'interpreted',
          Query(
            'select * from books where year >= :#{from} '
            'and year < :#{until(10)} order by year',
          ),
          element: ClassType<Book>(),
        );
        final compiled = QueryMethod(
          'compiled',
          const Query(
            'select * from books where year >= :#{from} order by year',
          ),
          element: const ClassType<Book>(),
          expressions: [
            (input) => (input.extension('shelf').rootObject! as Shelf).from,
          ],
          extensionIds: const {'shelf'},
        );
        final operations = factoryFor(jdbc, [shelf]).operations<Book, int>(
          'ShelfRepository',
          annotations: const [UseStore('jdbc')],
          queries: [interpreted, compiled],
        );
        Future<List<String>> titles(QueryMethod method) async => [
          for (final book in await operations.query<List<Book>>(
            method,
            const [],
          ))
            book.title,
        ];

        expect(await titles(interpreted), ['Neuromancer']);
        expect(await titles(compiled), [
          'Neuromancer',
          'Snow Crash',
          'Cryptonomicon',
          '100% Pure',
          'a_b',
          'axb',
        ]);
        shelf.shelf = Shelf(2000, 'moved');
        expect(await titles(interpreted), ['100% Pure', 'a_b', 'axb']);
        expect(await titles(compiled), ['100% Pure', 'a_b', 'axb']);
      }),
    );

    test(
      'a query expression that reads a name two extensions give stops the '
      'start, compiled or interpreted, and after the start the creation',
      () => withJdbc((jdbc) async {
        const security = _Given('security', {'principal': _User('alice')});
        const tenant = _Given('tenant', {'principal': _User('bob')});
        final factory = factoryFor(jdbc, [tenant, security])
          ..operations<Book, int>(
            'NoteRepository',
            annotations: const [UseStore('jdbc')],
            queries: [
              const QueryMethod(
                'interpreted',
                Query(
                  'select * from books where title = :#{principal.username}',
                ),
                element: ClassType<Book>(),
              ),
              QueryMethod(
                'compiled',
                const Query('select * from books where title = :#{principal}'),
                element: const ClassType<Book>(),
                expressions: [
                  (input) =>
                      input.extension('security').properties['principal'],
                ],
                extensionIds: const {'security'},
              ),
              const QueryMethod(
                'qualified',
                Query(
                  'select * from books where title = '
                  ':#{security.principal.username}',
                ),
                element: ClassType<Book>(),
              ),
            ],
          );
        expect(
          factory.afterSingletonsInstantiated,
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              allOf(
                contains(
                  'NoteRepository.interpreted: the expression '
                  ':#{principal.username}: ',
                ),
                contains(
                  'NoteRepository.compiled: the expression :#{principal}: ',
                ),
                contains('tenant.principal or security.principal'),
                isNot(contains('NoteRepository.qualified')),
              ),
            ),
          ),
        );
        expect(
          () => factory.operations<Book, int>(
            'LateRepository',
            annotations: const [UseStore('jdbc')],
            queries: const [
              QueryMethod(
                'late',
                Query('select * from books where title = :#{principal}'),
                element: ClassType<Book>(),
              ),
            ],
          ),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains('LateRepository.late: the expression :#{principal}'),
            ),
          ),
        );
      }),
    );

    test(
      'of a factory without a container refuses, from its first query, '
      'each call of a method whose expressions read a name two extensions '
      'give; its other methods run',
      () => withJdbc((jdbc) async {
        await seedBooks(jdbc.sqlAuthors, jdbc.sqlBooks);
        const security = _Given('security', {'principal': 'Neuromancer'});
        const tenant = _Given('tenant', {'principal': 'Snow Crash'});
        final compiled = QueryMethod(
          'compiled',
          const Query('select * from books where title = :#{principal}'),
          element: const ClassType<Book>(),
          expressions: [
            (input) => input.extension('security').properties['principal'],
          ],
          extensionIds: const {'security'},
        );
        const qualified = QueryMethod(
          'qualified',
          Query('select * from books where title = :#{tenant.principal}'),
          element: ClassType<Book>(),
        );
        final operations = factoryFor(jdbc, [tenant, security])
            .operations<Book, int>(
              'NoteRepository',
              annotations: const [UseStore('jdbc')],
              queries: [compiled, qualified],
            );
        final refused = throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains(
                'NoteRepository.compiled: the expression :#{principal}: ',
              ),
              contains('tenant.principal or security.principal'),
            ),
          ),
        );
        expect(() => operations.query<List<Book>>(compiled, const []), refused);
        expect(() => operations.query<List<Book>>(compiled, const []), refused);
        final books = await operations.query<List<Book>>(qualified, const []);
        expect([for (final book in books) book.title], ['Snow Crash']);
      }),
    );

    test(
      "a query expression that reads an extension's id that is a property "
      'it gives stops the start, with that extension alone',
      () => withJdbc((jdbc) async {
        const tenant = _Given('tenant', {'tenant': 'acme'});
        final factory = factoryFor(jdbc, [tenant])
          ..operations<Book, int>(
            'NoteRepository',
            annotations: const [UseStore('jdbc')],
            queries: const [
              QueryMethod(
                'ofTheTenant',
                Query('select * from books where title = :#{tenant}'),
                element: ClassType<Book>(),
              ),
            ],
          );
        expect(
          factory.afterSingletonsInstantiated,
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains(
                'NoteRepository.ofTheTenant: the expression :#{tenant}: '
                "'tenant' is the id of the EvaluationContextExtension "
                "'tenant' and a property it gives",
              ),
            ),
          ),
        );
      }),
    );

    test(
      'names each extension gives alone pass the check of the start',
      () => withJdbc((jdbc) async {
        factoryFor(jdbc, [
            _ShelfExtension(Shelf(1980, 'root')),
            const _YearExtension(),
          ])
          ..operations<Book, int>(
            'ShelfRepository',
            annotations: const [UseStore('jdbc')],
            queries: const [
              QueryMethod(
                'between',
                Query(
                  'select * from books where year >= :#{shelf.from} '
                  'and year < :#{latest} and :#{twice(1)} > 0',
                ),
                element: ClassType<Book>(),
              ),
            ],
          )
          ..afterSingletonsInstantiated();
      }),
    );

    test('two extensions of one id are refused', () {
      expect(
        () => RepositoryFactory(
          mappingContext: mapped.testContext(),
          converter: EntityConverter(),
          extensions: [
            _ShelfExtension(Shelf(1, 'a')),
            _ShelfExtension(Shelf(2, 'b')),
          ],
        ),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            contains(
              "two EvaluationContextExtensions have the id 'shelf' "
              '(_ShelfExtension and _ShelfExtension)',
            ),
          ),
        ),
      );
    });
  });
}
