// Aggregates over the REST API: the children of a @MappedCollection come
// embedded in their root, a derived find that returns a DTO asks only for
// what the DTO takes, and @PostgrestQuery reads with the API's own query
// string.
@Tags(['supabase'])
library;

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';

Map<String, Object?> _instrument(
  int section,
  int position,
  String name,
  String family,
) => {
  'section_id': section,
  'position': position,
  'name': name,
  'family': family,
};

void main() {
  late MockHttpTransport transport;

  setUp(() => transport = MockHttpTransport());

  Future<void> withSections(Future<void> Function(Sections sections) body) =>
      appRunner(transport).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await body(context.getBean<Sections>());
      });

  String query(int request) =>
      Uri.decodeFull(transport.requests[request].url.query);

  group('a read embeds the children', () {
    test('by the foreign key of their table, in the order of their '
        'position', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {
                'id': 1,
                'name': 'Strings',
                'instruments': [
                  _instrument(1, 1, 'Viola', 'bowed'),
                  _instrument(1, 0, 'Violin', 'bowed'),
                ],
              },
            ],
          );
      await withSections((sections) async {
        final strings = await sections.findById(1);
        expect(strings?.name, 'Strings');
        expect(strings?.instruments.map((i) => i.name), ['Violin', 'Viola']);
        expect(strings?.instruments.first.family, 'bowed');
      });
      expect(
        query(0),
        'id=eq.1&select=*,instruments:instruments!section_id(*)'
        '&instruments.order=position.asc&limit=1',
      );
    });

    test('a root without children has an empty list', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {'id': 3, 'name': 'Percussion', 'instruments': <Object?>[]},
            ],
          );
      await withSections((sections) async {
        final found = await sections.findByNameStartingWithOrderByName('P');
        expect(found.single.instruments, isEmpty);
      });
      expect(
        query(0),
        'name=match.^P&select=*,instruments:instruments!section_id(*)'
        '&instruments.order=position.asc&order=name.asc',
      );
    });
  });

  group('a derived find that returns a DTO asks for what it takes', () {
    setUp(() {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {
                'name': 'Strings',
                'instruments': [
                  {'name': 'Violin'},
                  {'name': 'Viola'},
                ],
              },
            ],
          );
    });

    test('its columns and the columns of its children', () async {
      await withSections((sections) async {
        final cards = await sections.findAllByOrderByName();
        expect(cards.single.name, 'Strings');
        expect(cards.single.instruments.map((i) => i.name), [
          'Violin',
          'Viola',
        ]);
      });
      expect(
        query(0),
        'select=name,instruments:instruments!section_id(name)'
        '&instruments.order=position.asc&order=name.asc',
      );
    });

    test('one of them, the first in the order of the id', () async {
      await withSections((sections) async {
        final card = await sections.findFirstByName('Strings');
        expect(card?.instruments, hasLength(2));
      });
      expect(
        query(0),
        'name=eq.Strings&select=name,instruments:instruments!section_id(name)'
        '&instruments.order=position.asc&order=id&limit=1',
      );
    });

    test('a page of them, with the count of every match', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(200, json: [], headers: {'Content-Range': '*/4'});
      await withSections((sections) async {
        final page = await sections.findByNameNot(
          'Winds',
          PageRequest.of(0, 1),
        );
        expect(page.content.single.name, 'Strings');
        expect(page.totalElements, 4);
      });
      expect(
        query(0),
        'name=neq.Winds&select=name,instruments:instruments!section_id(name)'
        '&instruments.order=position.asc&order=id&limit=1',
      );
      expect(query(1), 'name=neq.Winds&select=id&limit=0');
    });
  });

  group('@PostgrestQuery', () {
    test('a collection is a list of quoted values', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {
                'id': 1,
                'name': 'Strings',
                'instruments': [
                  _instrument(1, 1, 'Viola', 'bowed'),
                  _instrument(1, 0, 'Violin', 'bowed'),
                ],
              },
            ],
          );
      await withSections((sections) async {
        final found = await sections.named(['Strings', 'a,b)"c']);
        expect(found.single.instruments.map((i) => i.name), [
          'Violin',
          'Viola',
        ]);
      });
      final parameters = transport.requests.single.url.queryParameters;
      expect(parameters['name'], r'in.("Strings","a,b)\"c")');
      expect(parameters['select'], '*,instruments:instruments!section_id(*)');
      expect(parameters['order'], 'name.asc');
    });

    test('embedded rows become a list of a class of the application', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {
                'name': 'Strings',
                'instruments': [
                  {'name': 'Violin'},
                ],
              },
              {'name': 'Winds', 'instruments': <Object?>[]},
            ],
          );
      await withSections((sections) async {
        final cards = await sections.withFamily('bowed');
        expect(cards.map((c) => c.name), ['Strings', 'Winds']);
        expect(cards.first.instruments.single.name, 'Violin');
        expect(cards.last.instruments, isEmpty);
      });
      expect(
        query(0),
        'select=name,instruments:instruments!section_id(name)'
        '&instruments.family=eq.bowed&instruments.order=position.asc'
        '&order=name.asc',
      );
    });

    test('one column is a simple value', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {'name': 'Winds'},
            ],
          );
      await withSections((sections) async {
        expect(await sections.nameOf(2), 'Winds');
      });
      expect(query(0), 'select=name&id=eq.2');
    });

    test('children the text does not embed are read for all the roots at '
        'once', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {'id': 2, 'name': 'Winds'},
              {'id': 3, 'name': 'Percussion'},
            ],
          );
      transport
          .when(HttpMethod.get, '/rest/v1/instruments')
          .respond(
            200,
            json: [
              _instrument(2, 0, 'Flute', 'woodwind'),
              _instrument(2, 1, 'Horn', 'brass'),
            ],
          );
      await withSections((sections) async {
        final found = await sections.after(1);
        expect(found.map((s) => s.name), ['Winds', 'Percussion']);
        expect(found.first.instruments.map((i) => i.name), ['Flute', 'Horn']);
        expect(found.last.instruments, isEmpty);
      });
      expect(query(0), 'id=gt.1&order=id.asc');
      expect(query(1), 'section_id=in.(2,3)&order=position.asc');
    });

    test('the values of expressions are bound where they stand', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/sections')
          .respond(
            200,
            json: [
              {'id': 2, 'name': 'Winds', 'instruments': <Object?>[]},
            ],
          );
      await withSections((sections) async {
        final found = await sections.trimmed('  Winds ', 2);
        expect(found.single.name, 'Winds');
      });
      final parameters = transport.requests.single.url.queryParameters;
      expect(parameters['name'], 'eq.Winds');
      expect(parameters['id'], 'gt.1');
    });

    test('a null compared with eq is refused before any request', () async {
      await withSections((sections) async {
        await expectLater(
          sections.streamNamed(null).toList(),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains('is.:name'),
            ),
          ),
        );
      });
      expect(transport.requests, isEmpty);
    });
  });
}
