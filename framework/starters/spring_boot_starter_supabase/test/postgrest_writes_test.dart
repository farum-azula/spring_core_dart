// What @PostgrestQuery does beyond a read, as Spring Data MongoDB's
// @Query(delete = true, count = true, exists = true) and @Update: a DELETE
// or a PATCH of the rows its filters match, a count and a test of
// existence, the bound of a write (maxAffected), and the window of a
// Pageable in a read. Each request is checked whole: the method, the query,
// the Prefer header and the body; each result type is read from the
// answer.
// ignore_for_file: no_adjacent_strings_in_list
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
  String? owner = 'ada',
  Map<String, Object?>? packaging,
}) => {
  'id': id,
  'title': title,
  'owner': owner,
  'priority': 'low',
  'due_at': null,
  'packaging': packaging,
};

void main() {
  late MockHttpTransport transport;

  setUp(() => transport = MockHttpTransport());

  Future<void> withTickets(
    Future<void> Function(Tickets tickets) body,
  ) => appRunner(transport).runAsync((context) async {
    expect(context.startupFailure, isNull);
    await body(context.getBean<Tickets>());
  });

  HttpRequest request(int index) => transport.requests[index];

  String query(int index) => request(index).url.query;

  String? prefer(int index) => request(index).headers['Prefer'];

  Object? body(int index) => switch (request(index).body) {
    final bytes? => jsonDecode(utf8.decode(bytes)),
    null => null,
  };

  void answer(
    HttpMethod method, {
    Object? json = const <Object?>[],
    int status = 200,
    String? total,
  }) => transport
      .when(method, '/rest/v1/tickets')
      .respond(
        status,
        json: json,
        headers: {'Content-Range': ?total},
      );

  group('delete: true', () {
    test('Future<void>: a DELETE with the filters, return=minimal, no '
        'body', () async {
      answer(HttpMethod.delete, status: 204, json: null);
      await withTickets((tickets) => tickets.dropOf('ada'));
      expect(request(0).method, HttpMethod.delete);
      expect(request(0).url.path, '/rest/v1/tickets');
      expect(query(0), 'owner=eq.ada');
      expect(prefer(0), 'return=minimal');
      expect(request(0).body, isNull);
    });

    test('Future<int>: the rows deleted, from Content-Range of '
        'count=exact', () async {
      answer(HttpMethod.delete, status: 204, json: null, total: '*/2');
      await withTickets((tickets) async {
        expect(await tickets.dropTitled('ada', 'old'), 2);
      });
      expect(query(0), 'owner=eq.ada&title=eq.old');
      expect(prefer(0), 'return=minimal, count=exact');
    });

    test('Future<List<T>>: the rows deleted, return=representation; '
        'maxAffected asks for strict handling', () async {
      answer(HttpMethod.delete, json: [_row(4, 'gone')]);
      await withTickets((tickets) async {
        final deleted = await tickets.dropOne('ada');
        expect(deleted.single.id, 4);
        expect(deleted.single.title, 'gone');
      });
      expect(
        prefer(0),
        'return=representation, handling=strict, max-affected=1',
      );
    });

    test('more rows than maxAffected: PGRST124 is an incorrect update, and '
        'nothing is deleted', () async {
      answer(
        HttpMethod.delete,
        status: 400,
        json: {
          'code': 'PGRST124',
          'message': 'Query result exceeds max-affected preference constraint',
          'details': 'The query affects 3 rows',
        },
      );
      await withTickets((tickets) async {
        await expectLater(
          tickets.dropOne('ada'),
          throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
        );
      });
    });
  });

  group('count: true and exists: true', () {
    test(
      'a count reads no row: count=exact, the id selected, limit=0',
      () async {
        answer(HttpMethod.get, total: '*/5');
        await withTickets((tickets) async {
          expect(await tickets.countOf('ada'), 5);
        });
        expect(request(0).method, HttpMethod.get);
        expect(query(0), 'owner=eq.ada&select=id&limit=0');
        expect(prefer(0), 'count=exact');
      },
    );

    test('a test of existence reads one id', () async {
      answer(HttpMethod.get);
      answer(
        HttpMethod.get,
        json: [
          {'id': 1},
        ],
      );
      await withTickets((tickets) async {
        expect(await tickets.hasAny('bob'), isFalse);
        expect(await tickets.hasAny('ada'), isTrue);
      });
      expect(query(0), 'owner=eq.bob&select=id&limit=1');
      expect(query(1), 'owner=eq.ada&select=id&limit=1');
      expect(prefer(0), isNull);
    });
  });

  group('@PostgrestUpdate', () {
    test('Future<void>: a PATCH of the columns, return=minimal; a null '
        'argument is NULL', () async {
      answer(HttpMethod.patch, status: 204, json: null);
      answer(HttpMethod.patch, status: 204, json: null);
      await withTickets((tickets) async {
        await tickets.assign(7, 'ada');
        await tickets.assign(7, null);
      });
      expect(request(0).method, HttpMethod.patch);
      expect(query(0), 'id=eq.7');
      expect(prefer(0), 'return=minimal');
      expect(body(0), {'owner': 'ada'});
      expect(body(1), {'owner': null});
    });

    test('Future<int>: the rows changed; an enum and a date written as '
        'save writes them, the bound strict', () async {
      answer(HttpMethod.patch, status: 204, json: null, total: '*/3');
      await withTickets((tickets) async {
        expect(
          await tickets.reschedule(
            'ada',
            Priority.high,
            DateTime.utc(2026, 12, 24),
          ),
          3,
        );
      });
      expect(query(0), 'owner=eq.ada');
      expect(
        prefer(0),
        'return=minimal, count=exact, handling=strict, max-affected=20',
      );
      expect(body(0), {
        'priority': 'high',
        'due_at': '2026-12-24T00:00:00.000Z',
      });
    });

    test('Future<List<T>>: the rows changed; a @Json column written as JSON, '
        'read back into its class', () async {
      final packaging = {
        'box': 'small',
        'fragile': true,
        'size': {'width': 2, 'height': 3},
      };
      answer(HttpMethod.patch, json: [_row(7, 'lamp', packaging: packaging)]);
      await withTickets((tickets) async {
        final changed = await tickets.repack(
          7,
          Packaging(
            box: 'small',
            fragile: true,
            size: BoxSize(width: 2, height: 3),
          ),
        );
        expect(changed.single.packaging!.size!.height, 3);
      });
      expect(prefer(0), 'return=representation');
      expect(body(0), {'packaging': packaging});
    });

    test('a DTO: select in the text reads the rows changed into it; an '
        'expression and a JSON null are values', () async {
      answer(
        HttpMethod.patch,
        json: [
          {'title': 'Lamp'},
        ],
      );
      await withTickets((tickets) async {
        final titles = await tickets.retitle(7, '  Lamp  ');
        expect(titles.single.title, 'Lamp');
      });
      expect(query(0), 'id=eq.7&select=title');
      expect(prefer(0), 'return=representation');
      expect(body(0), {'title': 'Lamp', 'owner': null});
    });

    test('a whole object: its properties are the columns, a null is '
        'NULL', () async {
      answer(HttpMethod.patch, status: 204, json: null);
      await withTickets(
        (tickets) =>
            tickets.change('ada', TicketChange(priority: Priority.high)),
      );
      expect(query(0), 'owner=eq.ada');
      expect(body(0), {'owner': null, 'priority': 'high'});
    });

    test('@JsonInclude(nonNull) on its class leaves a null out, a @Json '
        'property is JSON', () async {
      answer(HttpMethod.patch, json: [_row(7, 'Desk')]);
      answer(HttpMethod.patch, json: [_row(7, 'Desk')]);
      await withTickets((tickets) async {
        await tickets.edit(7, TicketEdit(title: 'Desk'));
        await tickets.edit(7, TicketEdit(packaging: Packaging(box: 'flat')));
      });
      expect(body(0), {'title': 'Desk'});
      expect(body(1), {
        'packaging': {'box': 'flat', 'fragile': false, 'size': null},
      });
    });

    test('an object that leaves every column out changes nothing: refused '
        'before any request', () async {
      await withTickets((tickets) async {
        await expectLater(
          tickets.edit(7, TicketEdit()),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains('the change sets no column'),
            ),
          ),
        );
      });
      expect(transport.requests, isEmpty);
    });
  });

  group('a Pageable in a read', () {
    test('a Page: the window of the Pageable, its order by the id when it '
        'has none, the total counted on the same filters', () async {
      answer(HttpMethod.get, json: [_row(3, 'c'), _row(4, 'd')]);
      answer(HttpMethod.get, total: '*/7');
      await withTickets((tickets) async {
        final page = await tickets.pageOf('ada', PageRequest.of(1, 2));
        expect(page.content.map((t) => t.id), [3, 4]);
        expect(page.totalElements, 7);
        expect(page.totalPages, 4);
      });
      expect(query(0), 'owner=eq.ada&order=id&offset=2&limit=2');
      expect(prefer(0), isNull);
      expect(query(1), 'owner=eq.ada&limit=0');
      expect(prefer(1), 'count=exact');
    });

    test("a Page in the Pageable's order, by the columns of the "
        'properties', () async {
      answer(HttpMethod.get, json: [_row(3, 'c')]);
      answer(HttpMethod.get, total: '*/1');
      await withTickets(
        (tickets) => tickets.pageOf(
          'ada',
          PageRequest.of(0, 2, Sort.by(['dueAt']).descending()),
        ),
      );
      expect(query(0), startsWith('owner=eq.ada&order=due_at.desc'));
      expect(query(0), endsWith('&limit=2'));
    });

    test('an unpaged Page: every row, no count', () async {
      answer(HttpMethod.get, json: [_row(3, 'c'), _row(4, 'd')]);
      await withTickets((tickets) async {
        final page = await tickets.pageOf('ada', const Pageable.unpaged());
        expect(page.totalElements, 2);
      });
      expect(transport.requests, hasLength(1));
      expect(query(0), 'owner=eq.ada');
    });

    test('a Slice reads one row more to tell whether another '
        'follows', () async {
      answer(
        HttpMethod.get,
        json: [
          {'title': 'a'},
          {'title': 'b'},
          {'title': 'c'},
        ],
      );
      await withTickets((tickets) async {
        final slice = await tickets.titlesOf('ada', PageRequest.of(0, 2));
        expect(slice.content.map((t) => t.title), ['a', 'b']);
        expect(slice.hasNext, isTrue);
      });
      expect(query(0), 'select=title&owner=eq.ada&order=id&limit=3');
    });
  });

  group('the store checks what the build checks, when the repository is '
      'created', () {
    late PostgrestDataStore store;
    late PersistentEntity<Object> tickets;
    late PersistentEntity<Object> todos;
    late PersistentEntity<Object> sections;

    Future<void> withStore(Future<void> Function() body) =>
        appRunner(transport).runAsync((context) async {
          expect(context.startupFailure, isNull);
          store = context.getBean<PostgrestDataStore>();
          final mapping = context.getBean<RelationalMappingContext>();
          tickets = mapping.getRequiredPersistentEntity<Ticket>();
          todos = mapping.getRequiredPersistentEntity<Todo>();
          sections = mapping.getRequiredPersistentEntity<Section>();
          await body();
        });

    StoreQueryMethod method(
      PostgrestQuery query, {
      List<String> parameters = const [],
      List<Object> parts = const [],
      QueryShape shape = QueryShape.list,
      TypeInfo<Object?>? element,
      String? pageable,
    }) => StoreQueryMethod(
      'm',
      query,
      store: 'supabase',
      annotationName: 'PostgrestQuery',
      parameters: parameters,
      parts: parts,
      shape: shape,
      element: element,
      pageable: pageable,
    );

    test('a write without a filter or with a window, flags together, a '
        'bound on a read, a window beside a Pageable', () async {
      await withStore(() async {
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(const PostgrestQuery('order=id.asc&limit=5', delete: true)),
            tickets,
          ),
          [
            'Tickets.m: @PostgrestQuery: delete needs a filter, and the text '
                'has none: it would delete every row of the table. Write the '
                'filter of the rows to delete (id=eq.:id)',
            'Tickets.m: @PostgrestQuery: a write takes no order, limit or '
                'offset (it has order, limit): the REST API leaves them out '
                'of a DELETE or a PATCH and would delete every row the '
                'filters match. Narrow the filters, or bound the write with '
                'maxAffected: n, which fails and changes nothing when more '
                'rows match',
          ],
        );
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(
              const PostgrestQuery('id=eq.1', count: true, exists: true),
              shape: QueryShape.single,
              element: const ClassType<int>(),
            ),
            tickets,
          ),
          contains(startsWith('Tickets.m: count and exists on one method')),
        );
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(
              const PostgrestQuery('id=eq.1', maxAffected: 3),
              element: const ClassType<Ticket>(),
            ),
            tickets,
          ),
          [
            'Tickets.m: @PostgrestQuery: maxAffected bounds a write (delete: '
                'true, or a @PostgrestUpdate), and this method reads: remove '
                'it',
          ],
        );
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(
              const PostgrestQuery('owner=eq.:owner&limit=5'),
              parameters: const ['owner', 'page'],
              shape: QueryShape.page,
              element: const ClassType<Ticket>(),
              pageable: 'page',
            ),
            tickets,
          ),
          [
            'Tickets.m: @PostgrestQuery has limit beside the Pageable '
                "parameter 'page', which gives the order and the window: "
                'remove limit from the text, or the Pageable',
          ],
        );
      });
    });

    test('a change of a @Version entity, of a column the entity lacks, a '
        'delete of an aggregate', () async {
      await withStore(() async {
        expect(
          store.storeQueryProblems(
            'Todos.m',
            method(
              const PostgrestQuery('id=eq.:id'),
              parameters: const ['id'],
              parts: const [PostgrestUpdate('{"done": true}')],
            ),
            todos,
          ),
          [
            startsWith(
              'Todos.m: @PostgrestUpdate changes Todo, which has @Version '
              '(version)',
            ),
          ],
        );
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(
              const PostgrestQuery('id=eq.:id'),
              parameters: const ['id'],
              parts: const [PostgrestUpdate('{"titel": "x"}')],
            ),
            tickets,
          ),
          [
            'Tickets.m: @PostgrestUpdate sets the column titel, which Ticket '
                'has no property for (its columns: id, title, owner, '
                'priority, due_at, packaging)',
          ],
        );
        expect(
          store.storeQueryProblems(
            'Sections.m',
            method(
              const PostgrestQuery('id=eq.:id', delete: true),
              parameters: const ['id'],
            ),
            sections,
          ),
          [
            startsWith(
              'Sections.m: @PostgrestQuery: Section has a @MappedCollection',
            ),
          ],
        );
      });
    });

    test('the parameters of both texts: one the update uses is not left '
        'out, a :name of neither is refused', () async {
      await withStore(() async {
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(
              const PostgrestQuery('id=eq.:id'),
              parameters: const ['id', 'owner'],
              parts: const [PostgrestUpdate('{"owner": :owner}')],
            ),
            tickets,
          ),
          isEmpty,
        );
        expect(
          store.storeQueryProblems(
            'Tickets.m',
            method(
              const PostgrestQuery('id=eq.:id'),
              parameters: const ['id', 'owner'],
              parts: const [PostgrestUpdate('{"owner": :ownr}')],
            ),
            tickets,
          ),
          [
            "Tickets.m: @PostgrestQuery leaves out the parameter 'owner': "
                'write :owner where its value goes, or remove the parameter',
            'Tickets.m: @PostgrestUpdate names :ownr, which is no parameter '
                'of the method (its parameters: id, owner)',
          ],
        );
      });
    });
  });
}
