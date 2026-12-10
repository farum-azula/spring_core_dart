@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, Auth with every address confirmed, as a hosted project has it
// by default: a sign-up signs nobody in until its code or its link
// confirms the address, and a change of address is confirmed by the old
// address and the new one, each with a code or a link of its own (PKCE).
// The project of test/stack_confirmations (how to run: test/stack/README.md);
// skipped unless SUPABASE_EMAIL_CONFIRMATIONS=true says the stack given is
// such a project.
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'stack_support.dart';

void main() {
  final skip =
      Stack.skip ??
      Stack.skipMail ??
      (Stack.env('SUPABASE_EMAIL_CONFIRMATIONS') == 'true'
          ? null
          : 'SUPABASE_EMAIL_CONFIRMATIONS is not true: these tests need a '
                'project that confirms every address '
                '(test/stack_confirmations)');

  group('Auth that confirms every address', skip: skip, () {
    final mails = MailCatcher();
    // Never signed in: the admin API, and the users it deletes at the end.
    late StackApp project;

    setUpAll(() async {
      Stack.require();
      project = await StackApp.start();
    });

    tearDownAll(() => project.close());

    Future<void> withApp(Future<void> Function(StackApp app) body) async {
      final app = await StackApp.start();
      try {
        await app.run(() => body(app));
      } finally {
        await app.close();
      }
    }

    const signUpPending = SupabaseConfirmationRequired(
      SupabaseConfirmation.signUp,
    );
    const emailChangePending = SupabaseConfirmationRequired(
      SupabaseConfirmation.emailChange,
    );

    // Signs [app] up with a new address, to be confirmed: the address and
    // the password.
    Future<({String email, String password})> signUp(
      StackApp app, {
      String? redirectTo,
    }) async {
      final (:email, :password) = StackUser.credentials();
      final result = await app.auth.signUp(
        email: email,
        password: password,
        redirectTo: redirectTo,
      );
      final id = await project.userIdOf(email);
      expect(id, isNotNull, reason: 'the sign-up made no user');
      project.deleteAtClose(id!);
      expect(result, signUpPending);
      expect(app.auth.isLoggedIn, isFalse);
      return (email: email, password: password);
    }

    group('a sign-up', () {
      test('signs nobody in; the password is refused until the code of '
          'the mail confirms the address and signs the user in', () async {
        await withApp((app) async {
          final (:email, :password) = await signUp(app);
          await expectLater(
            app.auth.signInWithPassword(email: email, password: password),
            throwsA(
              isA<SupabaseAccountDisabledException>().having(
                (e) => e.errorCode,
                'errorCode',
                'email_not_confirmed',
              ),
            ),
          );

          final mail = await mails.next(email);
          final signedIn = await app.auth.verifyOtp(
            email: email,
            token: mail.code,
            type: SupabaseOtpType.signup,
          );
          expect(
            signedIn,
            isA<SupabaseAuthenticationToken>().having(
              (token) => token.principal.email,
              'email',
              email,
            ),
          );
          expect(app.auth.isLoggedIn, isTrue);
          expect((await app.auth.reloadUser()).emailConfirmedAt, isNotNull);

          await app.auth.logout();
          await app.auth.signInWithPassword(email: email, password: password);
          expect(app.auth.user?.email, email);
        });
      });

      test('the link of the mail comes back with a code, and '
          'completeSignIn signs the user in (PKCE)', () async {
        await withApp((app) async {
          final (:email, password: _) = await signUp(
            app,
            redirectTo: Stack.redirectUrl,
          );
          final mail = await mails.next(email);
          expect(mail.link.queryParameters['token'], startsWith('pkce_'));

          final redirect = await mail.follow();
          expect('$redirect', startsWith(Stack.redirectUrl));
          expect(redirect.queryParameters['code'], isNotEmpty);

          final signedIn = await app.auth.completeSignIn(redirect);
          expect(
            signedIn,
            isA<SupabaseAuthenticationToken>().having(
              (token) => token.principal.email,
              'email',
              email,
            ),
          );
          expect(await app.secrets.read(SupabaseAuth.pkceKey), isNull);
        });
      });

      test('an application without a redirect URL (the example app): the '
          'link confirms the address, then the password signs in', () async {
        final app = await StackApp.start(redirectUrls: []);
        try {
          await app.run(() async {
            final (:email, :password) = await signUp(app);
            final redirect = await (await mails.next(email)).follow();
            // The project's site URL, which is no address of the
            // application's.
            expect('$redirect', startsWith(Stack.siteUrl));
            await app.auth.signInWithPassword(
              email: email,
              password: password,
            );
            expect(app.auth.user?.emailConfirmedAt, isNotNull);
          });
        } finally {
          await app.close();
        }
      });

      test('a wrong code is refused, and so is the right one used '
          'twice', () async {
        await withApp((app) async {
          final (:email, password: _) = await signUp(app);
          final mail = await mails.next(email);
          final wrong = mail.code == '000000' ? '111111' : '000000';
          await expectLater(
            app.auth.verifyOtp(
              email: email,
              token: wrong,
              type: SupabaseOtpType.signup,
            ),
            throwsA(isA<BadCredentialsException>()),
          );
          expect(app.auth.isLoggedIn, isFalse);

          await app.auth.verifyOtp(
            email: email,
            token: mail.code,
            type: SupabaseOtpType.signup,
          );
          await app.auth.logout();
          await expectLater(
            app.auth.verifyOtp(
              email: email,
              token: mail.code,
              type: SupabaseOtpType.signup,
            ),
            throwsA(isA<BadCredentialsException>()),
          );
          expect(app.auth.isLoggedIn, isFalse);
        });
      });
    });

    group('an email change', () {
      // A user signed in to [app], and the address they change to.
      Future<({StackUser user, String newEmail})> startChange(
        StackApp app, {
        String? redirectTo,
      }) async {
        final user = await app.signInAsNewUser();
        final newEmail = StackUser.credentials().email;
        final changed = await app.auth.updateUser(
          email: newEmail,
          redirectTo: redirectTo,
        );
        // Not changed yet: both addresses confirm first.
        expect(changed.email, user.email);
        expect(app.auth.user?.email, user.email);
        return (user: user, newEmail: newEmail);
      }

      test('by codes: the first gives a SupabaseConfirmationRequired and '
          'leaves the session, the second signs in with the new '
          'address', () async {
        await withApp((app) async {
          final (:user, :newEmail) = await startChange(app);
          final toOld = await mails.next(user.email);
          final toNew = await mails.next(newEmail);
          final session = (await app.session())!;

          final first = await app.auth.verifyOtp(
            email: user.email,
            token: toOld.code,
            type: SupabaseOtpType.emailChange,
          );
          expect(first, emailChangePending);
          expect(app.auth.user?.email, user.email);
          expect((await app.session())!.accessToken, session.accessToken);

          final second = await app.auth.verifyOtp(
            email: newEmail,
            token: toNew.code,
            type: SupabaseOtpType.emailChange,
          );
          expect(
            second,
            isA<SupabaseAuthenticationToken>()
                .having((token) => token.name, 'name', user.id)
                .having((token) => token.principal.email, 'email', newEmail),
          );
          expect((await app.auth.reloadUser()).email, newEmail);

          await app.auth.logout();
          await app.auth.signInWithPassword(
            email: newEmail,
            password: user.password,
          );
          expect(app.userId, user.id);
        });
      });

      test('by codes, the new address first', () async {
        await withApp((app) async {
          final (:user, :newEmail) = await startChange(app);
          final toOld = await mails.next(user.email);
          final toNew = await mails.next(newEmail);

          expect(
            await app.auth.verifyOtp(
              email: newEmail,
              token: toNew.code,
              type: SupabaseOtpType.emailChange,
            ),
            emailChangePending,
          );
          expect(
            await app.auth.verifyOtp(
              email: user.email,
              token: toOld.code,
              type: SupabaseOtpType.emailChange,
            ),
            isA<SupabaseAuthenticationToken>().having(
              (token) => token.principal.email,
              'email',
              newEmail,
            ),
          );
        });
      });

      test('by links (PKCE): the first comes back with a message and '
          'gives a SupabaseConfirmationRequired, the second with a code '
          'that signs in with the new address', () async {
        await withApp((app) async {
          final (:user, :newEmail) = await startChange(
            app,
            redirectTo: Stack.redirectUrl,
          );
          final toOld = await mails.next(user.email);
          final toNew = await mails.next(newEmail);
          expect(toOld.link.queryParameters['token'], startsWith('pkce_'));
          expect(toNew.link.queryParameters['token'], startsWith('pkce_'));

          final firstRedirect = await toOld.follow();
          expect('$firstRedirect', startsWith(Stack.redirectUrl));
          final first = await app.auth.completeSignIn(firstRedirect);
          expect(first, emailChangePending);
          expect(app.auth.user?.email, user.email);
          expect(await app.secrets.read(SupabaseAuth.pkceKey), isNotNull);

          final secondRedirect = await toNew.follow();
          expect(secondRedirect.queryParameters['code'], isNotEmpty);
          final second = await app.auth.completeSignIn(secondRedirect);
          expect(
            second,
            isA<SupabaseAuthenticationToken>()
                .having((token) => token.name, 'name', user.id)
                .having((token) => token.principal.email, 'email', newEmail),
          );
          expect(await app.secrets.read(SupabaseAuth.pkceKey), isNull);
          expect((await app.auth.reloadUser()).email, newEmail);
        });
      });

      test('a link opened twice: the second time is refused, and the link '
          'of the other address still signs in with the new '
          'address', () async {
        await withApp((app) async {
          final (:user, :newEmail) = await startChange(
            app,
            redirectTo: Stack.redirectUrl,
          );
          final toOld = await mails.next(user.email);
          final toNew = await mails.next(newEmail);
          expect(
            await app.auth.completeSignIn(await toOld.follow()),
            emailChangePending,
          );

          final again = await toOld.follow();
          expect(again.queryParameters['error_code'], 'otp_expired');
          await expectLater(
            app.auth.completeSignIn(again),
            throwsA(isA<BadCredentialsException>()),
          );
          expect(app.auth.user?.email, user.email);

          expect(
            await app.auth.completeSignIn(await toNew.follow()),
            isA<SupabaseAuthenticationToken>().having(
              (token) => token.principal.email,
              'email',
              newEmail,
            ),
          );
        });
      });

      test('a wrong code is refused and changes nothing', () async {
        await withApp((app) async {
          final (:user, :newEmail) = await startChange(app);
          final toOld = await mails.next(user.email);
          await mails.next(newEmail);
          final wrong = toOld.code == '000000' ? '111111' : '000000';
          await expectLater(
            app.auth.verifyOtp(
              email: user.email,
              token: wrong,
              type: SupabaseOtpType.emailChange,
            ),
            throwsA(isA<BadCredentialsException>()),
          );
          expect(app.auth.isLoggedIn, isTrue);
          expect((await app.auth.reloadUser()).email, user.email);
        });
      });
    });
  });
}
