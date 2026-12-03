import 'dart:async';
import 'dart:collection';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';

const _log = SpringLog('spring.telegram.bot');

/// How the updates of one chat are handled.
enum UpdateOrdering {
  /// One after the other, in the order they came; chats in parallel.
  perChat,

  /// As they come, in parallel.
  none,
}

/// An update the bot handled, published after it, for listeners that
/// only observe (`@EventListener`).
final class TelegramUpdateEvent {
  /// The event of [update].
  TelegramUpdateEvent(this.update) : kind = UpdateKind.of(update);

  /// The update.
  final Update update;

  /// Its kind; `null` for a kind newer than the model.
  final UpdateKind? kind;

  /// Its kind's payload (a `Message`, a `CallbackQuery`, ...).
  Object? get payload => kind?.payloadOf(update);
}

/// Hands each update to the bot's handlers: one chat's updates in order
/// ([UpdateOrdering.perChat]), chats in parallel up to [concurrency]; a
/// failure no exception handler took is logged with the update's id, kind
/// and chat (never its text); then [TelegramUpdateEvent] is published.
/// The future of [dispatch] completes when the update was handled or
/// failed: an update source confirms it then.
final class UpdateDispatcher {
  /// The dispatcher of [handler].
  UpdateDispatcher(
    this.handler, {
    this.ordering = UpdateOrdering.perChat,
    this.concurrency = 64,
    this.publisher,
  }) {
    if (concurrency < 1) {
      throw ArgumentError.value(concurrency, 'concurrency');
    }
  }

  /// The bot's handlers.
  final TelegramMessageHandler handler;

  /// How one chat's updates are handled.
  final UpdateOrdering ordering;

  /// The most updates handled at once.
  final int concurrency;

  /// Publishes [TelegramUpdateEvent]; `null`: none is published.
  final ApplicationEventPublisher? publisher;

  final _tails = <Object, Future<void>>{};
  final _waiting = Queue<Completer<void>>();
  final _running = <Future<void>>{};
  var _active = 0;

  /// Handles [update]: completes when it was handled, or failed.
  Future<void> dispatch(Update update) {
    final key = ordering == UpdateOrdering.perChat
        ? orderingKeyOf(update)
        : null;
    final previous = key == null ? null : _tails[key];
    final done = _run(previous, update);
    _running.add(done);
    unawaited(done.whenComplete(() => _running.remove(done)));
    if (key != null) {
      _tails[key] = done;
      unawaited(
        done.whenComplete(() {
          if (identical(_tails[key], done)) {
            _tails.remove(key)?.ignore();
          }
        }),
      );
    }
    return done;
  }

  /// Completes when every update dispatched so far was handled.
  Future<void> get idle => Future.wait([..._running]);

  Future<void> _run(Future<void>? previous, Update update) async {
    if (previous != null) {
      await previous;
    }
    if (_active >= concurrency) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _active++;
    try {
      await _handle(update);
    } finally {
      _active--;
      if (_waiting.isNotEmpty) {
        _waiting.removeFirst().complete();
      }
    }
  }

  Future<void> _handle(Update update) async {
    try {
      await handler.handleUpdate(update);
    } on Object catch (error, stack) {
      _log.error(
        'The update ${update.updateId} '
        '(${UpdateKind.of(update)?.apiName ?? 'unknown kind'}'
        '${switch (orderingKeyOf(update)) {
          final key? => ', chat $key',
          null => '',
        }}) failed',
        error: error,
        stackTrace: stack,
      );
    }
    publisher?.publishEvent(TelegramUpdateEvent(update));
  }
}
