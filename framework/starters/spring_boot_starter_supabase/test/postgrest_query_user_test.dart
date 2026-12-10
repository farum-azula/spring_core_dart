// The current user in a @PostgrestQuery: Spring Security's extension of the
// queries' SpEL gives `authentication`, `principal` and the functions of
// @PreAuthorize, read for each call from the security context of that call.
@Tags(['supabase'])
library;

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';

Future<T> _as<T>(
  String name,
  List<String> authorities,
  Future<T> Function() body,
) => SecurityContextHolder.runWithContext(() {
  SecurityContextHolder.getContext().authentication =
      TestingAuthenticationToken(name, null, authorities);
  return body();
});

void main() {
  late MockHttpTransport transport;

  setUp(() {
    transport = MockHttpTransport();
    transport
        .when(HttpMethod.get, '/rest/v1/todos')
        .respond(200, json: <Object?>[]);
  });

  Future<void> withTodos(Future<void> Function(Todos todos) body) =>
      appRunner(transport).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(
          context.containsBean('securityEvaluationContextExtension'),
          isTrue,
        );
        await body(context.getBean<Todos>());
      });

  String listOf(int request) =>
      transport.requests[request].url.queryParameters['list_id']!;

  test('each call reads the user of its security context', () async {
    await withTodos((todos) async {
      await asUser('ada', todos.mine);
      await asUser('bob', todos.mine);
      await asUser('ada', todos.mine);
    });
    expect([listOf(0), listOf(1), listOf(2)], ['eq.ada', 'eq.bob', 'eq.ada']);
  });

  test('a function of @PreAuthorize decides, and principal is read', () async {
    await withTodos((todos) async {
      await _as('ada', const ['ROLE_EDITOR'], () => todos.listFor('chores'));
      await _as('bob', const [], () => todos.listFor('chores'));
    });
    expect([listOf(0), listOf(1)], ['eq.chores', 'eq.bob']);
  });

  test('without a user, the name compared with eq is refused before any '
      'request', () async {
    await withTodos((todos) async {
      await expectLater(
        todos.mine(),
        throwsA(isA<InvalidDataAccessApiUsageException>()),
      );
    });
    expect(transport.requests, isEmpty);
  });
}
