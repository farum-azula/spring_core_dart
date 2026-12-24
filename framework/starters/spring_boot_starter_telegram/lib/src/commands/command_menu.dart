import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_routes.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/telegram_bot_runner.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';

const _log = SpringLog('spring.telegram.bot.commands');

final RegExp _chatAdmin = RegExp(r'^\s*isChatAdmin\s*\(\s*\)\s*$');

/// Who sees a part of the menu, from the most general.
enum _Level { everyone, privateChats, groups, administrators, discussion }

/// A command of the menu: its levels, or the scope of one chat it was
/// given; its description (a text or a message key).
final class _Entry {
  _Entry(
    this.command,
    this.description, {
    this.levels = const {},
    this.scope,
    this.administrators = false,
    this.channels = const [],
    this.ephemeral = false,
  });

  final String command;
  final String description;
  final Set<_Level> levels;
  final BotCommandScope? scope;
  final bool administrators;
  final List<String> channels;
  final bool ephemeral;
}

/// The command menu of the bot's `@CommandMapping`s, set at the start
/// with `setMyCommands` where it differs from Telegram's (`getMyCommands`),
/// in each scope and language (`spring.telegram.bot.commands.*`).
///
/// A command's scope is the one it was given (the method's `scope`, else its
/// class's `commandScope`), else derived from its route: `chats:
/// [ChatType.private]` the private chats, `ChatType.group` the groups (with
/// `from: 'isChatAdmin()'` their administrators), both of them both lists, no
/// chats every chat. Telegram shows a user the first list set for them, so the
/// list of the private chats holds the commands of every chat too, the
/// administrators' those of the groups, and so on. Telegram has no scope for
/// the discussion groups: a command of `ChatType.discussion` (or of
/// `channels:`) goes into the menu of each discussion group when the bot first
/// sees it. A command whose `from:` is not `isChatAdmin()` stays out of the
/// menu (no scope says who meets it) unless it was given a scope; one without a
/// description stays out too.
///
/// A description in braces (`{commands.note}`) is a message key, read
/// from the message source in the default language and in each of
/// [languages]; a menu without keys is set once, for every language.
/// Telegram out of reach is a warning: the menu is not the bot.
final class CommandMenuRegistrar
    implements
        InitializingBean,
        ApplicationRunner,
        Ordered,
        ApplicationListener<TelegramUpdateEvent> {
  /// The menu of [handler]'s commands; [messages] reads the descriptions
  /// that are keys.
  CommandMenuRegistrar(
    this.handler, {
    this.messages,
    List<String> languages = const [],
  }) : languages = List.unmodifiable(languages);

  /// The bot's handlers, whose routes give the commands.
  final TelegramMessageHandler handler;

  /// Reads the descriptions that are message keys.
  final MessageSource? messages;

  /// The languages the menu is set for besides the default one.
  final List<String> languages;

  final _entries = <_Entry>[];
  final _discussionGroups = <int>{};
  var _keys = false;

  TelegramClient get _client => handler.client;
  TelegramChatDirectory get _directory => handler.directory;

  // The general scopes, each with the levels its list covers and the
  // level that makes it worth setting; a level of a scope given by name.
  static const List<(BotCommandScope, Set<_Level>, _Level)> _general = [
    (BotCommandScopeDefault(), {_Level.everyone}, _Level.everyone),
    (
      BotCommandScopeAllPrivateChats(),
      {_Level.everyone, _Level.privateChats},
      _Level.privateChats,
    ),
    (
      BotCommandScopeAllGroupChats(),
      {_Level.everyone, _Level.groups},
      _Level.groups,
    ),
    (
      BotCommandScopeAllChatAdministrators(),
      {_Level.everyone, _Level.groups, _Level.administrators},
      _Level.administrators,
    ),
  ];

  static final Map<String, _Level> _levelOfScope = {
    for (final (scope, _, own) in _general) scope.type: own,
  };

  /// The commands of the menu: the start stops on a description that is
  /// empty or longer than 256 characters in a language, a message key
  /// without a message source or without a message in a language, or more
  /// than 100 commands in one list.
  @override
  void afterPropertiesSet() {
    final routes = [...handler.routes]
      ..sort((a, b) => a.declarationIndex.compareTo(b.declarationIndex));
    for (final mapped in routes) {
      if (mapped.route case BotRoute(:final menu?)) {
        if (_entryOf(menu) case final entry?) {
          _entries.add(entry);
        }
      }
    }
    _keys = _entries.any((entry) => _isKey(entry.description));
    final problems = <String>[];
    for (final language in _languages) {
      for (final entry in _entries) {
        final text = _describe(entry, language, problems);
        if (text != null && (text.isEmpty || text.length > 256)) {
          problems.add(
            '/${entry.command}: its description'
            '${language.isEmpty ? '' : ' in $language'} has '
            '${text.length} characters (1 to 256)',
          );
        }
      }
    }
    for (final (scope, entries) in _lists()) {
      if (entries.length > 100) {
        problems.add('${scope.type}: ${entries.length} commands (at most 100)');
      }
    }
    if (problems.isNotEmpty) {
      throw StateError(
        'Invalid command menu:\n  - ${problems.join('\n  - ')}',
      );
    }
  }

  /// Right after the bot's runner: the token is known good by then.
  @override
  int get order => TelegramBotRunner.runnerOrder + 1;

  // Without a bot's routes there is no bot, and no menu to keep.
  @override
  Future<void> run(ApplicationArguments arguments) async {
    if (!handler.hasRoutes) {
      return;
    }
    await Future.wait([
      for (final (scope, entries) in _lists())
        for (final language in _languages) _sync(scope, language, entries),
    ]);
  }

  // The menu of a discussion group is set in the work this returns: the
  // multicaster hands it to the context's BackgroundWorkTracker, so a
  // function that answered the update does not lose it.
  @override
  Future<void> onApplicationEvent(TelegramUpdateEvent event) async {
    if (!_entries.any((entry) => entry.levels.contains(_Level.discussion))) {
      return;
    }
    final chat = event.update.message?.chat;
    if (chat == null ||
        chat.type != 'supergroup' ||
        !_discussionGroups.add(chat.id)) {
      return;
    }
    await _registerDiscussion(chat.id);
  }

  // The languages the menu is set in: `''` the default one.
  List<String> get _languages => ['', if (_keys) ...languages];

  _Entry? _entryOf(MenuCommand menu) {
    final description = menu.description;
    final command = menu.command.substring(1);
    if (description == null) {
      _log.debug(() => '${menu.command} is not in the menu: no description');
      return null;
    }
    if (menu.scope case final scope?) {
      return switch (_levelOfScope[scope.type]) {
        final level? => _Entry(
          command,
          description,
          levels: {level},
          ephemeral: menu.ephemeral,
        ),
        null => _Entry(
          command,
          description,
          scope: scope,
          ephemeral: menu.ephemeral,
        ),
      };
    }
    final filters = menu.filters;
    final administrators =
        filters.from.isNotEmpty && filters.from.every(_chatAdmin.hasMatch);
    if (filters.from.isNotEmpty && !administrators) {
      _log.info(
        '${menu.command} is not in the menu: no scope shows it only to '
        'whom from: (${filters.from.join(', ')}) lets in; give it a scope, '
        'or menu: false',
      );
      return null;
    }
    final levels = _levelsOf(filters.chats, filters.channels, administrators);
    return levels.isEmpty
        ? null
        : _Entry(
            command,
            description,
            levels: levels,
            administrators: administrators,
            channels: filters.channels.toList(),
            ephemeral: menu.ephemeral,
          );
  }

  // The lists a command of [chats] goes into: one per kind of chat (the
  // groups' covers the discussion groups, which are groups); none for
  // the private chats of a command for the administrators.
  static Set<_Level> _levelsOf(
    Set<ChatType> chats,
    Set<String> channels,
    bool administrators,
  ) {
    if (channels.isNotEmpty) {
      return {_Level.discussion};
    }
    if (chats.isEmpty) {
      return {if (administrators) _Level.administrators else _Level.everyone};
    }
    final group = chats.contains(ChatType.group);
    return {
      if (chats.contains(ChatType.private) && !administrators)
        _Level.privateChats,
      if (group && administrators)
        _Level.administrators
      else if (group)
        _Level.groups,
      if (chats.contains(ChatType.discussion) && !group) _Level.discussion,
    };
  }

  // Each scope set at the start, with its list: the general scopes (an
  // empty list where nothing of its own is, so Telegram's goes) and the
  // scopes of one chat the commands were given.
  List<(BotCommandScope, List<_Entry>)> _lists() {
    final ofOneChat = <String, (BotCommandScope, List<_Entry>)>{};
    for (final entry in _entries) {
      if (entry.scope case final scope?) {
        (ofOneChat[jsonEncode(scope.toJson())] ??= (scope, [])).$2.add(entry);
      }
    }
    return [
      for (final (scope, covered, own) in _general)
        (
          scope,
          _entries.any((entry) => entry.levels.contains(own))
              ? _unique([
                  for (final entry in _entries)
                    if (entry.levels.any(covered.contains)) entry,
                ])
              : const <_Entry>[],
        ),
      for (final (scope, entries) in ofOneChat.values)
        (scope, _unique(entries)),
    ];
  }

  static List<_Entry> _unique(List<_Entry> entries) {
    final seen = <String>{};
    return [
      for (final entry in entries)
        if (seen.add(entry.command)) entry,
    ];
  }

  static bool _isKey(String text) =>
      text.length > 2 && text.startsWith('{') && text.endsWith('}');

  String? _describe(_Entry entry, String language, List<String> problems) {
    final text = entry.description;
    if (!_isKey(text)) {
      return text;
    }
    final messages = this.messages;
    if (messages == null) {
      problems.add(
        '/${entry.command}: its description $text is a message key, and '
        'there is no message source',
      );
      return null;
    }
    final code = text.substring(1, text.length - 1);
    try {
      return messages.getMessage(
        code,
        locale: language.isEmpty ? null : language,
      );
    } on NoSuchMessageException {
      problems.add(
        '/${entry.command}: no message $code'
        '${language.isEmpty ? '' : ' in $language'}',
      );
      return null;
    }
  }

  // The menu of discussion group [id]: the groups' commands and its own,
  // and the administrators' with theirs.
  Future<void> _registerDiscussion(int id) async {
    try {
      final channel = (await _directory.chat(id))?.linkedChatId;
      if (channel == null) {
        return;
      }
      final own = <_Entry>[
        for (final entry in _entries)
          if (entry.levels.contains(_Level.discussion) &&
              await _ofChannel(entry, channel))
            entry,
      ];
      if (own.isEmpty) {
        return;
      }
      List<_Entry> of(Set<_Level> levels) => [
        for (final entry in _entries)
          if (entry.levels.any(levels.contains)) entry,
      ];
      final groups = of({_Level.everyone, _Level.groups});
      final administrators = of({_Level.administrators});
      final members = [
        for (final entry in own)
          if (!entry.administrators) entry,
      ];
      final ofAdministrators = own.length > members.length;
      for (final language in _languages) {
        if (members.isNotEmpty) {
          await _sync(
            BotCommandScopeChat(chatId: id),
            language,
            _unique([...groups, ...members]),
          );
        }
        if (ofAdministrators ||
            (members.isNotEmpty && administrators.isNotEmpty)) {
          await _sync(
            BotCommandScopeChatAdministrators(chatId: id),
            language,
            _unique([...groups, ...administrators, ...own]),
          );
        }
      }
    } on Object catch (error) {
      _discussionGroups.remove(id);
      _log.warning('The menu of discussion group $id is not set: $error');
    }
  }

  Future<bool> _ofChannel(_Entry entry, int channel) async {
    if (entry.channels.isEmpty) {
      return true;
    }
    for (final reference in entry.channels) {
      final known =
          _directory.resolved(reference) ?? await _directory.resolve(reference);
      if (known?.id == channel) {
        return true;
      }
    }
    return false;
  }

  // Sets [entries] as the list of [scope] in [language] when Telegram's
  // differs; an empty list deletes Telegram's.
  Future<void> _sync(
    BotCommandScope scope,
    String language,
    List<_Entry> entries,
  ) async {
    final languageCode = language.isEmpty ? null : language;
    final wanted = [
      for (final entry in entries)
        BotCommand(
          command: entry.command,
          description: _describe(entry, language, [])!,
          isEphemeral: entry.ephemeral ? true : null,
        ),
    ];
    try {
      final current = await _client.getMyCommands(
        scope: scope,
        languageCode: languageCode,
      );
      if (_same(current, wanted)) {
        return;
      }
      if (wanted.isEmpty) {
        await _client.deleteMyCommands(
          scope: scope,
          languageCode: languageCode,
        );
      } else {
        await _client.setMyCommands(
          commands: wanted,
          scope: scope,
          languageCode: languageCode,
        );
      }
      final listed = wanted.isEmpty
          ? 'none'
          : wanted.map((command) => '/${command.command}').join(' ');
      _log.info(
        'The menu of ${scope.type}'
        '${language.isEmpty ? '' : ' ($language)'}: $listed',
      );
    } on Object catch (error) {
      _log.warning('The menu of ${scope.type} is not set: $error');
    }
  }

  static bool _same(List<BotCommand> a, List<BotCommand> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i].command != b[i].command ||
          a[i].description != b[i].description ||
          (a[i].isEphemeral ?? false) != (b[i].isEphemeral ?? false)) {
        return false;
      }
    }
    return true;
  }
}
