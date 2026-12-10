@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

import 'auth_support.dart';
import 'support.dart';

// A page that answered in place of Auth, a proxy's, a body cut short: a
// failure of the service, never "confirm your address", a refused login
// or "no users".
const _page = '<!doctype html><html><body>Sign in</body></html>';
const _html = {'Content-Type': 'text/html'};
const _notJson = 'a body that is not JSON (text/html, 48 bytes)';
const _refresh = '/auth/v1/token?grant_type=refresh_token';

Matcher _unreadable(String what, String answered) =>
    isA<SupabaseAuthServiceException>()
        .having((e) => e.statusCode, 'statusCode', 200)
        .having(
          (e) => e.message,
          'message',
          allOf(
            startsWith(
              '$what: Auth answered 200 with $answered, which is no answer '
              'of Supabase Auth',
            ),
            isNot(contains('Sign in')),
          ),
        );

void main() {
  late AuthHarness harness;
  late MockHttpTransport transport;

  setUp(() {
    harness = AuthHarness();
    transport = harness.transport;
  });

  Future<String?> storedVerifier() async {
    final text = await harness.store.read(SupabaseAuth.pkceKey);
    return text == null
        ? null
        : (jsonDecode(text) as Map<String, Object?>)['verifier'] as String?;
  }

  group('signUp', () {
    test('a page is no "confirm your address": it fails, the verifier '
        'stays', () async {
      transport
          .when(HttpMethod.post, '/auth/v1/signup')
          .respond(200, body: _page, headers: _html);
      final auth = harness.auth();
      await expectLater(
        auth.signUp(email: 'ada@example.com', password: 'correct horse'),
        throwsA(_unreadable('/signup', _notJson)),
      );
      expect(auth.isLoggedIn, isFalse);
      // The email may be on its way.
      expect(await storedVerifier(), isNotNull);
    });

    test('JSON cut short, an array, an object with neither a session nor a '
        'user', () async {
      transport
          .when(HttpMethod.post, '/auth/v1/signup')
          .respond(
            200,
            body: '{"access_tok',
            headers: {'Content-Type': 'application/json'},
          );
      transport
          .when(HttpMethod.post, '/auth/v1/signup')
          .respond(200, json: [userJson()]);
      transport
          .when(HttpMethod.post, '/auth/v1/signup')
          .respond(200, json: {'msg': 'ok'});
      final auth = harness.auth();
      Future<Object?> signUp() =>
          auth.signUp(email: 'ada@example.com', password: 'correct horse');
      await expectLater(
        signUp(),
        throwsA(
          _unreadable(
            '/signup',
            'a body that is not JSON (application/json, 12 bytes)',
          ),
        ),
      );
      await expectLater(
        signUp(),
        throwsA(_unreadable('/signup', 'an array where it gives an object')),
      );
      await expectLater(
        signUp(),
        throwsA(
          isA<SupabaseAuthServiceException>().having(
            (e) => e.message,
            'message',
            startsWith(
              '/signup: Auth answered an object with neither a session nor '
              'a user, which is no answer of Supabase Auth',
            ),
          ),
        ),
      );
      expect(auth.isLoggedIn, isFalse);
    });

    test('the user to confirm is still "confirm your address"', () async {
      transport
          .when(HttpMethod.post, '/auth/v1/signup')
          .respond(200, json: userJson());
      final auth = harness.auth();
      expect(
        await auth.signUp(email: 'ada@example.com', password: 'correct horse'),
        const SupabaseConfirmationRequired(SupabaseConfirmation.signUp),
      );
      expect(await storedVerifier(), isNotNull);
    });
  });

  group('a login', () {
    test('a page is a failure of Auth, no refused password', () async {
      transport
          .when(HttpMethod.post, '/auth/v1/token?grant_type=password')
          .respond(200, body: _page, headers: _html);
      final auth = harness.auth();
      await expectLater(
        auth.signInWithPassword(email: 'a@b.c', password: 'correct horse'),
        throwsA(_unreadable('/token', _notJson)),
      );
      expect(auth.isLoggedIn, isFalse);
    });

    test('a user that is no user keeps the user signed in', () async {
      final auth = await harness.signedIn();
      transport
          .when(HttpMethod.get, '/auth/v1/user')
          .respond(200, json: {'aud': 'authenticated'});
      await expectLater(
        auth.reloadUser(),
        throwsA(
          isA<SupabaseAuthServiceException>().having(
            (e) => e.message,
            'message',
            startsWith('/user: Auth answered an object that is no user'),
          ),
        ),
      );
      expect(auth.isLoggedIn, isTrue);
    });

    test('a refresh answered by a page keeps the session', () async {
      final auth = await harness.signedIn();
      transport
          .when(HttpMethod.post, _refresh)
          .respond(200, body: _page, headers: _html);
      await expectLater(
        auth.refreshSession(),
        throwsA(_unreadable('/token', _notJson)),
      );
      expect(auth.isLoggedIn, isTrue);
      expect((await harness.storedSession())!['refresh_token'], isNotNull);
    });

    test('an email asked for and answered by a page keeps its verifier, as '
        'a failure of Auth does', () async {
      transport
          .when(HttpMethod.post, '/auth/v1/otp')
          .respond(200, body: _page, headers: _html);
      transport
          .when(HttpMethod.post, '/auth/v1/recover')
          .respond(
            503,
            json: errorJson(503, 'unexpected_failure', 'Unavailable'),
          );
      final auth = harness.auth();
      await expectLater(
        auth.signInWithOtp(email: 'a@b.c'),
        throwsA(_unreadable('/otp', _notJson)),
      );
      expect(await storedVerifier(), isNotNull);
      await expectLater(
        auth.resetPassword('a@b.c'),
        throwsA(isA<SupabaseAuthServiceException>()),
      );
      expect(await storedVerifier(), isNotNull);
    });
  });

  group('SupabaseAuthAdmin', () {
    late SupabaseAuthAdmin admin;

    setUp(() {
      admin = SupabaseAuthAdmin(
        http: http(transport, properties_: properties(serviceRole: true)),
      );
    });

    test('a page of users that is none of Auth is no "no users"', () async {
      const users = '/auth/v1/admin/users?page=1&per_page=50';
      transport
          .when(HttpMethod.get, users)
          .respond(200, body: _page, headers: _html);
      transport
          .when(HttpMethod.get, users)
          .respond(200, json: <String, Object?>{});
      transport
          .when(HttpMethod.get, users)
          .respond(
            200,
            json: {
              'users': [userJson(), 'b1d4c0de-0000-4000-8000-000000000001'],
            },
          );
      transport
          .when(HttpMethod.get, users)
          .respond(
            200,
            json: {
              'users': [
                {'email': 'ada@example.com'},
              ],
            },
          );
      await expectLater(
        admin.users(),
        throwsA(_unreadable('/admin/users', _notJson)),
      );
      await expectLater(
        admin.users(),
        throwsA(
          _unreadable(
            '/admin/users',
            'an object without its users where it gives a page of users',
          ),
        ),
      );
      await expectLater(
        admin.users(),
        throwsA(
          _unreadable(
            '/admin/users',
            'a page holding a string where it gives users',
          ),
        ),
      );
      await expectLater(
        admin.users(),
        throwsA(
          _unreadable(
            '/admin/users',
            'a page holding an object that is no user where it gives users',
          ),
        ),
      );
    });

    test('one user: no user is a failure of Auth, naming no id', () async {
      const id = 'b1d4c0de-0000-4000-8000-000000000001';
      transport
          .when(HttpMethod.get, '/auth/v1/admin/users/$id')
          .respond(200, json: <String, Object?>{});
      transport
          .when(HttpMethod.delete, '/auth/v1/admin/users/$id')
          .respond(200, body: _page, headers: _html);
      await expectLater(
        admin.user(id),
        throwsA(
          _unreadable(
            '/admin/users/{id}',
            'an object that is no user where it gives a user',
          ),
        ),
      );
      await expectLater(
        admin.deleteUser(id),
        throwsA(_unreadable('/admin/users/{id}', _notJson)),
      );
    });
  });
}
