/// Telegram bots for Spring for Dart.
///
/// The starter is being built: for now it has the Telegram Bot API as Dart
/// classes (every object and method, `fromJson` and `toJson`), the
/// client that calls it ([TelegramClient]), the spring-messaging base
/// its handlers are built on ([MethodMessageHandler],
/// `@MessageMapping`), bot controllers (`@BotController`,
/// `@CommandMapping`, ...), long polling and the webhook
/// ([WebhookUpdateSource]), the command menu, the bot's security
/// ([TelegramAuthentication], `from:`, `isChatAdmin()`) and the chat
/// directory ([TelegramChatDirectory]). What Telegram's bots can do, the
/// specification and the architecture are in its `docs/` folder.
///
/// It exports `spring_security_core` (for `@PreAuthorize`,
/// `@AuthenticationPrincipal()` and the rest) with its `User` hidden:
/// `User` here is the Bot API's.
library;

import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/messaging/method_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_boot_starter_telegram/src/updates/webhook/webhook_update_source.dart';

export 'package:spring_security_core/spring_security_core.dart' hide User;

export 'spring_gen/telegram_bot_api/telegram_bot_api.dart';
export 'src/a2ui/telegram_message_catalog.dart';
export 'src/api/formatting.dart';
export 'src/api/telegram_api_exception.dart';
export 'src/bot/bot_annotations.dart';
export 'src/bot/bot_context.dart' show BotCommandCall, BotContext;
export 'src/bot/bot_messages.dart';
export 'src/bot/bot_replies.dart';
export 'src/bot/bot_returns.dart' show CallbackAutoAnswer;
export 'src/bot/bot_router.dart';
export 'src/bot/bot_routes.dart';
export 'src/bot/media_group.dart';
export 'src/bot/telegram_message_handler.dart';
export 'src/bot/update_interceptor.dart';
export 'src/bot/webhook_reply.dart';
export 'src/chats/known_chat.dart';
export 'src/chats/telegram_chat_directory.dart';
export 'src/chats/telegram_chat_resolver.dart';
export 'src/client/bot_api_interceptor.dart';
export 'src/client/bot_api_transport.dart';
export 'src/client/bot_token.dart';
export 'src/client/http_bot_api_transport.dart';
export 'src/client/message_send_limiter.dart';
export 'src/client/telegram_bot_properties.dart';
export 'src/client/telegram_client.dart';
export 'src/client/telegram_error_classifier.dart';
export 'src/commands/command_menu.dart';
export 'src/dispatch/telegram_bot_runner.dart';
export 'src/dispatch/update_dispatcher.dart';
export 'src/health/telegram_health_indicator.dart';
export 'src/health/telegram_health_properties.dart';
export 'src/messaging/annotations.dart';
export 'src/messaging/argument_resolvers.dart';
export 'src/messaging/destination_pattern.dart';
export 'src/messaging/destination_route_compiler.dart';
export 'src/messaging/handler_contracts.dart';
export 'src/messaging/message.dart';
export 'src/messaging/messaging_exception.dart';
export 'src/messaging/method_message_handler.dart';
export 'src/mini_app/client/mini_app_client_configuration.dart'
    show miniAppExpiredMessageCode;
export 'src/mini_app/client/mini_app_events.dart';
export 'src/mini_app/client/mini_app_haptics.dart';
export 'src/mini_app/client/mini_app_init_data_interceptor.dart';
export 'src/mini_app/client/mini_app_limits.dart';
export 'src/mini_app/client/mini_app_links.dart';
export 'src/mini_app/client/mini_app_permissions.dart';
export 'src/mini_app/client/mini_app_popups.dart';
export 'src/mini_app/client/mini_app_start.dart';
export 'src/mini_app/client/mini_app_storages.dart';
export 'src/mini_app/client/mini_app_types.dart';
export 'src/mini_app/client/telegram_web_app.dart';
export 'src/mini_app/properties/telegram_mini_app_properties.dart';
export 'src/mini_app/server/mini_app_arguments.dart';
export 'src/mini_app/server/mini_app_authentication.dart';
export 'src/mini_app/server/mini_app_authentication_filter.dart';
export 'src/mini_app/server/mini_app_menu_button.dart';
export 'src/mini_app/server/telegram_init_data.dart';
export 'src/mini_app/server/telegram_init_data_verifier.dart';
export 'src/mini_app/server/telegram_mini_app.dart';
export 'src/observation/telegram_observations.dart';
export 'src/ratelimit/bot_rate_limit_interceptor.dart';
export 'src/ratelimit/bot_rate_limit_key.dart';
export 'src/security/security_arguments.dart';
export 'src/security/sender_conditions.dart';
export 'src/security/telegram_authentication.dart';
export 'src/security/telegram_authentication_converter.dart';
export 'src/security/telegram_scope.dart'
    show
        TelegramScopeRegistrar,
        TelegramScopes,
        TelegramUpdateScope,
        currentTelegramUser;
export 'src/security/telegram_security_interceptor.dart';
export 'src/security/telegram_user.dart';
export 'src/settings/bot_settings_registrar.dart';
export 'src/updates/polling/long_polling_update_source.dart';
export 'src/updates/update_source.dart';
export 'src/updates/webhook/webhook_update_source.dart';
