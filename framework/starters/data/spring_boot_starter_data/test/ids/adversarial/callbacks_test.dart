// Adversarial tests of the entity callbacks and the relational events, on the
// example (the memory store): which callbacks a repository picks by type, a
// callback or a listener that fails at each step (the error unchanged, the
// write undone), a callback that returns another type, the instance each
// event carries, callbacks that write other aggregates, the auditing as a
// callback, and the delete callback's id.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../support/app.dart';
import '../callback_classes/callback_classes.dart';

/// The example with the module of the callback classes (their entity
/// types).
ApplicationContextRunner get _runner =>
    exampleRunner.withUserConfiguration(callbackClasses);

ApplicationContextRunner _with(List<EntityCallback<Object>> callbacks) {
  var runner = _runner;
  for (final (index, callback) in callbacks.indexed) {
    runner = runner.withBean<EntityCallback<Object>>(
      () => callback,
      name: 'adversarialCallback$index',
    );
  }
  return runner;
}

/// A callback class of a library the build does not read: its entity type
/// is not known.
final class _Unread implements BeforeSaveCallback<Book> {
  @override
  Book onBeforeSave(Book aggregate) => aggregate;
}

/// A subclass, in a library the build does not read, of a callback class
/// of one it reads: the entity type of its superclass.
final class _EveryConversionHere extends EveryConversion {
  final List<String> seen = [];

  @override
  Object onBeforeConvert(Object aggregate) {
    seen.add('${aggregate.runtimeType}');
    return aggregate;
  }
}

final class _Boom implements Exception {
  _Boom(this.step);

  final String step;

  @override
  String toString() => 'Boom at $step';
}

