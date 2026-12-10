// The EvaluationContextExtensions of the queries' SpEL, with fake
// extensions: what a bare name reads (a property, a function, a member of
// the root object), the id that reaches one extension alone, the order of
// several, what a compiled expression reaches through the context, and that
// every call asks the extension again. Spring Security's extension is
// tested in spring_security_core, and the build's checks in the generator.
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
  Map<String, Object?> get properties => {'from': 1984, 'year': 1999};
}

extension on Iterable<int> {
  int get min => reduce((a, b) => a < b ? a : b);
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

    test('the id reaches one extension alone', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      const year = _YearExtension();
      expect(evaluate('from', [year, shelf]), 1984);
      expect(evaluate('from', [shelf, year]), 1960);
      expect(evaluate('shelf.from', [year, shelf]), 1960);
      expect(evaluate('year.from', [shelf, year]), 1984);
      expect(evaluate('shelf.until(1)', [year, shelf]), 1961);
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

  group('the context of a compiled expression', () {
    test('gives the extension of an id', () {
      final shelf = _ShelfExtension(Shelf(1960, 'root'));
      final context = QueryExpressionContext(
        entityName: '"books"',
        methodName: 'find',
        extensions: [const _YearExtension(), shelf],
      );
      expect(context.extension('shelf'), same(shelf));
      expect(
        () => context.extension('security'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains(
                'An expression of find uses the EvaluationContextExtension '
                '"security", which the repository does not have (its '
                'extensions: year, shelf)',
              ),
              contains('leave its bean in the context'),
            ),
          ),
        ),
      );
    });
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
            (arguments, context) =>
                (context.extension('shelf').rootObject! as Shelf).from,
          ],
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
