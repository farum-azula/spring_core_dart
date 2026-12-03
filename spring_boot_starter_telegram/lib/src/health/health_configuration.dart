import 'package:spring_boot_actuator/spring_boot_actuator.dart'
    show ConditionalOnEnabledHealthIndicator, HealthContributor;
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/health/telegram_health_indicator.dart';
import 'package:spring_boot_starter_telegram/src/health/telegram_health_properties.dart';
import 'package:spring_boot_starter_telegram/src/updates/update_source.dart';
import 'package:spring_boot_starter_telegram/src/updates/webhook/webhook_update_source.dart';

/// The bot's health.
@Configuration()
class TelegramHealthConfiguration {
  /// The actuator's `telegram`, unless
  /// `management.health.telegram.enabled=false`.
  @Bean()
  @ConditionalOnEnabledHealthIndicator('telegram')
  HealthContributor telegramHealthContributor(
    TelegramMessageHandler handler,
    UpdateSource? source,
    TelegramHealthProperties properties,
  ) => TelegramHealthIndicator(
    handler,
    webhook: source is WebhookUpdateSource,
    identityTtl: properties.identityTtl,
    webhookErrorWindow: properties.webhookErrorWindow,
  );
}
