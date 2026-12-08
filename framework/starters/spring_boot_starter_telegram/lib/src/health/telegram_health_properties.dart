import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The bot's health for the actuator: `management.health.telegram.*`.
@ConfigurationProperties('management.health.telegram')
class TelegramHealthProperties {
  /// Whether the `telegram` health is on: `false` leaves it out of the
  /// build too.
  bool enabled = true;

  /// How long an answer of `getMe` is kept between checks.
  Duration identityTtl = const Duration(minutes: 1);

  /// How recent a webhook's delivery error with updates waiting makes the
  /// bot `DOWN`.
  Duration webhookErrorWindow = const Duration(minutes: 5);
}
