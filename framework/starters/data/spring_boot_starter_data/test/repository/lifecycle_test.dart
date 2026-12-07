// The life of an aggregate as Spring Data JDBC's JdbcAggregateTemplate
// runs it, on the example (the memory store): the events and the entity
// callbacks of a save, a read and a delete, in order; whether the aggregate
// is new decided before any callback; the auditing among the
// BeforeConvertCallbacks at order 100; callbacks of one entity type only,
// or of a supertype; an immutable aggregate replaced by a callback; a
// callback's failure undoing the save; a callback that depends on a
// repository; Persistable; JdbcAggregateTemplate's insert and update.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../ids/callback_classes/callback_classes.dart';
import '../support/app.dart';

/// The example with [callbacks] as beans (and the module that knows the
/// entity types of the callback classes).
ApplicationContextRunner _with(List<EntityCallback<Object>> callbacks) {
  var runner = exampleRunner.withUserConfiguration(callbackClasses);
  for (final (index, callback) in callbacks.indexed) {
    runner = runner.withBean<EntityCallback<Object>>(
      () => callback,
      name: 'callback$index',
    );
  }
  return runner;
}

/// Records the RelationalEvents of [T] published in [example] in [log].
void _listen<T extends Object>(Example example, List<String> log) {
  example.context.context.addApplicationListener(
    ApplicationListenerAdapter.of<RelationalEvent<T>>(
      (event) => log.add('${event.runtimeType}'.split('<').first),
    ),
  );
}

