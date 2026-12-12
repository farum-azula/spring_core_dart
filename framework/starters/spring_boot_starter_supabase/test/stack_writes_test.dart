@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, the writes of the store's own query: @PostgrestQuery with
// delete, count and exists, @PostgrestUpdate with values, expressions, a
// whole object and a @Json column, maxAffected, and a Pageable, through
// the gateway as a signed-in user with row-level security. What a caller
// passes is data: values with the REST API's syntax delete and change the
// one row whose column holds that text, and every other row survives.
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'postgrest_injection_test.dart' show injectionProbes;
import 'stack_support.dart';

void main() {
  group('writes of @PostgrestQuery and @PostgrestUpdate', skip: Stack.skip, () {
    late StackApp ada;
    late StackApp bob;

    setUpAll(() async {
      Stack.require();
      ada = await StackApp.start();
      bob = await StackApp.start();
      await ada.signInAsNewUser();
      await bob.signInAsNewUser();
    });

    tearDownAll(() async {
      for (final app in [ada, bob]) {
        await app.credentials.asServiceRole(
          () => app.rest(
            HttpMethod.delete,
            '/tickets',
            query: {'user_id': 'eq.${app.userId}'},
          ),
        );
        await app.close();
      }
    });

    // Saves tickets of a new owner with [titles] as [app]'s user; the
    // owner's name.
    Future<String> ticketsOf(StackApp app, List<String> titles) async {
      final owner = Stack.unique('owner');
      await app.tickets.saveAll([
        for (final title in titles) Ticket(title: title, owner: owner),
      ]);
      return owner;
    }

    Future<List<String>> titlesOf(StackApp app, String owner) async => [
      for (final ticket in await app.tickets.ownedBy(owner)) ticket.title,
    ];

    group('delete: true', () {
      test('Future<int>: the rows deleted, the others kept', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['a', 'b', 'a']);
          expect(await ada.tickets.dropTitled(owner, 'a'), 2);
          expect(await titlesOf(ada, owner), ['b']);
        });
      });

      test('Future<void>: every row of the filter', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['a', 'b']);
          final other = await ticketsOf(ada, ['c']);
          await ada.tickets.dropOf(owner);
          expect(await titlesOf(ada, owner), isEmpty);
          expect(await titlesOf(ada, other), ['c']);
        });
      });

      test('Future<List<T>> with maxAffected: 1: the row deleted; more rows '
          'than that fail and every row is kept', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['a', 'b']);
          await expectLater(
            ada.tickets.dropOne(owner),
            throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
          );
          expect(await titlesOf(ada, owner), ['a', 'b']);
          await ada.tickets.dropTitled(owner, 'b');
          final deleted = await ada.tickets.dropOne(owner);
          expect(deleted.single.title, 'a');
          expect(deleted.single.owner, owner);
          expect(await titlesOf(ada, owner), isEmpty);
        });
      });
    });

    test('count: true and exists: true', () async {
      await ada.run(() async {
        final owner = await ticketsOf(ada, ['a', 'b', 'c']);
        expect(await ada.tickets.countOf(owner), 3);
        expect(await ada.tickets.hasAny(owner), isTrue);
        expect(await ada.tickets.countOf(Stack.unique('nobody')), 0);
        expect(await ada.tickets.hasAny(Stack.unique('nobody')), isFalse);
      });
    });

    group('@PostgrestUpdate', () {
      test('values: a null is NULL, an enum and a date as save writes them, '
          'the number of rows changed', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['a', 'b']);
          final [first, _] = await ada.tickets.ownedBy(owner);
          final due = DateTime.utc(2026, 12, 24, 18);
          expect(await ada.tickets.reschedule(owner, Priority.high, due), 2);
          final changed = await ada.tickets.ownedBy(owner);
          expect(changed.map((t) => t.priority), [
            Priority.high,
            Priority.high,
          ]);
          expect(changed.map((t) => t.dueAt?.toUtc()), [due, due]);
          await ada.tickets.assign(first.id!, null);
          expect((await ada.tickets.findById(first.id!))!.owner, isNull);
        });
      });

      test('a @Json column written as JSON and read back', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['lamp']);
          final [ticket] = await ada.tickets.ownedBy(owner);
          final [changed] = await ada.tickets.repack(
            ticket.id!,
            Packaging(
              box: 'small',
              fragile: true,
              size: BoxSize(width: 2, height: 3),
            ),
          );
          expect(changed.packaging!.fragile, isTrue);
          expect(changed.packaging!.size!.height, 3);
          final read = await ada.tickets.findById(ticket.id!);
          expect(read!.packaging!.box, 'small');
        });
      });

      test('an expression and a JSON null, the rows read into a DTO', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['old']);
          final [ticket] = await ada.tickets.ownedBy(owner);
          final [title] = await ada.tickets.retitle(ticket.id!, '  New  ');
          expect(title.title, 'New');
          final read = await ada.tickets.findById(ticket.id!);
          expect(read!.title, 'New');
          expect(read.owner, isNull);
        });
      });

      test('a whole object: a null written as NULL; with @JsonInclude(nonNull) '
          'left out', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['desk']);
          final [ticket] = await ada.tickets.ownedBy(owner);
          final [edited] = await ada.tickets.edit(
            ticket.id!,
            TicketEdit(title: 'table'),
          );
          expect(edited.title, 'table');
          expect(edited.owner, owner);
          await ada.tickets.change(
            owner,
            TicketChange(priority: Priority.high),
          );
          final read = await ada.tickets.findById(ticket.id!);
          expect(read!.priority, Priority.high);
          expect(read.owner, isNull);
        });
      });
    });

    group('a Pageable', () {
      test('a Page: its window and the total of the same filters', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['t1', 't2', 't3', 't4', 't5']);
          final page = await ada.tickets.pageOf(owner, PageRequest.of(1, 2));
          expect(page.content.map((t) => t.title), ['t3', 't4']);
          expect(page.totalElements, 5);
          expect(page.totalPages, 3);
          final sorted = await ada.tickets.pageOf(
            owner,
            PageRequest.of(0, 2, Sort.by(['title']).descending()),
          );
          expect(sorted.content.map((t) => t.title), ['t5', 't4']);
        });
      });

      test('a Slice: one row more tells whether another follows', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['t1', 't2', 't3']);
          final first = await ada.tickets.titlesOf(owner, PageRequest.of(0, 2));
          expect(first.content.map((t) => t.title), ['t1', 't2']);
          expect(first.hasNext, isTrue);
          final last = await ada.tickets.titlesOf(owner, PageRequest.of(1, 2));
          expect(last.content.map((t) => t.title), ['t3']);
          expect(last.hasNext, isFalse);
        });
      });
    });

    group('injection: a value is data', () {
      test('after an operator: each probe deletes the one row holding it, '
          'and no other', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['keep', ...injectionProbes]);
          for (final probe in injectionProbes) {
            expect(
              await ada.tickets.dropTitled(owner, probe),
              1,
              reason: 'the probe ${Uri.encodeComponent(probe)}',
            );
          }
          expect(await titlesOf(ada, owner), ['keep']);
        });
      });

      test('a probe of no row deletes nothing', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['a', 'b']);
          for (final probe in injectionProbes) {
            expect(await ada.tickets.dropTitled(owner, probe), 0);
          }
          expect(await titlesOf(ada, owner), ['a', 'b']);
        });
      });

      test('the value of an expression: the same', () async {
        await ada.run(() async {
          final probes = [
            for (final probe in injectionProbes)
              if (probe.trim().isNotEmpty) probe.trim(),
          ];
          final owner = await ticketsOf(ada, ['keep', ...probes]);
          for (final probe in probes) {
            expect(await ada.tickets.dropTrimmed(owner, ' $probe '), 1);
          }
          expect(await titlesOf(ada, owner), ['keep']);
        });
      });

      test('an item of a list, a value of a group, a LIKE pattern', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, [
            'a',
            'b',
            'a,b',
            'x)',
            'y,title.neq.z',
            '50%_off',
            '50xyoff',
            r'q"\',
          ]);
          expect(
            await ada.tickets.dropAllTitled(owner, ['a,b', 'x)', r'q"\']),
            3,
          );
          expect(await ada.tickets.dropEither(owner, 'z', 'y,title.neq.z'), 1);
          expect(await ada.tickets.dropStartingWith(owner, '%'), 0);
          expect(await ada.tickets.dropStartingWith(owner, '50%_'), 1);
          expect(await titlesOf(ada, owner), ['a', 'b', '50xyoff']);
        });
      });

      test('the body of a change: each probe is the new title, nothing '
          'else changes', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['old', 'other']);
          var current = 'old';
          for (final probe in injectionProbes) {
            final [renamed] = await ada.tickets.rename(owner, current, probe);
            expect(renamed.title, probe);
            expect(renamed.owner, owner);
            expect(renamed.priority, Priority.low);
            current = probe;
          }
          expect(await titlesOf(ada, owner), [
            injectionProbes.last,
            'other',
          ]);
        });
      });

      test('an empty list: a write is refused before any request, a read '
          'reads no row', () async {
        await ada.run(() async {
          final owner = await ticketsOf(ada, ['a']);
          await expectLater(
            ada.tickets.dropAllTitled(owner, const []),
            throwsA(isA<InvalidDataAccessApiUsageException>()),
          );
          expect(await ada.tickets.titled(owner, const []), isEmpty);
          expect(await titlesOf(ada, owner), ['a']);
        });
      });
    });

    test("row-level security: a user's writes of another user's rows "
        'change none', () async {
      final owner = await ada.run(() => ticketsOf(ada, ['a', 'b']));
      await bob.run(() async {
        expect(await bob.tickets.dropTitled(owner, 'a'), 0);
        expect(
          await bob.tickets.reschedule(
            owner,
            Priority.high,
            DateTime.utc(2026),
          ),
          0,
        );
        await bob.tickets.dropOf(owner);
        await bob.tickets.change(owner, TicketChange(owner: 'bob'));
        expect(await bob.tickets.countOf(owner), 0);
      });
      await ada.run(() async {
        final kept = await ada.tickets.ownedBy(owner);
        expect(kept.map((t) => t.title), ['a', 'b']);
        expect(kept.map((t) => t.priority), [Priority.low, Priority.low]);
      });
    });
  });
}
