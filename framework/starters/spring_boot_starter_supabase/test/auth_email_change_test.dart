@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

import 'auth_support.dart';

// An email change that both addresses confirm, Supabase's default
// (double_confirm_changes): each address gets a link and a code; Auth
// answers the first of the two without a session, and the second with
// one. The answers are Auth's own (internal/api/verify.go).
const _callback = 'https://app.example.com/callback';
const _accepted =
    'Confirmation link accepted. Please proceed to confirm link sent to the '
    'other email';
const _exchange = '/auth/v1/token?grant_type=pkce';
const _newEmail = 'ada@new.example.com';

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

  Map<String, Object?> changedUser() => {
    ...userJson(),
    'new_email': _newEmail,
    'email_change_sent_at': '2026-11-10T12:00:00Z',
  };

  group('updateUser(email: ...)', () {
    test('asks for the links with a challenge and the redirect', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: changedUser());
      await auth.updateUser(email: _newEmail);
      final request = transport.requests.last;
      expect(request.url.queryParameters['redirect_to'], _callback);
      final body = bodyOf(request);
      expect(body['email'], _newEmail);
      expect(body['code_challenge_method'], 's256');
      expect(body['code_challenge'], isA<String>());
      expect(await storedVerifier(), isNotNull);
    });

    test(
      'a refusal forgets the verifier, a failure of Auth keeps it',
      () async {
        final auth = await harness.signedIn(redirectUrls: [_callback]);
        transport
            .when(HttpMethod.put, '/auth/v1/user')
            .respond(
              422,
              json: errorJson(422, 'email_exists', 'Email address taken'),
            );
        transport
            .when(HttpMethod.put, '/auth/v1/user')
            .respond(503, json: errorJson(503, 'unexpected_failure', 'Down'));
        await expectLater(
          auth.updateUser(email: _newEmail),
          throwsA(isA<AuthenticationException>()),
        );
        expect(await storedVerifier(), isNull);
        await expectLater(
          auth.updateUser(email: _newEmail),
          throwsA(isA<SupabaseAuthServiceException>()),
        );
        // The emails may be on their way.
        expect(await storedVerifier(), isNotNull);
      },
    );

    test('a password or data alone start no login', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: userJson());
      await auth.updateUser(data: {'theme': 'dark'});
      expect(bodyOf(transport.requests.last), {
        'data': {'theme': 'dark'},
      });
      expect(transport.requests.last.url.query, isEmpty);
      expect(await storedVerifier(), isNull);
      expect(
        () => auth.updateUser(data: const {}, redirectTo: _callback),
        throwsArgumentError,
      );
    });
  });

  group('the codes', () {
    test('the first is a confirmation required, the second signs in', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.post, '/auth/v1/verify')
          .respond(200, json: {'msg': _accepted, 'code': '200'});
      transport
          .when(HttpMethod.post, '/auth/v1/verify')
          .respond(
            200,
            json: sessionJson(
              accessToken: 'access-token-2',
              refreshToken: 'refresh-token-2',
              user: userJson(email: _newEmail),
            ),
          );
      final first = await auth.verifyOtp(
        email: 'ada@example.com',
        token: '111111',
        type: SupabaseOtpType.emailChange,
      );
      expect(
        first,
        const SupabaseConfirmationRequired(SupabaseConfirmation.emailChange),
      );
      // Still the session from before.
      expect(auth.user?.email, 'ada@example.com');
      expect(
        (await harness.storedSession())!['access_token'],
        'access-token-1',
      );

      final second = await auth.verifyOtp(
        email: _newEmail,
        token: '222222',
        type: SupabaseOtpType.emailChange,
      );
      expect(
        second,
        isA<SupabaseAuthenticationToken>().having(
          (token) => token.principal.email,
          'email',
          _newEmail,
        ),
      );
      expect(auth.user?.email, _newEmail);
    });

    test(
      'a message without a session is no answer to any other code',
      () async {
        transport
            .when(HttpMethod.post, '/auth/v1/verify')
            .respond(200, json: {'msg': _accepted, 'code': '200'});
        final auth = harness.auth();
        await expectLater(
          auth.verifyOtp(
            email: 'ada@example.com',
            token: '111111',
            type: SupabaseOtpType.email,
          ),
          throwsA(isA<SupabaseAuthenticationException>()),
        );
        expect(auth.isLoggedIn, isFalse);
      },
    );
  });

  group('the links', () {
    test('the first is a confirmation required and keeps the verifier, the '
        'second signs in with it', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: changedUser());
      transport
          .when(HttpMethod.post, _exchange)
          .respond(
            200,
            json: sessionJson(
              accessToken: 'access-token-2',
              refreshToken: 'refresh-token-2',
              user: userJson(email: _newEmail),
            ),
          );
      await auth.updateUser(email: _newEmail);
      final verifier = await storedVerifier();
      final sent = transport.requests.length;

      // Auth's redirect after the first link (PKCE): its message in the
      // query and in the fragment, no code.
      final message = Uri.encodeQueryComponent(_accepted);
      final first = await auth.completeSignIn(
        Uri.parse('$_callback?message=$message#message=$message&sb='),
      );
      expect(
        first,
        const SupabaseConfirmationRequired(SupabaseConfirmation.emailChange),
      );
      expect(await storedVerifier(), verifier);
      expect(transport.requests, hasLength(sent));

      final second = await auth.completeSignIn(
        Uri.parse('$_callback?code=email-change-code'),
      );
      expect(second, isA<SupabaseAuthenticationToken>());
      expect(bodyOf(transport.requests.last), {
        'auth_code': 'email-change-code',
        'code_verifier': verifier,
      });
      expect(auth.user?.email, _newEmail);
      expect(await storedVerifier(), isNull);
    });

    test('a message beside an error or a code is not the first link', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: changedUser());
      await auth.updateUser(email: _newEmail);
      await expectLater(
        auth.completeSignIn(
          Uri.parse(
            '$_callback?message=x&error=access_denied'
            '&error_code=otp_expired&error_description=Link+expired',
          ),
        ),
        throwsA(isA<BadCredentialsException>()),
      );
      expect(auth.user?.email, 'ada@example.com');
    });

    test('a refused link leaves the verifier to the other one, which still '
        'signs in with the new address', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: changedUser());
      transport
          .when(HttpMethod.post, _exchange)
          .respond(
            200,
            json: sessionJson(
              accessToken: 'access-token-2',
              refreshToken: 'refresh-token-2',
              user: userJson(email: _newEmail),
            ),
          );
      await auth.updateUser(email: _newEmail);
      final verifier = await storedVerifier();
      final message = Uri.encodeQueryComponent(_accepted);
      expect(
        await auth.completeSignIn(Uri.parse('$_callback?message=$message')),
        const SupabaseConfirmationRequired(SupabaseConfirmation.emailChange),
      );

      // The first link again (a second click, a mail scanner before the
      // user): Auth's redirect of a link already used, in the query and
      // in the fragment, as GoTrue v2.197.0 sends it.
      const expired =
          'error=access_denied&error_code=otp_expired'
          '&error_description=Email+link+is+invalid+or+has+expired';
      await expectLater(
        auth.completeSignIn(Uri.parse('$_callback?$expired#$expired&sb=')),
        throwsA(
          isA<SupabaseBadCredentialsException>().having(
            (e) => e.errorCode,
            'errorCode',
            'otp_expired',
          ),
        ),
      );
      expect(await storedVerifier(), verifier);

      final second = await auth.completeSignIn(
        Uri.parse('$_callback?code=email-change-code'),
      );
      expect(
        second,
        isA<SupabaseAuthenticationToken>().having(
          (token) => token.principal.email,
          'email',
          _newEmail,
        ),
      );
      expect(bodyOf(transport.requests.last)['code_verifier'], verifier);
      expect(await storedVerifier(), isNull);
    });

    test('the verifier of an email change says so across a restart', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: changedUser());
      await auth.updateUser(email: _newEmail);
      final stored = SupabasePkceFlow.decode(
        (await harness.store.read(SupabaseAuth.pkceKey))!,
      )!;
      expect(stored.emailChange, isTrue);
      expect(stored.redirectTo, _callback);
      expect('$stored', isNot(contains(stored.verifier)));
      expect(
        SupabasePkceFlow.decode(SupabasePkceFlow('v' * 43).encode())!
            .emailChange,
        isFalse,
      );
    });

    test('a refused link of any other login still spends the '
        'verifier', () async {
      final auth = harness.auth(redirectUrls: [_callback]);
      transport.when(HttpMethod.post, '/auth/v1/otp').respond(200, json: {});
      await auth.signInWithOtp(email: 'ada@example.com');
      expect(await storedVerifier(), isNotNull);
      await expectLater(
        auth.completeSignIn(
          Uri.parse(
            '$_callback?error=access_denied&error_code=otp_expired'
            '&error_description=Email+link+is+invalid+or+has+expired',
          ),
        ),
        throwsA(isA<BadCredentialsException>()),
      );
      expect(await storedVerifier(), isNull);
    });

    test('another address is refused before the message is read', () async {
      final auth = await harness.signedIn(redirectUrls: [_callback]);
      transport
          .when(HttpMethod.put, '/auth/v1/user')
          .respond(200, json: changedUser());
      await auth.updateUser(email: _newEmail);
      await expectLater(
        auth.completeSignIn(Uri.parse('https://evil.example/?message=x')),
        throwsA(isA<SupabaseAuthenticationException>()),
      );
      expect(await storedVerifier(), isNotNull);
    });
  });
}
