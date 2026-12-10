// The @DataTest slice written as functions (springBootTest with a
// DataTestSetup) on the application of the class tests: an included entity
// callback runs, the JdbcClient and the JdbcTemplate map rows into the
// application's @Table entity, and a query reads the application's
// extension of its SpEL. The class form is in entity_callback_test.dart and
// book_repository_test.dart.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/data_test/app/data_test_app.spring.dart';
import 'app/data_test_app.dart';

void main() {
  final data = DataTestSetup(springApplication, include: [TitleTrimmer]);
  final app = springBootTest(
    springApplication,
    properties: {...data.properties, 'spring.main.banner-mode': 'off'},
    initializers: [data.initializer],
  );

  Future<void> inTransaction(Future<void> Function() body) =>
      runInTestTransaction(app.context, body);

  test('an included entity callback runs on save', () async {
    await inTransaction(() async {
      final saved = await app.getBean<BookRepository>().save(
        Book(title: '  Dune  ', year: 1965),
      );
      expect(saved.title, 'Dune');
    });
  });

  test('the JdbcClient maps rows into the entity class', () async {
    await inTransaction(() async {
      await app.getBean<BookRepository>().save(Book(title: 'Emma', year: 1815));
      final books = await app
          .getBean<JdbcClient>()
          .sql('select * from books order by id')
          .query<Book>()
          .list();
      expect(books.map((book) => (book.title, book.year)), [('Emma', 1815)]);
      expect(books.single.id, isNotNull);
    });
  });

  test("a query reads the application's extension of its SpEL", () async {
    await inTransaction(() async {
      final books = app.getBean<BookRepository>();
      await books.save(Book(title: 'Dune', year: 1965));
      await app
          .getBean<JdbcClient>()
          .sql(
            'insert into books (title, year, created_by) '
            "values ('Emma', 1815, 'someone else')",
          )
          .update();
      final mine = await books.findMine();
      expect(mine.map((book) => book.title), ['Dune']);
    });
  });

  test("the JdbcTemplate's data-class mapper maps into the entity class", () {
    return inTransaction(() async {
      await app.getBean<BookRepository>().save(
        Book(title: 'Ulysses', year: 1922),
      );
      final template = app.getBean<JdbcTemplate>();
      final books = await template.query(
        'select * from books',
        const [],
        template.dataClassRowMapper<Book>(),
      );
      expect(books.single.title, 'Ulysses');
    });
  });
}
