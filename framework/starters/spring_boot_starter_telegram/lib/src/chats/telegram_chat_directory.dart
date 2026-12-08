import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/chats/known_chat.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_resolver.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';

const _log = SpringLog('spring.telegram.bot.chats');

/// What the bot knows of chats: the chats the configuration names
/// (`channels:`, resolved once by the [TelegramChatResolver]s and kept by
/// id, so a renamed channel keeps its routes), what `getChat` told of a
/// chat (the channel of a discussion group, cached for [cacheTtl]), the
/// administrators of a chat (cached for [adminCache]) and the groups that
/// became supergroups.
///
/// It listens to the updates the bot handled ([TelegramUpdateEvent]) to
/// stay current without a restart: a `my_chat_member` (the bot added,
/// promoted, removed) forgets what it knew of the chat, a `chat_member`
/// its administrators, a `migrate_to_chat_id` moves a group to its new
/// id, and a username seen in an update renames the chat.
///
/// ```dart
/// // The channel a comment was written under.
/// final group = await directory.chat(message.chat.id);
/// final channel = group?.linkedChatId;
/// ```
final class TelegramChatDirectory
    implements ApplicationListener<TelegramUpdateEvent> {
  /// The directory of [client]'s chats; [resolvers] are asked before the
  /// built-in ones (an id, a `@username`).
  TelegramChatDirectory(
    this.client, {
    List<TelegramChatResolver> resolvers = const [],
    this.cacheTtl = const Duration(hours: 1),
    this.adminCache = const Duration(minutes: 1),
    DateTime Function()? clock,
  }) : resolvers = List.unmodifiable([
         ...resolvers,
         ...TelegramChatResolver.defaults(client),
       ]),
       _clock = clock ?? DateTime.now;

  /// The client that asks Telegram.
  final TelegramClient client;

  /// The resolvers of the chats the configuration names, in order.
  final List<TelegramChatResolver> resolvers;

  /// How long what `getChat` told is kept.
  final Duration cacheTtl;

  /// How long the administrators of a chat are kept.
  final Duration adminCache;

  final DateTime Function() _clock;

  final _expected = <String>{};
  final _references = <String, KnownChat>{};
  final _chats = <int, ({KnownChat? chat, DateTime at})>{};
  final _administrators = <int, ({Set<int> ids, DateTime at})>{};
  final _usernames = <String, int>{};
  final _migrated = <int, int>{};
  final _pending = <Object, Future<Object?>>{};

  late final List<void Function(Update update)> _observers = [
    _observeMigration,
    _observeMembership,
    _observeAdministrators,
    _observeUsernames,
  ];

  /// The kinds of update the directory listens to beyond the routes':
  /// the bot's own membership, so a chat it joins or leaves is current.
  static const Set<UpdateKind> observedKinds = {UpdateKind.myChatMember};

  /// Records that a route names [reference] (an id, a `@username`), to
  /// resolve it with [resolveExpected].
  void expect(String reference) => _expected.add(reference);

  /// Resolves every chat a route named: one that does not exist stops the
  /// start ([TelegramChatNotFoundException]); Telegram out of reach is a
  /// warning, and the reference is resolved when a route first needs it.
  Future<void> resolveExpected() async {
    for (final reference in _expected) {
      try {
        await resolve(reference);
      } on TelegramChatNotFoundException {
        rethrow;
      } on Object catch (error) {
        _log.warning(
          'The chat $reference is not resolved yet ($error); it is '
          'resolved when a route first needs it',
        );
      }
    }
  }

  /// The chat [reference] names, resolved once and then kept by its id;
  /// `null` when no resolver knows the reference.
  Future<KnownChat?> resolve(String reference) async {
    if (_references[reference] case final known?) {
      return known;
    }
    final found = await _once(('reference', reference), () async {
      for (final resolver in resolvers) {
        if (await resolver.resolve(reference) case final chat?) {
          return chat;
        }
      }
      return null;
    });
    if (found is KnownChat) {
      _references[reference] = found;
      _remember(found);
    }
    return found as KnownChat?;
  }

  /// The chat [reference] names when it was resolved already.
  KnownChat? resolved(String reference) => _references[reference];

  /// What `getChat` tells of chat [id], kept for [cacheTtl]; `null` when
  /// the bot cannot see it.
  Future<KnownChat?> chat(int id) async {
    final current = currentId(id);
    final cached = _chats[current];
    if (cached != null && _fresh(cached.at, cacheTtl)) {
      return cached.chat;
    }
    final chat = await _once(('chat', current), () async {
      try {
        return KnownChat.of(await client.getChat(chatId: current));
      } on Object catch (error) {
        _log.debug(() => 'getChat of $current failed: $error');
        return null;
      }
    });
    final known = chat as KnownChat?;
    _chats[current] = (chat: known, at: _clock());
    if (known != null) {
      _remember(known);
    }
    return known;
  }

  /// The chat known by [username] (without the `@`), when the bot met it.
  int? idOf(String username) => _usernames[username.toLowerCase()];

  /// The id of chat [id] now: a group that became a supergroup has a new
  /// one.
  int currentId(int id) => _migrated[id] ?? id;

  /// The ids of the administrators (the owner included) of chat [chatId],
  /// kept for [adminCache]; throws what Telegram answered when it cannot
  /// tell them.
  Future<Set<int>> administrators(int chatId) async {
    final current = currentId(chatId);
    final cached = _administrators[current];
    if (cached != null && _fresh(cached.at, adminCache)) {
      return cached.ids;
    }
    final ids = await _once(('administrators', current), () async {
      final members = await client.getChatAdministrators(
        chatId: current,
      );
      return {for (final member in members) ?_userIdOf(member)};
    }) as Set<int>?;
    if (ids == null) {
      throw StateError('No administrators of chat $current');
    }
    _administrators[current] = (ids: ids, at: _clock());
    return ids;
  }

  /// Whether user [userId] administers chat [chatId], from what
  /// [administrators] fetched; `null` when they are not fetched (or
  /// older than [adminCache]).
  bool? isAdministrator(int chatId, int userId) {
    final cached = _administrators[currentId(chatId)];
    if (cached == null || !_fresh(cached.at, adminCache)) {
      return null;
    }
    return cached.ids.contains(userId);
  }

  @override
  void onApplicationEvent(TelegramUpdateEvent event) {
    for (final observe in _observers) {
      observe(event.update);
    }
  }

  void _observeMigration(Update update) {
    final message = update.message;
    if (message == null) {
      return;
    }
    if (message.migrateToChatId case final to?) {
      _migrate(message.chat.id, to);
    }
    if (message.migrateFromChatId case final from?) {
      _migrate(from, message.chat.id);
    }
  }

  void _migrate(int from, int to) {
    _migrated[from] = to;
    _chats.remove(from);
    _administrators.remove(from);
    _log.debug(() => 'The group $from is the supergroup $to now');
  }

  void _observeMembership(Update update) {
    if (update.myChatMember case final change?) {
      _chats.remove(change.chat.id);
      _administrators.remove(change.chat.id);
    }
  }

  void _observeAdministrators(Update update) {
    if (update.chatMember case final change?) {
      _administrators.remove(change.chat.id);
    }
  }

  void _observeUsernames(Update update) {
    final message =
        update.message ??
        update.channelPost ??
        update.editedMessage ??
        update.editedChannelPost;
    for (final chat in [?message?.chat, ?message?.senderChat]) {
      final username = chat.username;
      final cached = _chats[chat.id];
      if (cached?.chat case final known? when known.username != username) {
        _chats[chat.id] = (chat: known.withUsername(username), at: cached!.at);
      }
      if (username != null) {
        _usernames[username.toLowerCase()] = chat.id;
      }
    }
  }

  void _remember(KnownChat chat) {
    if (chat.username case final username?) {
      _usernames[username.toLowerCase()] = chat.id;
    }
  }

  bool _fresh(DateTime at, Duration ttl) => _clock().difference(at) < ttl;

  // One call to Telegram for one key at a time: the updates that need it
  // meanwhile wait for the same answer. (The removal returns nothing:
  // `whenComplete` would wait for the future it returned, this one.)
  Future<Object?> _once(Object key, Future<Object?> Function() load) =>
      _pending[key] ??= load().whenComplete(
        () => _pending.remove(key)?.ignore(),
      );

  static int? _userIdOf(ChatMember member) => switch (member) {
    ChatMemberOwner(:final user) => user.id,
    ChatMemberAdministrator(:final user) => user.id,
    _ => null,
  };
}
