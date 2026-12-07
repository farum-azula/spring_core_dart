import 'package:spring_boot_starter_telegram/src/api/telegram_api_exception.dart';
import 'package:spring_boot_starter_telegram/src/chats/known_chat.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';

/// Turns a chat named in the configuration (`channels:`) into the chat:
/// the resolvers are asked in order, the application's first, and the
/// first that knows the reference answers, as a chain of responsibility.
///
/// ```dart
/// // Channels named by a key of the application's own store.
/// @Component()
/// class StoredChannels implements TelegramChatResolver {
///   StoredChannels(this.store);
///
///   final ChannelStore store;
///
///   @override
///   Future<KnownChat?> resolve(String reference) async =>
///       switch (await store.idOf(reference)) {
///         final id? => KnownChat(id, type: 'channel'),
///         null => null,
///       };
/// }
/// ```
abstract interface class TelegramChatResolver {
  /// The chat [reference] names, or `null` when this resolver does not
  /// know it (the next one is asked). A reference this resolver owns but
  /// that names no chat throws a [TelegramChatNotFoundException].
  Future<KnownChat?> resolve(String reference);

  /// The built-in resolvers, after the application's: a number is the
  /// id, a `@username` is looked up with `getChat` (public chats only).
  static List<TelegramChatResolver> defaults(TelegramClient client) => [
    const _ById(),
    _ByUsername(client),
  ];
}

/// A chat named in the configuration does not exist, or the bot cannot
/// see it: the start stops.
final class TelegramChatNotFoundException implements Exception {
  /// The chat [reference] is not found; [cause] is Telegram's answer.
  TelegramChatNotFoundException(this.reference, [this.cause]);

  /// The reference, as configured.
  final String reference;

  /// What Telegram answered, when it was asked.
  final Object? cause;

  @override
  String toString() =>
      'TelegramChatNotFoundException: no chat $reference'
      '${cause == null ? '' : ' ($cause)'}';
}

final class _ById implements TelegramChatResolver {
  const _ById();

  @override
  Future<KnownChat?> resolve(String reference) async =>
      switch (int.tryParse(reference)) {
        final id? => KnownChat(id),
        null => null,
      };
}

final class _ByUsername implements TelegramChatResolver {
  const _ByUsername(this.client);

  final TelegramClient client;

  static final _syntax = RegExp(r'^@[A-Za-z][A-Za-z0-9_]{3,31}$');

  @override
  Future<KnownChat?> resolve(String reference) async {
    if (!_syntax.hasMatch(reference)) {
      return null;
    }
    try {
      return KnownChat.of(await client.getChat(chatId: reference));
    } on TelegramApiException catch (error) {
      if (error.errorCode == 400) {
        throw TelegramChatNotFoundException(reference, error.description);
      }
      rethrow;
    }
  }
}
