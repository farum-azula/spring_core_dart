@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';

Map<String, Object?> _row(
  int id,
  String title, {
  bool done = false,
  int version = 1,
}) => {
  'id': id,
  'title': title,
  'list_id': 'l1',
  'done': done,
  'priority': 'low',
  'created_at': '2026-11-10T08:00:00Z',
  'version': version,
};

void main() {
  late MockHttpTransport transport;

  setUp(() => transport = MockHttpTransport());

  Future<void> withTodos(Future<void> Function(Todos todos) body) =>
      appRunner(transport).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await body(context.getBean<Todos>());
      });

  String query(int request) => Uri.decodeFull(
    transport.requests[request].url.query,
  );

  Object? sent(int request) =>
      jsonDecode(utf8.decode(transport.requests[request].body!));

  group('derived queries become filters of the REST API', () {
    setUp(() {
      transport
          .when(HttpMethod.get, '/rest/v1/todos')
          .respond(
            200,
            json: [_row(1, 'Buy milk')],
          );
    });

    test('equality and an order', () async {
      await withTodos((todos) async {
        final found = await todos.findByDoneOrderByCreatedAtDesc(false);
        expect(found.single.title, 'Buy milk');
        expect(found.single.listId, 'l1');
        expect(found.single.priority, Priority.low);
        expect(found.single.createdAt, DateTime.utc(2026, 11, 10, 8));
      });
      expect(query(0), 'done=eq.false&order=created_at.desc');
      final request = transport.requests.single;
      expect(request.headers['apikey'], 'anon-key');
      expect(request.headers['Authorization'], 'Bearer anon-key');
    });

    test(
      'text patterns are anchored expressions with the text escaped',
      () async {
        await withTodos(
          (todos) => todos.findByTitleStartingWithIgnoreCase(
            'a*b(c',
          ),
        );
        expect(
          transport.requests.single.url.queryParameters['title'],
          r'imatch.^a\*b\(c',
        );
      },
    );

    test('an Or is one parameter, its text values quoted', () async {
      await withTodos(
        (todos) => todos.findByListIdAndDoneOrPriority(
          'a,b)"c',
          true,
          Priority.high,
        ),
      );
      expect(
        transport.requests.single.url.queryParameters['or'],
        r'(and(list_id.eq."a,b)\"c",done.eq.true),priority.eq."high")',
      );
    });

    test('In, Between and the first of an order', () async {
      await withTodos((todos) async {
        await todos.findByIdIn([1, 2]);
        await todos.findByCreatedAtBetween(
          DateTime.utc(2026),
          DateTime.utc(2027),
        );
        await todos.findFirstByListIdOrderByIdDesc('l1');
      });
      expect(query(0), 'id=in.(1,2)');
      expect(
        transport.requests[1].url.queryParametersAll['created_at'],
        ['gte.2026-01-01T00:00:00.000Z', 'lte.2027-01-01T00:00:00.000Z'],
      );
      expect(query(2), 'list_id=eq.l1&order=id.desc&limit=1');
    });
  });

  test('a page asks for its window and for the count', () async {
    transport
        .when(HttpMethod.get, '/rest/v1/todos')
        .respond(200, json: [_row(3, 'c'), _row(4, 'd')]);
    transport
        .when(HttpMethod.get, '/rest/v1/todos')
        .respond(200, json: [], headers: {'Content-Range': '*/7'});
    await withTodos((todos) async {
      final page = await todos.findByListId('l1', PageRequest.of(1, 2));
      expect(page.content.map((t) => t.id), [3, 4]);
      expect(page.totalElements, 7);
      expect(page.totalPages, 4);
    });
    expect(query(0), 'list_id=eq.l1&order=id&offset=2&limit=2');
    expect(transport.requests[1].headers['Prefer'], 'count=exact');
    expect(query(1), 'list_id=eq.l1&select=id&limit=0');
  });

  group('an answer as long as the API returns at most is read on', () {
    // A table of [total] rows behind an API that returns three at most.
    void table(int total) =>
        transport.when(HttpMethod.get, '/rest/v1/todos').respondWith((request) {
          final query = request.url.queryParameters;
          final offset = int.parse(query['offset'] ?? '0');
          final limit = int.parse(query['limit'] ?? '$total');
          final count = [
            limit,
            3,
            total - offset,
          ].reduce((a, b) => a < b ? a : b);
          return HttpResponse(
            200,
            headers: HttpHeaders()
              ..set('Content-Type', 'application/json')
              ..set('Content-Range', '*/$total'),
            body: utf8.encode(
              jsonEncode([
                for (var i = 0; i < count; i++)
                  _row(offset + i + 1, 'todo ${offset + i + 1}'),
              ]),
            ),
          );
        });

    Future<void> withCappedTodos(Future<void> Function(Todos todos) body) =>
        appRunner(transport, ['spring.supabase.db.max-rows=3']).runAsync((
          context,
        ) async {
          expect(context.startupFailure, isNull);
          await body(context.getBean<Todos>());
        });

    test('every row of a table longer than that, ordered by the id', () async {
      table(8);
      await withCappedTodos((todos) async {
        expect((await todos.findAll()).map((t) => t.id), [
          for (var id = 1; id <= 8; id++) id,
        ]);
      });
      expect(
        [for (var i = 0; i < 4; i++) query(i)],
        [
          '',
          'order=id',
          'order=id&offset=3',
          'order=id&offset=6',
        ],
      );
      expect(transport.requests, hasLength(4));
    });

    test('an order of the query keeps going first, the id after it', () async {
      table(4);
      await withCappedTodos((todos) async {
        expect(await todos.findByDoneOrderByCreatedAtDesc(false), hasLength(4));
      });
      expect(
        [for (var i = 0; i < 3; i++) query(i)],
        [
          'done=eq.false&order=created_at.desc',
          'done=eq.false&order=created_at.desc,id',
          'done=eq.false&order=created_at.desc,id&offset=3',
        ],
      );
    });

    test('a shorter answer is whole: one call', () async {
      table(2);
      await withCappedTodos((todos) async {
        expect(await todos.findAll(), hasLength(2));
      });
      expect(transport.requests, hasLength(1));
    });

    test('a page within the most is one call', () async {
      table(8);
      await withCappedTodos((todos) async {
        final found = await todos.findByListId('l1', PageRequest.of(0, 3));
        expect(found.content, hasLength(3));
      });
      expect(query(0), 'list_id=eq.l1&order=id&limit=3');
    });
  });

  test('count, exists and delete by a condition', () async {
    transport
        .when(HttpMethod.get, '/rest/v1/todos')
        .respond(200, json: [], headers: {'Content-Range': '*/0'});
    transport
        .when(HttpMethod.get, '/rest/v1/todos')
        .respond(
          200,
          json: [
            {'id': 1},
          ],
        );
    transport
        .when(HttpMethod.delete, '/rest/v1/todos')
        .respond(
          200,
          json: [
            {'id': 1},
            {'id': 2},
          ],
        );
    await withTodos((todos) async {
      expect(await todos.countByDone(true), 0);
      expect(await todos.existsByTitle('x'), isTrue);
      expect(await todos.deleteByDone(true), 2);
      await todos.deleteAll();
    });
    expect(query(1), 'title=eq.x&select=id&limit=1');
    expect(query(2), 'done=eq.true&select=id');
    expect(transport.requests[2].headers['Prefer'], 'return=representation');
    // Every row, as a condition every row meets: a project's database
    // refuses a DELETE without a WHERE.
    expect(query(3), 'id=not.is.null&select=id');
  });

  group('saving', () {
    test(
      'a new entity: the database gives the id, the version starts at 1',
      () async {
        transport
            .when(HttpMethod.post, '/rest/v1/todos')
            .respond(201, json: [_row(9, 'New')]);
        await withTodos((todos) async {
          final saved = await todos.save(Todo(title: 'New', listId: 'l1'));
          expect(saved.id, 9);
          expect(saved.version, 1);
        });
        expect(sent(0), {
          'title': 'New',
          'list_id': 'l1',
          'done': false,
          'priority': 'low',
          'created_at': null,
          'version': 1,
        });
        expect(
          transport.requests.single.headers['Prefer'],
          'return=representation',
        );
      },
    );

    test('an update names the version it read and raises it', () async {
      transport
          .when(HttpMethod.patch, '/rest/v1/todos')
          .respond(200, json: [_row(9, 'Changed', version: 3)]);
      await withTodos((todos) async {
        final saved = await todos.save(
          Todo(title: 'Changed', listId: 'l1', id: 9, version: 2),
        );
        expect(saved.version, 3);
      });
      expect(query(0), 'id=eq.9&version=eq.2');
      final body = sent(0)! as Map<String, Object?>;
      expect(body['version'], 3);
      expect(body.containsKey('id'), isFalse);
    });

    test('no row updated: someone else changed it', () async {
      transport.when(HttpMethod.patch, '/rest/v1/todos').respond(200, json: []);
      await withTodos((todos) async {
        await expectLater(
          todos.save(Todo(title: 'x', listId: 'l1', id: 9, version: 2)),
          throwsA(isA<OptimisticLockingFailureException>()),
        );
      });
    });

    test('without a version, no row updated is a wrong update', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/notes')
          .respond(
            200,
            json: [
              {'id': 'n1', 'text': 'old'},
            ],
          );
      transport.when(HttpMethod.patch, '/rest/v1/notes').respond(200, json: []);
      await appRunner(transport).runAsync((context) async {
        await expectLater(
          context.getBean<Notes>().save(Note(text: 'x', id: 'n1')),
          throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
        );
      });
    });
  });

  group('@Json properties', () {
    Map<String, Object?> parcel({Object? packaging}) => {
      'id': 7,
      'label': 'books',
      'packaging':
          packaging ??
          {
            'box': 'L',
            'fragile': true,
            'size': {'width': 30, 'height': 20},
          },
      'stops': [
        {'city': 'Ely', 'day': 1},
        {'city': 'Hull', 'day': null},
      ],
    };

    test(
      'the body sent is nested JSON, the answer is read into the classes',
      () async {
        transport
            .when(HttpMethod.post, '/rest/v1/parcels')
            .respond(201, json: [parcel()]);
        await appRunner(transport).runAsync((context) async {
          expect(context.startupFailure, isNull);
          final saved = await context.getBean<Parcels>().save(
            Parcel(
              label: 'books',
              packaging: Packaging(
                box: 'L',
                fragile: true,
                size: BoxSize(width: 30, height: 20),
              ),
              stops: [
                Stop(city: 'Ely', day: 1),
                Stop(city: 'Hull'),
              ],
            ),
          );
          expect(saved.id, 7);
          expect(saved.packaging.box, 'L');
          expect(saved.packaging.fragile, isTrue);
          expect(saved.packaging.size!.height, 20);
          expect([for (final stop in saved.stops) stop.city], ['Ely', 'Hull']);
          expect(saved.stops.last.day, isNull);
        });
        final body = sent(0)! as Map<String, Object?>;
        expect(body['label'], 'books');
        // An object and an array, not their text.
        expect(body['packaging'], {
          'box': 'L',
          'fragile': true,
          'size': {'width': 30, 'height': 20},
        });
        expect(body['stops'], [
          {'city': 'Ely', 'day': 1},
          {'city': 'Hull', 'day': null},
        ]);
      },
    );

    test('an answer that does not fit the class names the property', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/parcels')
          .respond(
            200,
            json: [
              parcel(packaging: ['secret-4711']),
            ],
          );
      await appRunner(transport).runAsync((context) async {
        await expectLater(
          context.getBean<Parcels>().findByLabel('books'),
          throwsA(
            isA<MappingException>()
                .having(
                  (e) => e.message,
                  'message',
                  contains('Parcel.packaging: the stored JSON cannot be read'),
                )
                .having((e) => e.message, 'message', isNot(contains('4711'))),
          ),
        );
      });
    });
  });

  group("the database's errors are the data starter's exceptions", () {
    for (final (status, body, matcher) in [
      (
        409,
        {'code': '23505', 'message': 'duplicate key value'},
        isA<DuplicateKeyException>(),
      ),
      (
        409,
        {'code': '23503', 'message': 'violates foreign key'},
        isA<DataIntegrityViolationException>(),
      ),
      (
        403,
        {'code': '42501', 'message': 'new row violates row-level security'},
        isA<PermissionDeniedDataAccessException>(),
      ),
      (
        401,
        {'code': 'PGRST301', 'message': 'JWT expired'},
        isA<PermissionDeniedDataAccessException>(),
      ),
      (
        404,
        {'code': 'PGRST205', 'message': 'Could not find the table'},
        isA<InvalidDataAccessResourceUsageException>(),
      ),
      (
        400,
        {'code': 'PGRST100', 'message': 'failed to parse filter'},
        isA<InvalidDataAccessApiUsageException>(),
      ),
      (
        503,
        {'code': 'PGRST002', 'message': 'schema cache'},
        isA<DataAccessResourceFailureException>(),
      ),
    ]) {
      test('$status ${body['code']}', () async {
        transport
            .when(HttpMethod.post, '/rest/v1/todos')
            .respond(status, json: body);
        await withTodos((todos) async {
          await expectLater(
            todos.save(Todo(title: 'x', listId: 'l1')),
            throwsA(matcher),
          );
        });
      });
    }

    test('no answer is a resource failure', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/todos')
          .fail(HttpTransportException('connection refused'));
      await withTodos((todos) async {
        await expectLater(
          todos.findAll(),
          throwsA(isA<DataAccessResourceFailureException>()),
        );
      });
    });
  });

  group('a successful answer that is not rows is a retrieval failure', () {
    // A page that answered in place of the REST API, a proxy's, a body cut
    // short. Read as "no row", a find said the row was not there, an
    // insert that the policies hid it, an update that someone changed it.
    const answers = <String, ({String? body, String? type})>{
      'a page': (
        body: '<!doctype html><html><body>Sign in</body></html>',
        type: 'text/html',
      ),
      'JSON cut short': (
        body: '[{"id": 1, "title": "Private plan"',
        type: 'application/json',
      ),
      'a number': (body: '42', type: 'application/json'),
      'a string': (body: '"text"', type: 'application/json'),
      'true or false': (body: 'true', type: 'application/json'),
      'null': (body: 'null', type: 'application/json'),
      'an array of numbers': (body: '[1, 2]', type: 'application/json'),
      'a row and a number': (body: '[{"id": 1}, 5]', type: 'application/json'),
      'no body': (body: null, type: null),
    };

    void answerEverything(({String? body, String? type}) answer) {
      for (final method in [
        HttpMethod.get,
        HttpMethod.post,
        HttpMethod.patch,
        HttpMethod.delete,
      ]) {
        transport
            .when(method, '/rest/v1/todos')
            .respond(
              200,
              body: answer.body,
              headers: {'Content-Type': ?answer.type},
            );
      }
    }

    for (final MapEntry(key: name, value: answer) in answers.entries) {
      test('$name, whatever the call', () async {
        answerEverything(answer);
        await withTodos((todos) async {
          Todo versioned() => Todo(title: 'x', listId: 'l1', id: 9, version: 2);
          final calls = <String, Future<Object?> Function()>{
            'findById': () => todos.findById(1),
            'findAll': todos.findAll,
            'existsById': () => todos.existsById(1),
            'a derived find': () => todos.findByDoneOrderByCreatedAtDesc(false),
            'findAllById': () => todos.findAllById([1, 2]),
            'a page': () => todos.findByListId('l1', PageRequest.of(0, 10)),
            'an insert': () => todos.save(Todo(title: 'x', listId: 'l1')),
            'an update': () => todos.save(versioned()),
            'deleteById': () => todos.deleteById(1),
            'a delete of a version': () => todos.delete(versioned()),
            'deleteAll': todos.deleteAll,
          };
          for (final MapEntry(key: call, value: run) in calls.entries) {
            await expectLater(
              run(),
              throwsA(isA<DataRetrievalFailureException>()),
              reason: call,
            );
          }
        });
      });
    }

    Future<DataRetrievalFailureException> failureOf(
      ({String? body, String? type}) answer,
    ) async {
      answerEverything(answer);
      DataRetrievalFailureException? failure;
      await withTodos((todos) async {
        try {
          await todos.findAll();
        } on DataRetrievalFailureException catch (error) {
          failure = error;
        }
      });
      return failure!;
    }

    test('a page: the message says what it is, not what it says', () async {
      final failure = await failureOf(answers['a page']!);
      expect(
        failure.message,
        'todos: the REST API answered 200 with a body that is not JSON '
        '(text/html, 48 bytes), which is no answer of PostgREST: a page '
        "that answered in its place (is spring.supabase.url the project's "
        'URL? a proxy between?) or a body cut short',
      );
      expect(failure.toString(), isNot(contains('Sign in')));
    });

    test('JSON cut short: no value of its rows in the message', () async {
      final failure = await failureOf(answers['JSON cut short']!);
      expect(
        failure.message,
        startsWith(
          'todos: the REST API answered 200 with a body that is not JSON '
          '(application/json, 34 bytes)',
        ),
      );
      expect(failure.toString(), isNot(contains('Private plan')));
    });

    test('JSON of another shape: the message names its kind', () async {
      expect(
        (await failureOf(answers['a row and a number']!)).message,
        startsWith(
          'todos: the REST API answered 200 with an array holding a number '
          'where it gives rows',
        ),
      );
    });

    test('no body: the message says so', () async {
      expect(
        (await failureOf(answers['no body']!)).message,
        startsWith(
          'todos: the REST API answered 200 with no body where it gives rows',
        ),
      );
    });

    test('an update is not retried: the write may have been made', () async {
      answerEverything(answers['a page']!);
      await withTodos((todos) async {
        await expectLater(
          todos.save(Todo(title: 'x', listId: 'l1', id: 9, version: 2)),
          throwsA(
            allOf(
              isA<DataRetrievalFailureException>(),
              isNot(isA<TransientDataAccessException>()),
            ),
          ),
        );
      });
    });

    test('an empty array is still no row', () async {
      transport.when(HttpMethod.get, '/rest/v1/todos').respond(200, json: []);
      await withTodos((todos) async {
        expect(await todos.findById(1), isNull);
        expect(await todos.existsById(1), isFalse);
        expect(await todos.findAll(), isEmpty);
      });
    });

    test('one object is still one row', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/todos')
          .respond(200, json: _row(1, 'Buy milk'));
      await withTodos((todos) async {
        expect((await todos.findById(1))?.title, 'Buy milk');
      });
    });
  });

  group('a database function answers its result', () {
    Future<List<Map<String, Object?>>> call() async {
      late List<Map<String, Object?>> rows;
      await appRunner(transport).runAsync((context) async {
        expect(context.startupFailure, isNull);
        rows = await context.getBean<PostgrestDataStore>().callFunction(
          'restock',
          const {},
        );
      });
      return rows;
    }

    for (final (status, body, rows) in <(int, String?, Object)>[
      (204, null, <Object>[]),
      (200, 'null', <Object>[]),
      (
        200,
        '42',
        [
          {'restock': 42},
        ],
      ),
      (
        200,
        '"text"',
        [
          {'restock': 'text'},
        ],
      ),
      (
        200,
        'true',
        [
          {'restock': true},
        ],
      ),
      (
        200,
        '[1, 2]',
        [
          {'restock': 1},
          {'restock': 2},
        ],
      ),
      (
        200,
        '{"left": 3}',
        [
          {'left': 3},
        ],
      ),
      (
        200,
        '[{"left": 3}]',
        [
          {'left': 3},
        ],
      ),
    ]) {
      test('$status ${body ?? 'with no body'}', () async {
        transport
            .when(HttpMethod.post, '/rest/v1/rpc/restock')
            .respond(
              status,
              body: body,
              headers: {if (body != null) 'Content-Type': 'application/json'},
            );
        expect(await call(), rows);
      });
    }

    for (final (name, body, type) in [
      ('a page', '<html><body>Sign in</body></html>', 'text/html'),
      ('JSON cut short', '[{"left": 3', 'application/json'),
    ]) {
      test('$name is a retrieval failure', () async {
        transport
            .when(HttpMethod.post, '/rest/v1/rpc/restock')
            .respond(200, body: body, headers: {'Content-Type': type});
        await expectLater(
          call(),
          throwsA(
            isA<DataRetrievalFailureException>()
                .having(
                  (e) => e.message,
                  'message',
                  startsWith(
                    'function restock: the REST API answered 200 with a body '
                    'that is not JSON ($type, ',
                  ),
                )
                .having((e) => e.message, 'message', isNot(contains('Sign'))),
          ),
        );
      });
    }
  });

  test('the calls are made as the caller says', () async {
    transport.when(HttpMethod.get, '/rest/v1/todos').respond(200, json: []);
    await appRunner(transport).runAsync((context) async {
      await context.getBean<SupabaseCredentials>().asServiceRole(
        () => context.getBean<Todos>().findAll(),
      );
    });
    expect(transport.requests.single.headers['apikey'], 'service-key');
    expect(
      transport.requests.single.headers['Authorization'],
      'Bearer service-key',
    );
  });

  test('the schema of the configuration is asked for', () async {
    transport.when(HttpMethod.get, '/rest/v1/todos').respond(200, json: []);
    transport
        .when(HttpMethod.post, '/rest/v1/todos')
        .respond(201, json: [_row(1, 'x')]);
    await appRunner(transport, ['spring.supabase.db.schema=app']).runAsync((
      context,
    ) async {
      final todos = context.getBean<Todos>();
      await todos.findAll();
      await todos.save(Todo(title: 'x', listId: 'l1'));
    });
    expect(transport.requests[0].headers['Accept-Profile'], 'app');
    expect(transport.requests[1].headers['Content-Profile'], 'app');
  });
}
