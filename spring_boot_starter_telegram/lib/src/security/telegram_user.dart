import 'package:spring_boot_dart/spring_boot_dart.dart' show Principal;
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// The Telegram user an update came from: the principal of its
/// `TelegramAuthentication`, a handler's `@AuthenticationPrincipal()`
/// parameter, and the `telegramUser` bean of the update's scope.
///
/// [name] is the id: it never changes, unlike the `@username`.
///
/// ```dart
/// @CommandMapping('/whoami')
/// String whoami(@AuthenticationPrincipal() TelegramUser user) =>
///     'You are ${user.firstName} (${user.id})';
/// ```
class TelegramUser implements Principal {
  /// A user of [id].
  const TelegramUser({
    required this.id,
    required this.firstName,
    this.lastName,
    this.username,
    this.languageCode,
    this.isPremium = false,
    this.isBot = false,
  });

  /// The sender of an update, as the Bot API's [user].
  TelegramUser.of(User user)
    : this(
        id: user.id,
        firstName: user.firstName,
        lastName: user.lastName,
        username: user.username,
        languageCode: user.languageCode,
        isPremium: user.isPremium ?? false,
        isBot: user.isBot,
      );

  /// The user's id.
  final int id;

  /// Their first name.
  final String firstName;

  /// Their last name, when they gave one.
  final String? lastName;

  /// Their `@username` without the `@`, when they have one.
  final String? username;

  /// The IETF language tag of their client (`en`, `pt-br`), when known.
  final String? languageCode;

  /// Whether they have Telegram Premium.
  final bool isPremium;

  /// Whether the user is a bot.
  final bool isBot;

  /// The id, as text.
  @override
  String get name => '$id';

  @override
  bool operator ==(Object other) => other is TelegramUser && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'TelegramUser($id${username == null ? '' : ', @$username'})';
}
