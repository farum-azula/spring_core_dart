import 'dart:async';

import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// Decides the authentication an update runs with: the converters are
/// asked in order, the application's first, and the first that answers
/// decides, as a chain of responsibility. When none does (a channel post
/// has no sender) the update runs anonymous.
///
/// The built-in one makes a [TelegramAuthentication] of the sender with
/// the authorities of the [TelegramAuthoritiesMapper]s; an application's
/// converter may load its own user instead.
///
/// ```dart
/// // Blocked users run anonymous: from: and @PreAuthorize refuse them.
/// @Component()
/// @Order(0)
/// class Blocked implements TelegramAuthenticationConverter {
///   Blocked(this.blocklist);
///
///   final Blocklist blocklist;
///
///   @override
///   Future<Authentication?> convert(BotContext context) async {
///     final from = context.from;
///     return from != null && await blocklist.contains(from.id)
///         ? AnonymousAuthenticationToken('blocked', 'blocked', [
///             SimpleGrantedAuthority('ROLE_ANONYMOUS'),
///           ])
///         : null;
///   }
/// }
/// ```
abstract interface class TelegramAuthenticationConverter {
  /// The authentication of the update of [context], or `null` to let the
  /// next converter decide.
  FutureOr<Authentication?> convert(BotContext context);
}

/// Gives the sender of an update authorities: every mapper adds its own
/// to the sender's [TelegramAuthentication].
///
/// The built-in ones give `ROLE_USER` to every sender and `ROLE_ADMIN` to
/// the ids of `spring.telegram.bot.admins` (with the prefix of a
/// `GrantedAuthorityDefaults` bean, `ROLE_` by default).
///
/// ```dart
/// // Moderators from the application's store.
/// @Component()
/// class Moderators implements TelegramAuthoritiesMapper {
///   Moderators(this.store);
///
///   final ModeratorStore store;
///
///   @override
///   Future<Iterable<GrantedAuthority>> authoritiesOf(
///     TelegramUser user,
///     BotContext? context,
///   ) async => [
///     if (await store.isModerator(user.id))
///       SimpleGrantedAuthority('ROLE_MODERATOR'),
///   ];
/// }
/// ```
abstract interface class TelegramAuthoritiesMapper {
  /// The authorities [user] gets for the update of [context]; [context]
  /// is `null` for a request of the Mini App.
  FutureOr<Iterable<GrantedAuthority>> authoritiesOf(
    TelegramUser user,
    BotContext? context,
  );

  /// The built-in mappers: `<prefix>USER` for every sender, `<prefix>ADMIN`
  /// for [admins].
  static List<TelegramAuthoritiesMapper> defaults({
    Set<int> admins = const {},
    String rolePrefix = 'ROLE_',
  }) => [
    _Everyone(SimpleGrantedAuthority('${rolePrefix}USER')),
    if (admins.isNotEmpty)
      _Admins(admins, SimpleGrantedAuthority('${rolePrefix}ADMIN')),
  ];
}

/// The built-in converter: the sender of the update, a
/// [TelegramAuthentication] with the authorities of [mappers]; `null`
/// for an update without a sender.
final class SenderAuthenticationConverter
    implements TelegramAuthenticationConverter {
  /// The converter, the authorities given by [mappers].
  SenderAuthenticationConverter(List<TelegramAuthoritiesMapper> mappers)
    : mappers = List.unmodifiable(mappers);

  /// The mappers, in order; each adds its own authorities.
  final List<TelegramAuthoritiesMapper> mappers;

  @override
  Future<Authentication?> convert(BotContext context) async {
    final from = context.from;
    return from == null
        ? null
        : await authenticate(TelegramUser.of(from), context);
  }

  /// The authentication of [user], with the authorities of the [mappers]
  /// for the update of [context] (`null` for a Mini App's request).
  Future<TelegramAuthentication> authenticate(
    TelegramUser user, [
    BotContext? context,
  ]) async {
    final authorities = <GrantedAuthority>{};
    for (final mapper in mappers) {
      authorities.addAll(await mapper.authoritiesOf(user, context));
    }
    return TelegramAuthentication(user, authorities);
  }
}

final class _Everyone implements TelegramAuthoritiesMapper {
  const _Everyone(this.authority);

  final GrantedAuthority authority;

  @override
  Iterable<GrantedAuthority> authoritiesOf(
    TelegramUser user,
    BotContext? context,
  ) => [authority];
}

final class _Admins implements TelegramAuthoritiesMapper {
  const _Admins(this.ids, this.authority);

  final Set<int> ids;
  final GrantedAuthority authority;

  @override
  Iterable<GrantedAuthority> authoritiesOf(
    TelegramUser user,
    BotContext? context,
  ) => [if (ids.contains(user.id)) authority];
}
