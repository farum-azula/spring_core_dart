import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/observation/telegram_observations.dart';

/// The bot's observations, in the application's registry.
@Configuration()
class TelegramObservationConfiguration {
  /// `telegram.bot.updates`.
  @Bean()
  TelegramUpdateObservation telegramUpdateObservation(
    ObservationRegistry registry,
  ) => TelegramUpdateObservation(registry);

  /// `telegram.bot.api.calls`.
  @Bean()
  TelegramApiObservation telegramApiObservation(
    ObservationRegistry registry,
  ) => TelegramApiObservation(registry);
}
