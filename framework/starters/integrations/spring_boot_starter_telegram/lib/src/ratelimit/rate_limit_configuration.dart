import 'package:spring_boot_starter_telegram/src/bot/bot_messages.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/ratelimit/bot_rate_limit_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/ratelimit/bot_rate_limit_key.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_security_interceptor.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// The limits of `@RateLimiter` on the bot's handlers.
@Configuration()
class TelegramRateLimitConfiguration {
  /// The interceptor: the application's `RateLimitStore` (else one in
  /// memory), its key resolvers before `user`, `chat` and `#{...}` (with
  /// the bot's security), `spring.telegram.bot.rate-limit.*`.
  @Bean()
  BotRateLimitInterceptor telegramRateLimitInterceptor(
    RateLimitStore? store,
    List<BotRateLimitKeyResolver> keys,
    BotMessages messages,
    TelegramBotProperties properties,
    Environment environment,
    MethodSecurityExpressionHandler expressions,
    TelegramSecurityInterceptor? security,
  ) => BotRateLimitInterceptor(
    store ??
        InMemoryRateLimitStore(
          maxEntries: properties.rateLimit.memoryMaxEntries,
        ),
    keys: [
      ...keys,
      const UserRateLimitKey(),
      const ChatRateLimitKey(),
      ExpressionRateLimitKey(security == null ? null : expressions),
    ],
    messages: messages,
    onStoreFailure: properties.rateLimit.onStoreFailure,
    placeholders: environment.resolveRequiredPlaceholders,
  );
}
