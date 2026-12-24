import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_arguments.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_returns.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_router.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_routes.dart';
import 'package:spring_boot_starter_telegram/src/bot/media_group.dart';
import 'package:spring_boot_starter_telegram/src/bot/update_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/ratelimit/bot_rate_limit_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/security/sender_conditions.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:spring_security_core/spring_security_core.dart'
    show MethodSecurityExpressionHandler;

const _log = SpringLog('spring.telegram.bot');

/// The bot's handlers: the methods of its `@BotController`s (and plain
/// `@Controller`s) with `@CommandMapping`, `@CallbackMapping`,
/// `@TextMapping`, `@UpdateMapping` or `@ChannelPostMapping`, called for
/// each update.
///
/// It is the messaging base's [MethodMessageHandler] with the bot's route
/// compilers, filters, argument resolvers and return value handlers (the
/// application's beans before them), and the empty answer to a press nobody
/// answered (a handler, an interceptor, or no route at all). What it does when
/// the container makes it, and the problems that stop the start, are the
/// base's.
///
/// Spring (Java): `SimpAnnotationMethodMessageHandler`, as the web's
/// router is `RequestMappingHandlerMapping`.
final class TelegramMessageHandler implements InitializingBean {
  /// The handlers of [beanFactory], answering through [client].
  ///
  /// [routers] add routes registered as functions, after the annotated
  /// ones; [directory] knows the chats the routes name (a new one by
  /// default),
  /// [expressions] reads their `from:` (`null` without the bot's
  /// security: a `from:` stops the start), [placeholders] resolves the
  /// `${...}` of their `channels:`, and [updateInterceptors] run around
  /// each update, the first outermost. [messagingTemplate] sends the
  /// results of the handlers with `@SendTo` destinations (the
  /// application's `GenericMessagingTemplate` bean; without one, such a
  /// handler stops the start).
  TelegramMessageHandler({
    required ConfigurableListableBeanFactory beanFactory,
    required TelegramClient client,
    String? botUsername,
    TelegramChatDirectory? directory,
    MethodSecurityExpressionHandler? expressions,
    String Function(String text)? placeholders,
    List<BotRouter> routers = const [],
    List<MessageRouteCompiler> routeCompilers = const [],
    List<RouteConditionFactory> conditionFactories = const [],
    List<MessageArgumentResolver> argumentResolvers = const [],
    List<MessageReturnValueHandler> returnValueHandlers = const [],
    List<MessageHandlerInterceptor> interceptors = const [],
    List<UpdateInterceptor> updateInterceptors = const [],
    ConversionService? conversionService,
    Validator? validator,
    GenericMessagingTemplate? messagingTemplate,
  }) : this._(
         beanFactory: beanFactory,
         client: client,
         botUsername: botUsername,
         directory: directory ?? TelegramChatDirectory(client),
         expressions: expressions,
         placeholders: placeholders,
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

  TelegramMessageHandler._({
    required ConfigurableListableBeanFactory beanFactory,
    required this.client,
    required this.botUsername,
    required this.directory,
    required MethodSecurityExpressionHandler? expressions,
    required String Function(String text)? placeholders,
    required List<BotRouter> routers,
    required List<MessageRouteCompiler> routeCompilers,
    required List<RouteConditionFactory> conditionFactories,
    required List<MessageArgumentResolver> argumentResolvers,
    required List<MessageReturnValueHandler> returnValueHandlers,
    required List<MessageHandlerInterceptor> interceptors,
    required List<UpdateInterceptor> updateInterceptors,
    required ConversionService? conversionService,
    required Validator? validator,
    required GenericMessagingTemplate? messagingTemplate,
  }) : updateInterceptors = List.unmodifiable(updateInterceptors),
       messageHandler = MethodMessageHandler(
         beanFactory: beanFactory,
         registrations: [
           for (final router in routers) ...router.registrations,
         ],
         routingKeyOf: _kindOf,
         acceptsMapping: _isBots,
         protocolAdviceTypes: const [BotControllerAdvice],
         routeCompilers: [
           ...routeCompilers,
           ..._compilers([
             ...conditionFactories,
             ...RouteConditionFactory.defaults(
               directory,
               placeholders: placeholders,
             ),
             switch (expressions) {
               final expressions? => SenderConditionFactory(
                 expressions,
                 directory,
               ),
               null => const SenderConditionFactory.missing(),
             },
           ]),
         ],
         argumentResolvers: [
           ...argumentResolvers,
           ...botArgumentResolvers(directory),
         ],
         returnValueHandlers: [
           ...returnValueHandlers,
           ...botReturnValueHandlers,
         ],
         // The empty answer of a press first, so its afterCompletion runs
         // last: the interceptors' answers (a denial's alert) before it.
         interceptors: [
           const CallbackAutoAnswer(),
           ...interceptors,
           if (!interceptors.any((i) => i is BotRateLimitInterceptor))
             const UnreadRateLimits(),
         ],
         conversionService: conversionService,
         validator: validator,
         messagingTemplate: messagingTemplate,
       );

  /// The kinds of update whose albums a route takes (`MediaGroup`): only
  /// theirs are collected.
  late final Set<UpdateKind> mediaGroupKinds = {
    for (final mapped in routes)
      if (mapped.route case BotRoute(:final kinds, :final routingKeys?)
          when routingKeys.contains(MediaGroup))
        ...kinds,
  };

  // The routing key of an update: its kind (the routes of other kinds are
  // never asked), or `MediaGroup` for an album.
  static Object? _kindOf(GenericMessage<Object?> message) {
    final context = BotContext.of(message);
    return context.mediaGroup == null ? context.kind : MediaGroup;
  }

  // The bot's mappings and the plain `@MessageMapping`s: another
  // protocol's kinds of mapping are its own handler's.
  static bool _isBots(MessageMapping mapping) =>
      mapping is BotMapping || mapping.runtimeType == MessageMapping;

  static List<MessageRouteCompiler> _compilers(
    List<RouteConditionFactory> factories,
  ) => [
    CommandRouteCompiler(factories),
    CallbackRouteCompiler(factories),
    TextRouteCompiler(factories),
    QueryRouteCompiler<InlineQueryMapping>(
      factories,
      kind: UpdateKind.inlineQuery,
      separator: '\n',
      name: '@InlineQueryMapping',
    ),
    QueryRouteCompiler<WidgetQueryMapping>(
      factories,
      kind: UpdateKind.widgetQuery,
      separator: ':',
      name: '@WidgetQueryMapping',
    ),
    UpdateRouteCompiler(factories),
    ChannelPostRouteCompiler(factories),
  ];

  /// The client the handlers answer through.
  final TelegramClient client;

  /// The bot's `@username`, to leave commands for other bots
  /// (`/note@other_bot`) alone; `null`: every command is the bot's.
  String? botUsername;

  /// The messaging base's handler, with the bot's chains: the engine
  /// that routes and calls.
  final MethodMessageHandler messageHandler;

  /// The bot's routes (each with its handler method), in the order they
  /// are asked.
  List<MappedMessageEndpoint> get routes => messageHandler.mappedEndpoints;

  /// Whether the bot has a route; without one there is no bot (no
  /// polling, no menu, nothing set at the start).
  bool get hasRoutes => routes.isNotEmpty;

  /// What the bot knows of the chats its routes name.
  final TelegramChatDirectory directory;

  /// Run around each update, the first outermost.
  final List<UpdateInterceptor> updateInterceptors;

  @override
  void afterPropertiesSet() => messageHandler.afterPropertiesSet();

  /// The update kinds to ask Telegram for (`allowed_updates`), in the
  /// Bot API's order: those the routes take and those the chat directory
  /// listens to; every kind when a fallback takes any.
  Set<UpdateKind> get updateKinds {
    final kinds = {...TelegramChatDirectory.observedKinds};
    for (final mapped in routes) {
      final route = mapped.route;
      if (route is BotRoute) {
        if (route.kinds.isEmpty) return {...UpdateKind.values};
        kinds.addAll(route.kinds);
      }
    }
    return {
      for (final kind in UpdateKind.values)
        if (kinds.contains(kind)) kind,
    };
  }

  /// Handles [update] in its zone (`BotContext.current`), through the
  /// [updateInterceptors]: `false` when no route takes it (logged at debug). A
  /// press nobody answered is answered empty, and an exception no
  /// `@MessageExceptionHandler` takes is thrown after that. [received] runs
  /// from when the update came (`BotContext.age`); from now without one. With
  /// [mediaGroup], [update] (its first message's) is the album's: only the
  /// routes of a `MediaGroup` take it.
  Future<bool> handleUpdate(
    Update update, {
    Stopwatch? received,
    MediaGroup? mediaGroup,
  }) {
    final message = botMessageOf(
      update,
      client,
      botUsername: botUsername,
      received: received,
      mediaGroup: mediaGroup,
    );
    final context = BotContext.of(message);
    Future<bool> proceed(int index) => index < updateInterceptors.length
        ? updateInterceptors[index].intercept(
            message,
            () => proceed(index + 1),
          )
        : _route(message, context);
    return context.runAsCurrent(() async {
      try {
        return await proceed(0);
      } finally {
        await const CallbackAutoAnswer().answer(context);
      }
    });
  }

  Future<bool> _route(
    GenericMessage<Object?> message,
    BotContext context,
  ) async {
    final handled = await messageHandler.handleMessage(message);
    if (!handled) {
      _log.debug(
        () =>
            'No route for update ${context.update.updateId} '
            '(${context.kind?.apiName ?? 'unknown kind'})',
      );
    }
    return handled;
  }
}
