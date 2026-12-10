import 'package:spring_boot_starter_oauth2_client/spring_boot_starter_oauth2_client.dart'
    hide Banner;

/// How a `LoginForm.authenticate` ended without an error: the user is
/// logged in (a [LoginFormCompleted] with their authentication), or the
/// service accepted the name and password and nobody is logged in yet (a
/// [LoginFormPending]). A `switch` over it covers both, or does not
/// compile.
///
/// ```dart
/// Future<LoginFormResult> signIn(String email, String password) async {
///   final signedUp = await accounts.signUp(email, password);
///   return signedUp.confirmed
///       ? LoginFormCompleted(signedUp.authentication)
///       : const LoginFormPending();
/// }
/// ```
sealed class LoginFormResult {}

/// The user is logged in: [authentication] is the one `LoginForm` hands
/// to `onSuccess`.
final class LoginFormCompleted implements LoginFormResult {
  /// The user logged in as [authentication].
  const LoginFormCompleted(this.authentication);

  /// The logged-in user's authentication.
  final Authentication authentication;

  @override
  bool operator ==(Object other) =>
      other is LoginFormCompleted && other.authentication == authentication;

  @override
  int get hashCode => authentication.hashCode;

  @override
  String toString() => 'LoginFormCompleted($authentication)';
}

/// No error, but nobody is logged in yet: a sign-up that waits for the
/// email's confirmation, a second step to come. `LoginForm` is ready
/// again and calls neither `onSuccess` nor `onError`; the app's own
/// `authenticate` shows whatever notice it wants.
final class LoginFormPending implements LoginFormResult {
  /// Nobody is logged in yet.
  const LoginFormPending();

  @override
  bool operator ==(Object other) => other is LoginFormPending;

  @override
  int get hashCode => (LoginFormPending).hashCode;

  @override
  String toString() => 'LoginFormPending';
}
