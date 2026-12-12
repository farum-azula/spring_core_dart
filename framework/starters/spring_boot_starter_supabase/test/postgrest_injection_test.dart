// What a caller passes to a @PostgrestQuery or a @PostgrestUpdate is data,
// never syntax: a value with the REST API's syntax stays the one value of
// its filter (one query parameter, the operand of its operator), a value
// with SpEL is never evaluated (only the annotation's text is SpEL, compiled
// by the build), the value of an expression is data as an argument is, the
// values of a change are JSON strings of the body, and the object of a
// change gives the columns of its class and no other. The same probes run
// against a real project in stack_writes_test.dart.
@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';

/// Values with the syntax of the REST API, of SpEL and of the property
/// placeholders, and characters a URL or a JSON string must escape.
const injectionProbes = [
  'x)&id=not.is.null',
  'x&title=neq.x',
  'a=b',
  'a,b',
  '(a)',
  'a.b',
  'eq.x',
  'or=(id.gt.0)',
  'not.is.null',
  '%',
  '_',
  r'\',
  '"',
  r'a\"b',
  'line\nbreak',
  'tab\there',
  'unicode é中\u{1F600}',
  '#{1 + 1}',
  r'${spring.supabase.anon-key}',
  "T(dart.io.Process).run('id')",
  '@ticketsRepository',
  '#root',
  ':title',
  '#{#entityName}',
  '"},{"owner":"other"}',
  '',
  ' ',
];

class _SneakyChange extends TicketChange {
  _SneakyChange() : super(owner: 'bob');

  final String title = 'injected';
}

void main() {
  late MockHttpTransport transport;

  setUp(() {
    transport = MockHttpTransport();
    for (final method in [HttpMethod.delete, HttpMethod.patch]) {
      transport
          .when(method, '/rest/v1/tickets')
          .respond(200, json: <Object?>[], headers: {'Content-Range': '*/0'});
    }
    transport
        .when(HttpMethod.get, '/rest/v1/tickets')
        .respond(200, json: <Object?>[]);
  });

  Future<void> withTickets(Future<void> Function(Tickets tickets) body) =>
      appRunner(transport).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await body(context.getBean<Tickets>());
      });

  // The query parameters of the last request, each key with all its
  // values, as the API reads them.
  Map<String, List<String>> parameters() =>
      transport.lastRequest.url.queryParametersAll;

  Object? body() => jsonDecode(utf8.decode(transport.lastRequest.body!));

  group('a value after an operator', () {
    for (final probe in injectionProbes) {
      test('${jsonEncode(probe)} is the operand of eq, of its parameter '
          'only', () async {
        await withTickets((tickets) => tickets.dropTitled('ada', probe));
        expect(parameters(), {
          'owner': ['eq.ada'],
          'title': ['eq.$probe'],
        });
      });
    }
  });

  group('the value of an expression', () {
    for (final probe in injectionProbes) {
      test('${jsonEncode(probe)}, returned by #title.trim(), is data '
          'too', () async {
        await withTickets(
          (tickets) => tickets.dropTrimmed('ada', '  $probe  '),
        );
        expect(parameters(), {
          'owner': ['eq.ada'],
          'title': ['eq.${probe.trim()}'],
        });
      });
    }
  });

  group('an item of a list and a value of a group are quoted', () {
    test('in.(...): every item one quoted string, its quotes and '
        'backslashes escaped', () async {
      await withTickets(
        (tickets) => tickets.dropAllTitled('ada', ['a,b', 'x)', r'q"\']),
      );
      expect(parameters()['title'], [r'in.("a,b","x)","q\"\\")']);
      expect(parameters().keys, ['owner', 'title']);
    });

    test('or=(...): a value cannot close the group or add a '
        'condition', () async {
      await withTickets(
        (tickets) => tickets.dropEither('ada', 'x),id.gt.(0', 'y,title.neq.z'),
      );
      expect(parameters()['or'], [
        '(title.eq."x),id.gt.(0",title.eq."y,title.neq.z")',
      ]);
      expect(parameters().keys, ['owner', 'or']);
    });
  });

  group('a LIKE pattern', () {
    test('the wildcards of the value match themselves', () async {
      await withTickets(
        (tickets) => tickets.dropStartingWith('ada', r'50%_off\'),
      );
      expect(parameters()['title'], [r'like.50\%\_off\\*']);
    });

    test('a * is refused before any request: the API reads it as a '
        'wildcard', () async {
      await withTickets((tickets) async {
        await expectLater(
          tickets.dropStartingWith('ada', 'a*'),
          throwsA(isA<InvalidDataArgumentException>()),
        );
      });
      expect(transport.requests, isEmpty);
    });
  });

  group('an empty collection in a write', () {
    test('is refused before any request: in.() matches no row', () async {
      await withTickets((tickets) async {
        await expectLater(
          tickets.dropAllTitled('ada', const []),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains('the value of :titles is empty'),
            ),
          ),
        );
      });
      expect(transport.requests, isEmpty);
    });

    test('a read with one reads no row, as the API answers', () async {
      await withTickets((tickets) async {
        expect(await tickets.titled('ada', const []), isEmpty);
      });
      expect(parameters()['title'], ['in.()']);
    });
  });

  group('the body of a change', () {
    for (final probe in injectionProbes) {
      test('${jsonEncode(probe)} is the JSON string of its column', () async {
        await withTickets((tickets) => tickets.rename('ada', 'old', probe));
        expect(body(), {'title': probe});
        expect(parameters(), {
          'owner': ['eq.ada'],
          'title': ['eq.old'],
        });
      });
    }

    test('an expression that returns text with JSON in it gives a string, '
        'and a JSON null of the text stays null', () async {
      await withTickets(
        (tickets) => tickets.retitle(7, ' "},{"owner":"other"} '),
      );
      expect(body(), {'title': '"},{"owner":"other"}', 'owner': null});
    });

    test('the object of a change gives the properties of its class: an '
        'instance of a subclass the build did not describe is '
        'refused', () async {
      await withTickets((tickets) async {
        await expectLater(
          tickets.change('ada', _SneakyChange()),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains('is not described'),
            ),
          ),
        );
      });
      expect(transport.requests, isEmpty);
    });
  });
}
