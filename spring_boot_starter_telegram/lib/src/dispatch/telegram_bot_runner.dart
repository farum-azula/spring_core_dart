import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';
import 'package:spring_boot_starter_telegram/src/updates/update_source.dart';

const _log = SpringLog('spring.telegram.bot');

/// Starts the bot once the application started, when it has routes (an
/// application without a bot's routes starts no bot): asks who it is
/// (`getMe`: a wrong or missing token stops the start), tells the handlers its
/// username, resolves the chats the routes name (with
/// [resolveChatsAtStart]: a name that does not exist stops the start),
/// and starts the update source; stops the source when the application
/// stops, waiting for the updates being handled.
final class TelegramBotRunner
    implements ApplicationRunner, DisposableBean, Ordered {
  /// The runner of [source], delivering to [dispatcher].
  TelegramBotRunner(
    this.client,
    this.handler,
    this.dispatcher,
    this.source, {
    this.resolveChatsAtStart = true,
  });

  /// Whether the chats the routes name are resolved before the updates
  /// come (`spring.telegram.bot.chats.resolve-at-start`).
  final bool resolveChatsAtStart;

  /// The Bot API.
  final TelegramClient client;

  /// The bot's handlers.
  final TelegramMessageHandler handler;

  /// Hands the updates to the handlers.
  final UpdateDispatcher dispatcher;

  /// Brings the updates.
  final UpdateSource source;

  /// The order of the runner: before the command menu's and the
  /// application's runners, so the bot is known (or the start stopped)
  /// first.
  static const int runnerOrder = 0;

  var _started = false;

  @override
  int get order => runnerOrder;

  @override
  Future<void> run(ApplicationArguments arguments) async {
    if (handler.handler.handlers.isEmpty) {
      _log.debug(
        () =>
            'No route of a bot (@BotController, BotRouter): the bot does '
            'not start',
      );
      return;
    }
    final me = await client.getMe();
    handler.botUsername = me.username;
    if (resolveChatsAtStart) {
      await handler.directory.resolveExpected();
    }
    _started = true;
    await source.start(dispatcher.dispatch);
    _log.info('The bot @${me.username ?? me.id} receives updates');
  }

  // Nothing to wait for when the bot never started.
  @override
  FutureOr<void> destroy() => _started ? _stop() : null;

  Future<void> _stop() async {
    await source.stop();
    await dispatcher.idle;
  }
}
