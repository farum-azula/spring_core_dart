import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/api/telegram_api_exception.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/updates/update_source.dart';

const _log = SpringLog('spring.telegram.bot');

/// Long polling: `getUpdates` in a loop, no public address needed.
///
/// - On start the webhook is deleted (pending updates kept unless
///   [dropPendingUpdates]).
/// - A batch's updates are delivered together; the next call confirms
///   them (`offset`) only once every one was handled, so a crash
///   re-delivers the batch.
/// - A `409` (another instance polls, or a webhook is set again) or a
///   `401` (the token was revoked) stops the loop with an error; any
///   other failure is retried after a pause that doubles up to 30 s.
/// - [stop] leaves a long poll in flight and waits for the delivered
///   updates.
final class LongPollingUpdateSource implements UpdateSource {
  /// Polling through [client]; [allowedUpdates] are asked for each call
  /// (`null`: Telegram's default kinds).
  LongPollingUpdateSource(
    this.client, {
    this.timeout = const Duration(seconds: 30),
    this.limit = 100,
    this.dropPendingUpdates = false,
    this.allowedUpdates,
    Future<void> Function(Duration)? wait,
  }) : _wait = wait ?? Future<void>.delayed;

  /// The Bot API.
  final TelegramClient client;

  /// How long a call waits for updates.
  final Duration timeout;

  /// The most updates a call brings (1–100).
  final int limit;

  /// Whether the updates waiting at start are dropped.
  final bool dropPendingUpdates;

  /// The kinds of update asked for; `null`: Telegram's default.
  final List<String>? Function()? allowedUpdates;

  final Future<void> Function(Duration) _wait;
  var _running = false;
  Future<void>? _delivering;
  Object? _failure;

  /// Whether the loop runs.
  bool get isRunning => _running;

  /// What stopped the loop by itself (a `409`, a `401`), if it did.
  Object? get failure => _failure;

  @override
  Future<void> start(Future<void> Function(Update update) deliver) async {
    await client.deleteWebhook(
      dropPendingUpdates: dropPendingUpdates ? true : null,
    );
    _running = true;
    unawaited(_loop(deliver));
  }

  @override
  Future<void> stop() async {
    _running = false;
    await _delivering;
  }

  Future<void> _loop(Future<void> Function(Update update) deliver) async {
    int? offset;
    var pause = const Duration(seconds: 1);
    while (_running) {
      final List<Update> updates;
      try {
        updates = await client.getUpdates(
          offset: offset,
          limit: limit,
          timeout: timeout.inSeconds,
          allowedUpdates: allowedUpdates?.call(),
        );
        pause = const Duration(seconds: 1);
      } on TelegramApiException catch (error) {
        if (error.errorCode == 409 || error.errorCode == 401) {
          _failure = error;
          _running = false;
          _log.error(
            'Long polling stopped: ${error.description} '
            '(${error.errorCode == 409 ? 'another instance polls, or a '
                      'webhook is set' : 'the token is no longer valid'})',
          );
          return;
        }
        _log.warning(
          'getUpdates failed, again in ${pause.inSeconds} s: $error',
        );
        await _wait(pause);
        pause = _doubled(pause);
        continue;
      } on Object catch (error) {
        _log.warning(
          'getUpdates failed, again in ${pause.inSeconds} s: $error',
        );
        await _wait(pause);
        pause = _doubled(pause);
        continue;
      }
      if (!_running || updates.isEmpty) {
        continue;
      }
      final delivering = Future.wait([for (final u in updates) deliver(u)]);
      _delivering = delivering;
      await delivering;
      offset = updates.last.updateId + 1;
    }
  }

  static Duration _doubled(Duration pause) {
    final doubled = pause * 2;
    return doubled > const Duration(seconds: 30)
        ? const Duration(seconds: 30)
        : doubled;
  }
}