void main() {
  group('the callbacks a repository picks by type', () {
    test('a class callback of a subtype of the entity is called for the '
        'instances of the subtype only: the save of a Book succeeds', () async {
      final special = SpecialBooksOnly();
      await withExample((app) async {
        final saved = await app.books.save(Book(title: 'Dune', year: 1965));
        expect(saved.id, isNotNull);
        expect(special.seen, isEmpty);
        await app.books.save(SpecialBook());
        expect(special.seen, ['special']);
      }, runner: _with([special]));
    });

    test('a class callback of a supertype (Object) is called for the '
        'aggregates of its subtypes, as Spring calls it', () async {
      final every = EveryAggregate();
      await withExample((app) async {
        await app.books.save(Book(title: 'Dune', year: 1965));
        await app.authors.save(Author(name: 'Herbert'));
        expect(every.seen, ['Book', 'Author']);
      }, runner: _with([every]));
    });

    test('a function callback of a subtype is called for the instances of '
        'the subtype only', () async {
      final seen = <String>[];
      await withExample(
        (app) async {
          await app.books.save(Book(title: 'Dune', year: 1965));
          await app.books.save(SpecialBook());
          expect(seen, ['special']);
        },
        runner: _with([
          BeforeSaveCallback<SpecialBook>((book) {
            seen.add(book.title);
            return book;
          }),
        ]),
      );
    });

    test('a subclass of a callback class the build read has the entity '
        'type of that class', () async {
      final every = _EveryConversionHere();
      await withExample((app) async {
        await app.books.save(Book(title: 'Dune', year: 1965));
        await app.authors.save(Author(name: 'Herbert'));
        expect(every.seen, ['Book', 'Author']);
      }, runner: _with([every]));
    });

    test('a callback class whose entity type the build did not read is '
        'refused at the first save, with what to change', () async {
      await withExample((app) async {
        await expectLater(
          app.books.save(Book(title: 'Dune', year: 1965)),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('_Unread has no known entity type'),
                contains('BeforeSaveCallback<Book>(callback.onBeforeSave)'),
              ),
            ),
          ),
        );
        expect(await app.books.count(), 0);
      }, runner: _with([_Unread()]));
    });
  });

  group('a callback that throws fails the call with its own error and undoes '
      'the write', () {
    test('BeforeConvert, BeforeSave, AfterSave', () async {
      for (final step in ['BeforeConvert', 'BeforeSave', 'AfterSave']) {
        final error = _Boom(step);
        await withExample(
          (app) async {
            await expectLater(
              app.books.save(Book(title: 'Dune', year: 1965)),
              throwsA(same(error)),
              reason: step,
            );
            expect(await app.books.count(), 0, reason: step);
          },
          runner: _with([
            switch (step) {
              'BeforeConvert' => BeforeConvertCallback<Book>(
                (_) => throw error,
              ),
              'BeforeSave' => BeforeSaveCallback<Book>((_) => throw error),
              _ => AfterSaveCallback<Book>((_) => throw error),
            },
          ]),
        );
      }
    });

    test('an AfterSaveCallback that fails on an update leaves the row as it '
        'was, its version too', () async {
      await withExample(
        (app) async {
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          await expectLater(
            app.books.save(saved..title = 'fail'),
            throwsA(isA<_Boom>()),
          );
          final stored = (await app.books.findById(saved.id!))!;
          expect(stored.title, 'Dune');
          expect(stored.version, 1);
        },
        runner: _with([
          AfterSaveCallback<Book>(
            (book) => book.title == 'fail' ? throw _Boom('update') : book,
          ),
        ]),
      );
    });

    test('AfterConvert: the read fails with the error itself', () async {
      final error = _Boom('AfterConvert');
      var armed = false;
      await withExample(
        (app) async {
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          armed = true;
          await expectLater(
            app.books.findById(saved.id!),
            throwsA(same(error)),
          );
          await expectLater(app.books.findAll(), throwsA(same(error)));
          await expectLater(
            app.books.streamByInStock(true).toList(),
            throwsA(same(error)),
          );
          await expectLater(
            app.books.findByYearAfter(1900, PageRequest.of(0, 5)),
            throwsA(same(error)),
          );
        },
        runner: _with([
          AfterConvertCallback<Book>((book) => armed ? throw error : book),
        ]),
      );
    });

    test('BeforeDelete and AfterDelete: the row is still there', () async {
      for (final step in ['BeforeDelete', 'AfterDelete']) {
        final error = _Boom(step);
        await withExample(
          (app) async {
            final saved = await app.books.save(Book(title: 'Dune', year: 1965));
            await expectLater(
              app.books.delete(saved),
              throwsA(same(error)),
              reason: step,
            );
            expect(await app.books.count(), 1, reason: step);
            await expectLater(
              app.books.deleteAllOf([saved]),
              throwsA(same(error)),
              reason: step,
            );
            expect(await app.books.count(), 1, reason: step);
          },
          runner: _with([
            if (step == 'BeforeDelete')
              BeforeDeleteCallback<Book>((_) => throw error)
            else
              AfterDeleteCallback<Book>((_) => throw error),
          ]),
        );
      }
    });

    test('in saveAll of immutable accounts, a failure of the second leaves '
        'neither', () async {
      await withExample(
        (app) async {
          await expectLater(
            app.accounts.saveAll(const [
              Account(iban: 'DE01', owner: 'ada'),
              Account(iban: 'DE02', owner: 'bad'),
            ]),
            throwsA(isA<_Boom>()),
          );
          expect(await app.accounts.count(), 0);
        },
        runner: _with([
          AfterSaveCallback<Account>(
            (account) => account.owner == 'bad' ? throw _Boom('x') : account,
          ),
        ]),
      );
    });
  });

  group('a listener that throws fails the call with its own error and undoes '
      'the write', () {
    Future<void> failing<E extends RelationalEvent<Object>>(
      Future<void> Function(Example app) body,
    ) => withExample((app) async {
      app.context.context.addApplicationListener(
        ApplicationListenerAdapter.of<E>((_) => throw _Boom('$E')),
      );
      await body(app);
    });

    test('BeforeConvertEvent and AfterSaveEvent', () async {
      await failing<BeforeConvertEvent<Book>>((app) async {
        await expectLater(
          app.books.save(Book(title: 'Dune', year: 1965)),
          throwsA(isA<_Boom>()),
        );
        expect(await app.books.count(), 0);
      });
      await failing<AfterSaveEvent<Book>>((app) async {
        await expectLater(
          app.books.save(Book(title: 'Dune', year: 1965)),
          throwsA(isA<_Boom>()),
        );
        expect(await app.books.count(), 0);
      });
    });

    test('the delete events of a delete by id', () async {
      await withExample((app) async {
        final saved = await app.books.save(Book(title: 'Dune', year: 1965));
        app.context.context.addApplicationListener(
          ApplicationListenerAdapter.of<AfterDeleteEvent<Book>>(
            (_) => throw _Boom('after delete'),
          ),
        );
        await expectLater(
          app.books.deleteById(saved.id!),
          throwsA(isA<_Boom>()),
        );
        expect(await app.books.count(), 1);
      });
    });

    test('AfterConvertEvent fails a read', () async {
      await withExample((app) async {
        await app.books.save(Book(title: 'Dune', year: 1965));
        app.context.context.addApplicationListener(
          ApplicationListenerAdapter.of<AfterConvertEvent<Book>>(
            (_) => throw _Boom('read'),
          ),
        );
        await expectLater(app.books.findAll(), throwsA(isA<_Boom>()));
        await expectLater(app.books.findByTitle('Dune'), throwsA(isA<_Boom>()));
      });
    });
  });

  group('what a callback returns', () {
    test('another type than the entity is refused, and nothing is written', () {
      return withExample(
        (app) async {
          await expectLater(
            app.books.save(Book(title: 'Dune', year: 1965)),
            throwsA(
              isA<InvalidDataAccessApiUsageException>().having(
                (e) => e.message,
                'message',
                allOf(contains('String'), contains('Book')),
              ),
            ),
          );
          expect(await app.books.count(), 0);
          // An author is still saved: the callback returns it as it is.
          expect((await app.authors.save(Author(name: 'a'))).id, isNotNull);
        },
        runner: _with([
          BeforeConvertCallback<Object>(
            (aggregate) => aggregate is Book ? 'not a book' : aggregate,
          ),
        ]),
      );
    });

    test('each event carries the instance the callbacks of the step before '
        'returned: an immutable account copied twice', () async {
      final seen = <String, Account>{};
      await withExample(
        (app) async {
          app.context.context.addApplicationListener(
            ApplicationListenerAdapter.of<RelationalEvent<Account>>(
              (event) =>
                  seen['${event.runtimeType}'.split('<').first] = event.entity!,
            ),
          );
          final saved = await app.accounts.save(
            const Account(iban: 'DE01', owner: 'ada'),
          );
          expect(seen['BeforeConvertEvent']!.owner, 'ada');
          expect(seen['BeforeSaveEvent']!.owner, 'ADA');
          // The store's copy, with its version.
          expect(seen['AfterSaveEvent']!.owner, 'ADA!');
          expect(seen['AfterSaveEvent']!.version, 1);
          expect(saved.owner, 'ADA!?');
          expect((await app.accounts.findById('DE01'))!.owner, 'ADA!');
        },
        runner: _with([
          BeforeConvertCallback<Account>(
            (a) => Account(iban: a.iban, owner: a.owner.toUpperCase()),
          ),
          BeforeSaveCallback<Account>(
            (a) => Account(iban: a.iban, owner: '${a.owner}!'),
          ),
          AfterSaveCallback<Account>(
            (a) => Account(
              iban: a.iban,
              owner: '${a.owner}?',
              version: a.version,
            ),
          ),
        ]),
      );
    });
  });

  group('callbacks that write other aggregates', () {
    test('an author saved by a BeforeSaveCallback of a book is undone with '
        'the book when a later step fails', () async {
      await withExample(
        (app) async {
          await expectLater(
            app.books.save(Book(title: 'fail', year: 1965)),
            throwsA(isA<_Boom>()),
          );
          expect(await app.books.count(), 0);
          expect(await app.authors.count(), 0);
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          expect(saved.author!.id, isNotNull);
          // Only the author of the save that succeeded.
          expect((await app.authors.findAll()).single.name, 'Dune');
        },
        runner: exampleRunner.withUserConfiguration(
          BeanModule('writing', [
            BeanDefinition<BeforeSaveCallback<Book>>(
              name: 'authorOfBook',
              types: const [BeforeSaveCallback<Book>, EntityCallback<Object>],
              source: 'callbacks_test#authorOfBook',
              create: (r) {
                final authors = r.dependency<AuthorRepository>();
                return BeforeSaveCallback<Book>((book) async {
                  final author = await authors.save(Author(name: book.title));
                  return book..author = AggregateReference(author.id!);
                });
              },
            ),
            BeanDefinition<AfterSaveCallback<Book>>(
              name: 'failOnTitle',
              types: const [AfterSaveCallback<Book>, EntityCallback<Object>],
              source: 'callbacks_test#failOnTitle',
              create: (_) => AfterSaveCallback<Book>(
                (book) => book.title == 'fail' ? throw _Boom('after') : book,
              ),
            ),
          ]),
        ),
      );
    });

    test(
      'a caller that catches a callback error inside its transaction and '
      'commits gets an UnexpectedRollbackException, and nothing is kept',
      () async {
        await withExample(
          (app) async {
            final template = app.context.getBean<TransactionTemplate>();
            await expectLater(
              template.execute((_) async {
                await app.books.save(Book(title: 'kept?', year: 1));
                try {
                  await app.books.save(Book(title: 'fail', year: 2));
                } on _Boom {
                  // Swallowed: the repository's transaction joined ours and
                  // marked it rollback-only.
                }
              }),
              throwsA(isA<UnexpectedRollbackException>()),
            );
            expect(await app.books.count(), 0);
          },
          runner: _with([
            BeforeSaveCallback<Book>(
              (book) => book.title == 'fail' ? throw _Boom('x') : book,
            ),
          ]),
        );
      },
    );
  });

  group('the auditing is a BeforeConvertCallback of order 100', () {
    test(
      'an auditor that throws fails the save with its own error, as a '
      'callback does',
      () async {
        await withExample((app) async {
          final converter = app.context.getBean<EntityConverter>();
          final books = RepositoryFactory(
            mappingContext: app.mapping,
            converter: converter,
            auditing: AuditingHandler(
              converter: converter,
              auditorAware: _FailingAuditor(),
            ),
          ).operations<Book, int>('BookRepository');
          await expectLater(
            books.save(Book(title: 'Dune', year: 1965)),
            throwsA(isA<_Boom>()),
          );
        });
      },
    );

    test('the auditing runs on the copy an earlier callback returned, and a '
        'later callback sees its dates', () async {
      DateTime? seenByLater;
      await withExample(
        (app) async {
          final saved = await app.books.save(Book(title: 'Dune', year: 1965));
          expect(saved.createdAt, isNotNull);
          expect(saved.createdBy, 'librarian');
          expect(saved.subtitle, 'copied');
          expect(seenByLater, saved.createdAt);
        },
        runner: _with([
          BeforeConvertCallback<Book>(
            (book) => Book(
              title: book.title,
              year: book.year,
              subtitle: 'copied',
            ),
            order: 10,
          ),
          BeforeConvertCallback<Book>((book) {
            seenByLater = book.createdAt;
            return book;
          }, order: 101),
        ]),
      );
    });
  });

  group('the delete callbacks', () {
    test('the delete is of the instance given, as Spring makes it before '
        'the callbacks; what a BeforeDeleteCallback returns goes on to the '
        'AfterDelete steps', () async {
      Book? afterDelete;
      await withExample(
        (app) async {
          final first = await app.books.save(Book(title: 'a', year: 1));
          final second = await app.books.save(Book(title: 'b', year: 2));
          await app.books.delete(first);
          expect(await app.books.existsById(first.id!), isFalse);
          expect(await app.books.existsById(second.id!), isTrue);
          expect(afterDelete?.title, 'returned');
        },
        runner: _with([
          BeforeDeleteCallback<Book>(
            (book) => Book(id: 2, title: 'returned', year: book.year),
          ),
          AfterDeleteCallback<Book>((book) => afterDelete = book),
        ]),
      );
    });
  });

  group('AfterConvert on the read paths the lifecycle test leaves out', () {
    test('findAllPaged, a Set, Top, Distinct, a non-null single, a locked '
        'find, a JdbcAggregateTemplate find: all converted', () async {
      await withExample(
        (app) async {
          await seedBooks(app.authors, app.books);
          final paged = await app.books.findAllPaged(PageRequest.of(0, 3));
          expect(paged.content.map((b) => b.subtitle), everyElement('read'));
          expect(
            (await app.books.findByYear(1965)).map((b) => b.subtitle),
            everyElement('read'),
          );
          expect(
            (await app.books.findTop2ByOrderByYearDesc()).map(
              (b) => b.subtitle,
            ),
            everyElement('read'),
          );
          expect(
            (await app.books.findDistinctByInStock(true)).map(
              (b) => b.subtitle,
            ),
            everyElement('read'),
          );
          expect((await app.books.getByTitle('Dune')).subtitle, 'read');
          expect(
            (await app.books.findFirstByOrderByYearAsc())!.subtitle,
            'read',
          );
          final template = app.context.getBean<TransactionTemplate>();
          await template.execute((_) async {
            final locked = await app.books.findOneByYearAndTitle(1965, 'Dune');
            expect(locked!.subtitle, 'read');
          });
          final aggregates = app.context.getBean<JdbcAggregateTemplate>();
          expect((await aggregates.findById<Book>(1))!.subtitle, 'read');
          expect(
            (await aggregates.findAllSorted<Book>(Sort.by(['year']))).map(
              (b) => b.subtitle,
            ),
            everyElement('read'),
          );
        },
        runner: _with([
          AfterConvertCallback<Book>((book) => book..subtitle = 'read'),
        ]),
      );
    });

    test('the order of the callbacks: a function order, a @Bean @Order over '
        'the order of its function, a class that is Ordered', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          await app.books.save(Book(title: 'Dune', year: 1965));
          expect(log, ['function 1', 'bean 3', 'class 5', 'plain']);
        },
        runner: _runner
            .withBean<EntityCallback<Object>>(
              () => OrderedTitles(log),
              name: 'orderedClass',
            )
            .withBean<EntityCallback<Object>>(
              () => BeforeSaveCallback<Book>((book) {
                log.add('plain');
                return book;
              }),
              name: 'plainFunction',
            )
            .withBean<EntityCallback<Object>>(
              () => BeforeSaveCallback<Book>((book) {
                log.add('function 1');
                return book;
              }, order: 1),
              name: 'functionOne',
            )
            .withUserConfiguration(
              BeanModule('ordering', [
                BeanDefinition<BeforeSaveCallback<Book>>(
                  name: 'beanThree',
                  types: const [
                    BeforeSaveCallback<Book>,
                    EntityCallback<Object>,
                  ],
                  source: 'callbacks_test#beanThree',
                  factoryMethodName: 'beanThree',
                  order: 3,
                  create: (_) => BeforeSaveCallback<Book>((book) {
                    log.add('bean 3');
                    return book;
                  }, order: 10),
                ),
              ]),
            ),
      );
    });
  });

  group('JdbcAggregateTemplate', () {
    test('insert of an immutable account whose version says "stored": '
        'inserted, version 1', () async {
      await withExample((app) async {
        final template = app.context.getBean<JdbcAggregateTemplate>();
        final inserted = await template.insert(
          const Account(iban: 'DE09', owner: 'ada', version: 7),
        );
        expect(inserted.version, 1);
        expect((await app.accounts.findById('DE09'))!.owner, 'ada');
        // save of it now updates it.
        final updated = await app.accounts.save(
          Account(iban: 'DE09', owner: 'grace', version: inserted.version),
        );
        expect(updated.version, 2);
        expect(await app.accounts.count(), 1);
      });
    });

    test('update of a missing versioned row is an optimistic locking '
        'failure, and runs no AfterSave step', () async {
      final log = <String>[];
      await withExample(
        (app) async {
          final template = app.context.getBean<JdbcAggregateTemplate>();
          await expectLater(
            template.update(Book(id: 5, title: 'x', year: 1, version: 1)),
            throwsA(isA<OptimisticLockingFailureException>()),
          );
          expect(log, ['before save']);
        },
        runner: _with([
          BeforeSaveCallback<Book>((book) {
            log.add('before save');
            return book;
          }),
          AfterSaveCallback<Book>((book) {
            log.add('after save');
            return book;
          }),
        ]),
      );
    });

    test('updateAll is atomic: a stale second version leaves the first as it '
        'was', () async {
      await withExample((app) async {
        final template = app.context.getBean<JdbcAggregateTemplate>();
        final a = await app.books.save(Book(title: 'a', year: 1));
        final b = await app.books.save(Book(title: 'b', year: 2));
        await expectLater(
          template.updateAll([
            a..title = 'a2',
            Book(id: b.id, title: 'b2', year: 2, version: 9),
          ]),
          throwsA(isA<OptimisticLockingFailureException>()),
        );
        expect((await app.books.findById(a.id!))!.title, 'a');
        expect((await app.books.findById(a.id!))!.version, 1);
      });
    });

    test(
      'a template on the store "memory" of the data source "catalog" sees '
      'what the ReviewRepository (@UseStore, @UseDataSource) saved',
      () async {
        await withExample((app) async {
          final reviews = app.reviews;
          await reviews.save(Review(text: 'good'));
          final catalog = JdbcAggregateTemplate(
            app.context.getBean<RepositoryFactory>(),
            store: 'memory',
            dataSource: 'catalog',
          );
          expect((await catalog.findAll<Review>()).single.text, 'good');
          final plain = app.context.getBean<JdbcAggregateTemplate>();
          expect(await plain.count<Review>(), 0);
        });
      },
    );
  });
}

final class _FailingAuditor implements AuditorAware<String> {
  @override
  String? getCurrentAuditor() => throw _Boom('auditor');
}
