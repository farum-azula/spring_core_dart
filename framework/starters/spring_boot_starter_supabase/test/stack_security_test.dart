@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, the security of the stores on a real project: the service
// role, through the REST API, reaches neither pg_cron nor the Vault (their
// schemas are not served, and no function of the migration writes them);
// the functions of the migration run as their caller, and anon and a
// signed-in user can neither read the tables nor call the functions.

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'stack_support.dart';

void main() {
  late StackApp server;

  setUpAll(() async {
    if (Stack.skip != null) {
      return;
    }
    Stack.require();
    server = await StackApp.start();
  });

  tearDownAll(() async {
    if (Stack.skip == null) {
      await server.close();
    }
  });

  Future<HttpResponse> asServiceRole(
    HttpMethod method,
    String path, {
    Map<String, String> headers = const {},
    Object? json,
  }) => server.credentials.asServiceRole(
    () => server.http.send(
      SupabaseService.rest,
      method,
      path,
      headers: headers,
      json: json,
    ),
  );

  group('the service role through the REST API', skip: Stack.skip, () {
    test('reaches no schema of pg_cron or of the Vault', () async {
      for (final (schema, method, path) in [
        ('cron', HttpMethod.get, '/job'),
        ('cron', HttpMethod.post, '/rpc/schedule'),
        ('vault', HttpMethod.get, '/secrets'),
        ('vault', HttpMethod.get, '/decrypted_secrets'),
        ('vault', HttpMethod.post, '/rpc/create_secret'),
      ]) {
        final response = await asServiceRole(
          method,
          path,
          headers: {
            method == HttpMethod.get ? 'Accept-Profile' : 'Content-Profile':
                schema,
          },
          json: method == HttpMethod.post ? const <String, Object?>{} : null,
        );
        expect(
          response.statusCode.value,
          406,
          reason: '$schema$path: ${response.bodyText}',
        );
      }
    });

    test('finds no function of pg_cron or of the Vault in the schema it '
        'serves', () async {
      for (final function in [
        'schedule',
        'schedule_in_database',
        'alter_job',
        'create_secret',
        'update_secret',
      ]) {
        final response = await asServiceRole(
          HttpMethod.post,
          '/rpc/$function',
          json: const <String, Object?>{},
        );
        expect(
          response.statusCode.value,
          404,
          reason: '$function: ${response.bodyText}',
        );
      }
    });
  });

  group('the functions of the migration', skip: Stack.skip, () {
    test(
      'run as their caller, change no job and no secret, whatever the '
      'arguments say',
      skip: Stack.skipDb,
      () async {
        Future<(int, int)> counts() => Stack.asDatabaseOwner((
          connection,
        ) async {
          final jobs = await connection.query('select count(*) from cron.job');
          final secrets = await connection.query(
            'select count(*) from vault.secrets',
          );
          return (
            (jobs.rows.single.values.single! as num).toInt(),
            (secrets.rows.single.values.single! as num).toInt(),
          );
        });
        final definers = await Stack.asDatabaseOwner((connection) async {
          final result = await connection.query(
            'select p.proname from pg_proc p join pg_namespace n on '
            "n.oid = p.pronamespace where n.nspname = 'public' and "
            "p.proname in ('spring_lock_acquire', 'spring_lock_renew', "
            "'match_vector_store') and p.prosecdef",
          );
          return [for (final row in result.rows) row.values.single];
        });
        expect(definers, isEmpty);

        final before = await counts();
        const hostile =
            "x'); select cron.schedule('evil', '* * * * *', 'select 1'); "
            "select vault.create_secret('s'); --";
        for (final (function, body) in [
          (
            'spring_lock_acquire',
            {'p_key': hostile, 'p_holder': hostile, 'p_lease': 1},
          ),
          (
            'spring_lock_renew',
            {'p_key': hostile, 'p_holder': hostile, 'p_lease': 1},
          ),
          ('match_vector_store', {'embedding': '[1,0,0]', 'x': hostile}),
        ]) {
          final response = await asServiceRole(
            HttpMethod.post,
            '/rpc/$function',
            json: body,
          );
          expect(response.statusCode.value, 200, reason: response.bodyText);
        }
        await asServiceRole(
          HttpMethod.delete,
          '/spring_lock?lock_key=eq.${Uri.encodeQueryComponent(hostile)}',
        );
        expect(await counts(), before);
      },
    );

    test('are closed to anon and to a signed-in user, as are the '
        'tables', () async {
      final ada = await StackApp.start();
      try {
        await ada.signInAsNewUser();
        for (final app in [ada, server]) {
          for (final (method, path, body) in [
            (HttpMethod.get, '/spring_lock', null),
            (HttpMethod.get, '/ai_sessions', null),
            (HttpMethod.get, '/ai_session_events', null),
            (HttpMethod.get, '/vector_store', null),
            (
              HttpMethod.post,
              '/rpc/spring_lock_acquire',
              {'p_key': 'k', 'p_holder': 'h', 'p_lease': 1},
            ),
            (
              HttpMethod.post,
              '/rpc/match_vector_store',
              {'embedding': '[1,0,0]'},
            ),
          ]) {
            final response = await app.run(
              () => app.http.send(
                SupabaseService.rest,
                method,
                path,
                json: body,
              ),
            );
            expect(
              response.statusCode.value,
              anyOf(401, 403),
              reason:
                  '$path as ${identical(app, ada) ? 'a user' : 'anon'}: '
                  '${response.bodyText}',
            );
          }
        }
      } finally {
        await ada.close();
      }
    });
  });
}
