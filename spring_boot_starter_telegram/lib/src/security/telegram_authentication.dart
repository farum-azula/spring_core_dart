import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// The authentication of an update's sender: a [TelegramUser] Telegram
/// vouches for (an update comes only from Telegram), with the
/// authorities the `TelegramAuthoritiesMapper`s gave (`ROLE_USER`, and
/// `ROLE_ADMIN` for the ids of `spring.telegram.bot.admins`).
///
/// Each update runs with it in the `SecurityContext`, so the routes'
/// `from:`, `@PreAuthorize` and `SecurityContextHolder` read the sender.
/// It has no credentials.
final class TelegramAuthentication extends AbstractAuthenticationToken {
  /// The authenticated [principal] with [authorities].
  TelegramAuthentication(this.principal, Iterable<GrantedAuthority> authorities)
    : super(authorities) {
    super.isAuthenticated = true;
  }

  TelegramAuthentication._fromBuilder(
    TelegramAuthenticationBuilder super.builder,
  ) : principal = builder._principal,
      super.fromBuilder();

  @override
  final TelegramUser principal;

  @override
  Object? get credentials => null;

  /// A builder of a changed copy, which stays a [TelegramAuthentication].
  @override
  TelegramAuthenticationBuilder toBuilder() =>
      TelegramAuthenticationBuilder._(this);
}

/// Builds a changed copy of a [TelegramAuthentication] (more
/// authorities); get one from [TelegramAuthentication.toBuilder].
final class TelegramAuthenticationBuilder
    extends AbstractAuthenticationBuilder<TelegramAuthenticationBuilder> {
  TelegramAuthenticationBuilder._(TelegramAuthentication super.token)
    : _principal = token.principal;

  TelegramUser _principal;

  /// The principal must be a [TelegramUser].
  @override
  TelegramAuthenticationBuilder principal(Object? principal) {
    if (principal is! TelegramUser) {
      throw ArgumentError.value(
        principal,
        'principal',
        'A TelegramAuthentication holds a TelegramUser',
      );
    }
    _principal = principal;
    return this;
  }

  /// A [TelegramAuthentication] has no credentials: `null` only.
  @override
  TelegramAuthenticationBuilder credentials(Object? credentials) {
    if (credentials != null) {
      throw ArgumentError.value(
        credentials,
        'credentials',
        'A TelegramAuthentication has no credentials',
      );
    }
    return this;
  }

  @override
  TelegramAuthentication build() => TelegramAuthentication._fromBuilder(this);
}
