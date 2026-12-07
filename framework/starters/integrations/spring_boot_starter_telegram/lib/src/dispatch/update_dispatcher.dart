import 'dart:async';
import 'dart:collection';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/media_group.dart';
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
///
/// The parts of an album a route takes (`MediaGroup`, of the kinds in
/// `TelegramMessageHandler.mediaGroupKinds`) are collected until none
/// came for [mediaGroupWindow], in memory: each part's future completes
/// once it is collected (so the source fetches the next parts), and the
/// album, holding its chat's place from its first part, is handled once,
/// apart from the request that brought it. An album no route takes goes
/// as its messages, one by one.
final class UpdateDispatcher {
  /// The dispatcher of [handler].
  UpdateDispatcher(
    this.handler, {
    this.ordering = UpdateOrdering.perChat,
    this.concurrency = 64,
    this.publisher,
    this.mediaGroupWindow = const Duration(milliseconds: 500),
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

  /// How long an album's parts are waited for after the last one came.
  final Duration mediaGroupWindow;

  final _albums = <String, _Album>{};

  final _tails = <Object, Future<void>>{};
  final _waiting = Queue<Completer<void>>();
  final _running = <Future<void>>{};
  var _active = 0;

  /// Handles [update]: completes when it was handled, or failed (a part
  /// of an album: when it was collected).
  Future<void> dispatch(Update update) {
    final received = Stopwatch()..start();
    final part = _albumPart(update);
    if (part == null) {
      return _enqueue(update, received, null);
    }
    final key = '${part.chat.id} ${part.mediaGroupId}';
    final collecting = _albums[key];
    if (collecting != null) {
      collecting.add(update, part);
      return Future.value();
    }
    final album = _Album(update, part, mediaGroupWindow, () {
      _albums.remove(key);
    });
    _albums[key] = album;
    // Apart from the zone of the request that brought the first part
    // (a webhook's, whose response is gone by then).
    Zone.root.run(() => _enqueue(update, received, album)).ignore();
    return Future.value();
  }

  // The message of [update] when it is a part of an album a route takes.
  Message? _albumPart(Update update) {
    final kinds = handler.mediaGroupKinds;
    if (kinds.isEmpty) {
      return null;
    }
    final kind = UpdateKind.of(update);
    if (kind == null || !kinds.contains(kind)) {
      return null;
    }
    final payload = kind.payloadOf(update);
    return payload is Message && payload.mediaGroupId != null ? payload : null;
  }

  Future<void> _enqueue(Update update, Stopwatch received, _Album? album) {
    final key = ordering == UpdateOrdering.perChat
        ? orderingKeyOf(update)
        : null;
    final previous = key == null ? null : _tails[key];
    final done = _run(previous, update, received, album);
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

  Future<void> _run(
    Future<void>? previous,
    Update update,
    Stopwatch received,
    _Album? album,
  ) async {
    if (previous != null) {
      await previous;
    }
    if (album != null) {
      await album.collected;
    }
    if (_active >= concurrency) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _active++;
    try {
      if (album == null) {
        await _handle(update, received);
      } else {
        await _handleAlbum(album, received);
      }
    } finally {
      _active--;
      if (_waiting.isNotEmpty) {
        _waiting.removeFirst().complete();
      }
    }
  }

  Future<void> _handleAlbum(_Album album, Stopwatch received) async {
    final group = MediaGroup(album.id, album.messages);
    final first = album.updates[album.messages.indexOf(group.messages.first)];
    var handled = true;
    try {
      handled = await handler.handleUpdate(
        first,
        received: received,
        mediaGroup: group,
      );
    } on Object catch (error, stack) {
      _failed(first, error, stack);
    }
    for (final update in album.updates) {
      if (handled) {
        publisher?.publishEvent(TelegramUpdateEvent(update));
      } else {
        await _handle(update, received);
      }
    }
  }

  Future<void> _handle(Update update, Stopwatch received) async {
    try {
      await handler.handleUpdate(update, received: received);
    } on Object catch (error, stack) {
      _failed(update, error, stack);
    }
    publisher?.publishEvent(TelegramUpdateEvent(update));
  }

  void _failed(Update update, Object error, StackTrace stack) {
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
}

// An album being collected: its parts, in the order they came, until none
// came for the window.
final class _Album {
  _Album(Update update, Message part, this.window, this.onCollected)
    : id = part.mediaGroupId! {
    add(update, part);
  }

  final String id;
  final Duration window;
  final void Function() onCollected;
  final updates = <Update>[];
  final messages = <Message>[];
  final _collected = Completer<void>();
  Timer? _timer;

  /// Completes when the window passed without a part.
  Future<void> get collected => _collected.future;

  void add(Update update, Message part) {
    updates.add(update);
    messages.add(part);
    _timer?.cancel();
    _timer = Zone.root.createTimer(window, () {
      onCollected();
      _collected.complete();
    });
  }
}
