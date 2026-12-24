import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_messages.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_router.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_routes.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/bot/update_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_security_interceptor.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:spring_security_core/spring_security_core.dart'
    show MethodSecurityExpressionHandler;

/// The bot's handlers and the dispatcher that hands them the updates.
@Configuration()
class TelegramBotConfiguration {
  /// The handlers of the application's controllers and `BotRouter`s (in
  /// their order); its route compilers,
  /// filters, argument resolvers, return value handlers and interceptors
  /// (beans) come before the built-in ones, the update interceptors
  /// (the bot's security first) wrap each update. Without the bot's
  /// security (no `TelegramSecurityInterceptor`), a `from:` stops the
  /// start.
  @Bean()
  TelegramMessageHandler telegramMessageHandler(
    ConfigurableListableBeanFactory beanFactory,
    TelegramClient client,
    TelegramChatDirectory directory,
    MethodSecurityExpressionHandler expressions,
    TelegramSecurityInterceptor? security,
    Environment environment,
    List<BotRouter> routers,
    List<MessageRouteCompiler> routeCompilers,
    List<RouteConditionFactory> conditionFactories,
    List<MessageArgumentResolver> argumentResolvers,
    List<MessageReturnValueHandler> returnValueHandlers,
    List<MessageHandlerInterceptor> interceptors,
    List<UpdateInterceptor> updateInterceptors,
    ConversionService? conversionService,
    Validator? validator,
    GenericMessagingTemplate? messagingTemplate,
  ) => TelegramMessageHandler(
    beanFactory: beanFactory,
    client: client,
    directory: directory,
    expressions: security == null ? null : expressions,
    placeholders: environment.resolveRequiredPlaceholders,
    routers: routers,
    routeCompilers: routeCompilers,
    conditionFactories: conditionFactories,
    argumentResolvers: argumentResolvers,
    returnValueHandlers: returnValueHandlers,
    interceptors: interceptors,
    updateInterceptors: updateInterceptors,
    conversionService: conversionService,
    validator: validator,
    messagingTemplate: messagingTemplate,
  );

  /// The application's messages in the language of the update's sender.
  @Bean()
  BotMessages botMessages(MessageSource? messages) => BotMessages(messages);

  /// The dispatcher: `spring.telegram.bot.ordering`, `concurrency` and
  /// `media-group-window`.
  @Bean()
  UpdateDispatcher updateDispatcher(
    TelegramMessageHandler handler,
    TelegramBotProperties properties,
    ApplicationEventPublisher publisher,
  ) => UpdateDispatcher(
    handler,
    ordering: properties.ordering,
    concurrency: properties.concurrency,
    publisher: publisher,
    mediaGroupWindow: properties.mediaGroupWindow,
  );
}
