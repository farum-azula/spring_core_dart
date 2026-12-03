import 'package:spring_boot_actuator/spring_boot_actuator.dart'
    show AbstractHealthIndicator, HealthBuilder;
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';

/// The bot's health for the actuator (`telegram`): `UP` with its
/// `username` while Telegram answers `getMe` (asked at most once per
/// [identityTtl]); `DOWN` with the error when it does not (the token
/// revoked, Telegram out of reach). With a webhook, `getWebhookInfo`
/// adds the updates waiting (`pendingUpdateCount`) and the last delivery
/// error (`lastErrorDate`, `lastErrorMessage`), and the bot is `DOWN`
/// while updates wait and the last error is newer than
/// [webhookErrorWindow]. A bot without routes (it does not start) is
/// `UNKNOWN`.
///
/// ```json
/// {"status": "UP", "details": {"username": "notes_bot"}}
/// ```
///
/// `management.health.telegram.enabled=false` switches it off; out of
/// the build with it.
final class TelegramHealthIndicator extends AbstractHealthIndicator {
  /// The health of [handler]'s bot; [webhook]: its updates come by a
  /// webhook.
  TelegramHealthIndicator(
    this.handler, {
    this.webhook = false,
    this.identityTtl = const Duration(minutes: 1),
    this.webhookErrorWindow = const Duration(minutes: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super('Telegram health check failed');

  /// The bot's handlers (its client, its routes).
  final TelegramMessageHandler handler;

  /// Whether the updates come by a webhook.
  final bool webhook;

  /// How long an answer of `getMe` is kept.
  final Duration identityTtl;

  /// How recent a delivery error with updates waiting makes the bot
  /// `DOWN`.
  final Duration webhookErrorWindow;

  final DateTime Function() _now;

  BotFullInfo? _identity;
  DateTime? _identityAt;

  @override
  Future<void> doHealthCheck(HealthBuilder builder) async {
    if (handler.handler.handlers.isEmpty) {
      builder.unknown().withDetail('reason', 'the bot has no routes');
      return;
    }
    final me = await _me();
    builder.up().withDetail('username', me.username);
    if (!webhook) {
      return;
    }
    final info = await handler.client.getWebhookInfo();
    builder.withDetail('pendingUpdateCount', info.pendingUpdateCount);
    final last = info.lastErrorDate;
    if (last == null) {
      return;
    }
    final at = DateTime.fromMillisecondsSinceEpoch(last * 1000, isUtc: true);
    builder
      ..withDetail('lastErrorDate', at.toIso8601String())
      ..withDetail('lastErrorMessage', info.lastErrorMessage);
    if (info.pendingUpdateCount > 0 &&
        _now().difference(at) < webhookErrorWindow) {
      builder.down();
    }
  }

  Future<BotFullInfo> _me() async {
    final cached = _identity;
    final at = _identityAt;
    if (cached != null && at != null && _now().difference(at) < identityTtl) {
      return cached;
    }
    final me = await handler.client.getMe();
    _identity = me;
    _identityAt = _now();
    return me;
  }
}