void main() {
  group('save', () {
    test('the steps in order: BeforeConvert, BeforeSave, the write, '
        'AfterSave; each event before its callbacks; what the last callback '
        'returns is what save returns', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          _listen<Book>(app, log);
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          expect(log, [
            'BeforeConvertEvent',
            'BeforeConvertCallback',
            'BeforeSaveEvent',
            'BeforeSaveCallback',
            'AfterSaveEvent',
            'AfterSaveCallback',
          ]);
          expect(saved.subtitle, 'after save');
          // The write had the BeforeSaveCallback's change, not the AfterSave's.
          expect(
            (await app.books.findById(saved.id!))!.subtitle,
            'before save',
          );
        },
        runner: _with([
          BeforeConvertCallback<Book>((book) {
            log.add('BeforeConvertCallback');
            return book;
          }),
          BeforeSaveCallback<Book>((book) {
            log.add('BeforeSaveCallback');
            return book..subtitle = 'before save';
          }),
          AfterSaveCallback<Book>((book) {
            log.add('AfterSaveCallback');
            return book..subtitle = 'after save';
          }),
        ]),
      );
    });

    test('whether the aggregate is new is decided before the callbacks: an '
        'id a BeforeConvertCallback sets is inserted', () async {
      await withExample(
        (app) async {
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          expect(saved.id, 42);
          expect(saved.version, 1);
          expect((await app.books.findById(42))!.title, 'Dune');
          // An aggregate with an id and a version is updated, the callback's
          // id left as it is.
          saved.title = 'Dune!';
          final updated = await app.books.save(saved);
          expect(updated.id, 42);
          expect(updated.version, 2);
          expect(await app.books.count(), 1);
        },
        runner: _with([
          BeforeConvertCallback<Book>((book) => book..id ??= 42),
        ]),
      );
    });

    test(
      'the auditing is a BeforeConvertCallback of order 100: a callback '
      'of a lower order runs before it, one without an order after it',
      () async {
        final seen = <String, DateTime?>{};
        await withExample(
          (app) async {
            await app.books.save(Book(title: 'Dune', year: 1965));
            expect(seen['before'], isNull);
            expect(seen['after'], isNotNull);
          },
          runner: _with([
            BeforeConvertCallback<Book>((book) {
              seen['after'] = book.createdAt;
              return book;
            }),
            BeforeConvertCallback<Book>((book) {
              seen['before'] = book.createdAt;
              return book;
            }, order: 50),
          ]),
        );
      },
    );

    test('callbacks run in their order, the beans without one last, in the '
        'order of their beans', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          await app.books.save(Book(title: 'Dune', year: 1965));
          expect(log, ['order -5', 'order 10', 'first bean', 'second bean']);
        },
        runner: _with([
          BeforeSaveCallback<Book>(
            (book) => book..title = (log..add('first bean')).last,
          ),
          BeforeSaveCallback<Book>((book) {
            log.add('order 10');
            return book;
          }, order: 10),
          BeforeSaveCallback<Book>((book) {
            log.add('second bean');
            return book;
          }),
          BeforeSaveCallback<Book>((book) {
            log.add('order -5');
            return book;
          }, order: -5),
        ]),
      );
    });

    test('a callback of another entity is not called; one of Object is '
        'called for every aggregate', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          await app.books.save(Book(title: 'Dune', year: 1965));
          await app.authors.save(Author(name: 'Herbert'));
          expect(log, ['object Book', 'author', 'object Author']);
        },
        runner: _with([
          BeforeConvertCallback<Author>((author) {
            log.add('author');
            return author;
          }),
          BeforeConvertCallback<Object>((aggregate) {
            log.add('object ${aggregate.runtimeType}');
            return aggregate;
          }),
        ]),
      );
    });

    test('a class that implements a callback runs for its own entity type '
        'only', () async {
      final log = <String>[];
      await withExample((app) async {
        await app.books.save(Book(title: 'Dune', year: 1965));
        await app.authors.save(Author(name: 'Herbert'));
        expect(log, ['Dune']);
      }, runner: _with([BookTitles(log)]));
    });

    test('an immutable aggregate: the copy a callback returns is the one '
        'saved and returned', () async {
      await withExample(
        (app) async {
          final saved = await app.accounts.save(
            const Account(iban: 'DE01', owner: 'ada'),
          );
          expect(saved.owner, 'ADA');
          expect((await app.accounts.findById('DE01'))!.owner, 'ADA');
        },
        runner: _with([
          BeforeConvertCallback<Account>(
            (account) => Account(
              iban: account.iban,
              owner: account.owner.toUpperCase(),
              version: account.version,
            ),
          ),
        ]),
      );
    });

    test('a callback that fails fails the save, and nothing is written; in '
        'saveAll, nothing of the batch', () async {
      await withExample(
        (app) async {
          await expectLater(
            app.books.save(Book(title: 'refused', year: 1)),
            throwsA(isA<StateError>()),
          );
          expect(await app.books.count(), 0);
          await expectLater(
            app.books.saveAll([
              Book(title: 'fine', year: 1),
              Book(title: 'refused', year: 2),
            ]),
            throwsA(isA<StateError>()),
          );
          expect(await app.books.count(), 0);
        },
        runner: _with([
          BeforeSaveCallback<Book>(
            (book) =>
                book.title == 'refused' ? throw StateError('refused') : book,
          ),
        ]),
      );
    });

    test('a callback may depend on a repository (looked up when first '
        'needed)', () async {
      await withExample(
        (app) async {
          final first = await app.books.save(Book(title: 'Dune', year: 1965));
          final second = await app.books.save(Book(title: 'Emma', year: 1815));
          expect(first.subtitle, 'number 1');
          expect(second.subtitle, 'number 2');
        },
        runner: exampleRunner.withUserConfiguration(
          BeanModule('counting', [
            BeanDefinition<BeforeConvertCallback<Book>>(
              name: 'counting',
              types: const [
                BeforeConvertCallback<Book>,
                EntityCallback<Object>,
              ],
              source: 'lifecycle_test#counting',
              create: (r) {
                final books = r.dependency<BookRepository>();
                return BeforeConvertCallback<Book>(
                  (book) async =>
                      book..subtitle = 'number ${await books.count() + 1}',
                );
              },
            ),
          ]),
        ),
      );
    });

    test('@Order on a @Bean method places its callback', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          await app.books.save(Book(title: 'Dune', year: 1965));
          expect(log, ['ordered', 'plain']);
        },
        runner: exampleRunner.withUserConfiguration(
          BeanModule('ordered', [
            BeanDefinition<BeforeSaveCallback<Book>>(
              name: 'plain',
              types: const [BeforeSaveCallback<Book>, EntityCallback<Object>],
              source: 'lifecycle_test#plain',
              factoryMethodName: 'plain',
              create: (_) => BeforeSaveCallback<Book>((book) {
                log.add('plain');
                return book;
              }),
            ),
            BeanDefinition<BeforeSaveCallback<Book>>(
              name: 'ordered',
              types: const [BeforeSaveCallback<Book>, EntityCallback<Object>],
              source: 'lifecycle_test#ordered',
              factoryMethodName: 'ordered',
              order: 1,
              create: (_) => BeforeSaveCallback<Book>((book) {
                log.add('ordered');
                return book;
              }),
            ),
          ]),
        ),
      );
    });
  });

  group('read', () {
    test('every aggregate read: an AfterConvertEvent, then the '
        'AfterConvertCallbacks, whose result the method returns', () async {
      final events = <String>[];
      await withExample(
        (app) async {
          await seedBooks(app.authors, app.books);
          _listen<Book>(app, events);
          final dune = (await app.books.findById(1))!;
          expect(dune.title, 'DUNE');
          expect(events, ['AfterConvertEvent']);
          events.clear();
          final all = await app.books.findAll();
          expect(all.every((b) => b.title == b.title.toUpperCase()), isTrue);
          expect(events, hasLength(all.length));
          expect(events.toSet(), {'AfterConvertEvent'});
          expect(
            (await app.books.findByTitle('DUNE')).map((b) => b.title),
            isEmpty,
            reason: 'the query runs on the stored title',
          );
          expect(
            (await app.books.findByTitle('Dune')).single.title,
            'DUNE',
          );
          expect((await app.books.findOneByTitle('Dune'))!.title, 'DUNE');
          final page = await app.books.findByYearAfter(
            1980,
            PageRequest.of(0, 2),
          );
          expect(page.content.map((b) => b.title), everyElement(isUpperCase));
          final slice = await app.books.findByInStockIsTrue(
            PageRequest.of(0, 2),
          );
          expect(slice.content.map((b) => b.title), everyElement(isUpperCase));
          expect(
            await app.books.streamByInStock(true).map((b) => b.title).toList(),
            everyElement(isUpperCase),
          );
          expect(
            (await app.books.findAllById([1, 2])).map((b) => b.title),
            ['DUNE', 'DUNE MESSIAH'],
          );
          expect(
            (await app.books.findAllSorted(Sort.by(['title']))).first.title,
            (await app.books.findAll())
                .map((b) => b.title)
                .reduce((a, b) => a.compareTo(b) <= 0 ? a : b),
          );
        },
        runner: _with([
          AfterConvertCallback<Book>(
            (book) => book..title = book.title.toUpperCase(),
          ),
        ]),
      );
    });

    test('a count or an exists reads no aggregate: no event', () async {
      final events = <String>[];
      await withExample((app) async {
        await seedBooks(app.authors, app.books);
        _listen<Book>(app, events);
        await app.books.count();
        await app.books.existsById(1);
        expect(events, isEmpty);
      });
    });
  });

  group('delete', () {
    test(
      'of an instance: BeforeDeleteEvent with the id and the aggregate, '
      'BeforeDeleteCallback, AfterDeleteEvent, AfterDeleteCallback',
      () async {
        final log = <String>[];
        final ids = <Object?>[];
        await withExample(
          (app) async {
            final saved = await app.books.save(Book(title: 'Dune', year: 1965));
            app.context.context.addApplicationListener(
              ApplicationListenerAdapter.of<RelationalDeleteEvent<Book>>((
                event,
              ) {
                log.add('${event.runtimeType}'.split('<').first);
                ids.add(event.id);
                expect(event.entity?.title, 'Dune');
              }),
            );
            await app.books.delete(saved);
            expect(log, [
              'BeforeDeleteEvent',
              'BeforeDeleteCallback',
              'AfterDeleteEvent',
              'AfterDeleteCallback',
            ]);
            expect(ids, [saved.id, saved.id]);
            expect(await app.books.count(), 0);
          },
          runner: _with([
            BeforeDeleteCallback<Book>((book) {
              log.add('BeforeDeleteCallback');
              return book;
            }),
            AfterDeleteCallback<Book>((book) {
              log.add('AfterDeleteCallback');
              return book;
            }),
          ]),
        );
      },
    );

    test('by id: the two events with the id and no aggregate, no callback; '
        'deleteAll: nothing', () async {
      final events = <(String, Object?, Book?)>[];
      final callbacks = <String>[];
      await withExample(
        (app) async {
          await seedBooks(app.authors, app.books);
          app.context.context.addApplicationListener(
            ApplicationListenerAdapter.of<RelationalDeleteEvent<Book>>(
              (event) => events.add(
                (
                  '${event.runtimeType}'.split('<').first,
                  event.id,
                  event.entity,
                ),
              ),
            ),
          );
          await app.books.deleteById(1);
          expect(events, [
            ('BeforeDeleteEvent', 1, null),
            ('AfterDeleteEvent', 1, null),
          ]);
          events.clear();
          await app.books.deleteAllById([2, 3]);
          expect(events.map((e) => e.$2), [2, 2, 3, 3]);
          events.clear();
          await app.books.deleteAll();
          expect(events, isEmpty);
          expect(callbacks, isEmpty);
        },
        runner: _with([
          BeforeDeleteCallback<Book>((book) {
            callbacks.add('before');
            return book;
          }),
        ]),
      );
    });

    test('the version checked is the one of the instance given, as Spring '
        'makes the delete before the callbacks run', () async {
      await withExample(
        (app) async {
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          final stale = Book(
            id: saved.id,
            title: saved.title,
            year: saved.year,
            version: 99,
          );
          await expectLater(
            app.books.delete(stale),
            throwsA(isA<OptimisticLockingFailureException>()),
          );
          await app.books.delete(saved);
          expect(await app.books.count(), 0);
        },
        runner: _with([
          // A version it sets on the instance it returns changes nothing.
          BeforeDeleteCallback<Book>(
            (book) => Book(
              id: book.id,
              title: book.title,
              year: book.year,
              version: 7,
            ),
          ),
        ]),
      );
    });
  });

  group('events', () {
    test('a delegate with events off publishes nothing; with no publisher, '
        'nothing either', () {
      final published = <Object>[];
      EntityLifecycleEventDelegate(
        () => _Publisher(published),
        eventsEnabled: false,
      ).publishEvent(() => throw StateError('not made'));
      final on = EntityLifecycleEventDelegate(() => _Publisher(published));
      final book = Book(title: 'Dune', year: 1965);
      on.publishEvent(() => AfterSaveEvent<Book>(book));
      expect(published.single, isA<AfterSaveEvent<Book>>());
      EntityLifecycleEventDelegate(() => null).publishEvent(
        () => AfterSaveEvent<Book>(book),
      );
      expect(published, hasLength(1));
    });

    test('the events say their aggregate type; a delete event without an '
        'aggregate has its id as its source', () {
      final book = Book(title: 'Dune', year: 1965);
      expect(BeforeConvertEvent<Book>(book).type, Book);
      expect(BeforeConvertEvent<Book>(book).source, same(book));
      final byId = BeforeDeleteEvent<Book>(7, null);
      expect(byId.entity, isNull);
      expect(byId.source, 7);
    });
  });

  group('Persistable', () {
    test('an aggregate that implements it decides itself, before the '
        'version and the id', () async {
      await withExample((app) async {
        final entity = app.entity<Book>();
        const strategy = IsNewStrategy();
        expect(strategy.isNew(entity, _Flagged(isNew: true, id: 1)), isTrue);
        expect(strategy.isNew(entity, _Flagged(isNew: false)), isFalse);
      });
    });
  });

  group('JdbcAggregateTemplate', () {
    test('insert inserts an aggregate whose id and version are set; update '
        'updates; the callbacks and events run as for a repository', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          _listen<Book>(app, log);
          final template = app.context.getBean<JdbcAggregateTemplate>();
          final inserted = await template.insert(
            Book(id: 7, title: 'Dune', year: 1965, version: 3),
          );
          expect(inserted.id, 7);
          expect((await app.books.findById(7))!.title, 'Dune');
          expect(
            log,
            containsAllInOrder(['BeforeConvertEvent', 'AfterSaveEvent']),
          );
          expect(inserted.subtitle, 'converted');
          final loaded = (await template.findById<Book>(7))!..title = 'Dune!';
          final updated = await template.update(loaded);
          expect(updated.title, 'Dune!');
          expect(await template.count<Book>(), 1);
          expect(await template.existsById<Book>(7), isTrue);
          await template.deleteById<Book>(7);
          expect(await template.findAll<Book>(), isEmpty);
        },
        runner: _with([
          BeforeConvertCallback<Book>((book) => book..subtitle = 'converted'),
        ]),
      );
    });

    test('update of a row that is not there fails; insert of an id that is '
        'there fails; insertAll is atomic', () async {
      await withExample((app) async {
        final template = app.context.getBean<JdbcAggregateTemplate>();
        await expectLater(
          template.update(Book(id: 5, title: 'x', year: 1, version: 1)),
          throwsA(isA<DataAccessException>()),
        );
        await template.insert(Book(id: 1, title: 'a', year: 1));
        await expectLater(
          template.insert(Book(id: 1, title: 'again', year: 1)),
          throwsA(isA<DuplicateKeyException>()),
        );
        await expectLater(
          template.insertAll([
            Book(id: 2, title: 'b', year: 1),
            Book(id: 1, title: 'dup', year: 1),
          ]),
          throwsA(isA<DuplicateKeyException>()),
        );
        expect(await template.count<Book>(), 1);
      });
    });

    test('an entity type that is no entity is a clear error', () async {
      await withExample((app) async {
        final template = app.context.getBean<JdbcAggregateTemplate>();
        await expectLater(
          () => template.findAll<String>(),
          throwsA(isA<StateError>()),
        );
      });
    });
  });
}

final Matcher isUpperCase = predicate<String>(
  (text) => text == text.toUpperCase(),
  'upper case',
);

final class _Publisher implements ApplicationEventPublisher {
  _Publisher(this.published);

  final List<Object> published;

  @override
  void publishEvent<T extends Object>(T event) => published.add(event);
}

final class _Flagged implements Persistable<int> {
  _Flagged({required this.isNew, this.id});

  @override
  final int? id;

  @override
  final bool isNew;
}
