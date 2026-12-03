import 'dart:async';

import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_routes.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_security_core/spring_security_core.dart';

const _log = SpringLog('spring.telegram.bot.security');

final RegExp _chatAdmin = RegExp(r'\bisChatAdmin\s*\(');

/// Makes the condition of a route's `from:` (its class's and its own,
/// both required): SpEL on the sender, read by the
/// [MethodSecurityExpressionHandler] as `@PreAuthorize`'s expressions
/// are (`hasRole('ADMIN')`, `isChatAdmin()`, `principal.id == 42`).
///
/// Each expression is parsed at the start, so a broken one stops it; it
/// is evaluated for each update the route would take, with the update's
/// authentication. A sender who does not meet it leaves the update to
/// the other routes. An expression that fails to evaluate counts as not
/// met (logged as a warning): a route never runs on a broken check.
final class SenderConditionFactory implements RouteConditionFactory {
  /// The factory, the expressions read by [expressions]; `isChatAdmin()`
  /// asks [directory] for the administrators first.
  const SenderConditionFactory(
    MethodSecurityExpressionHandler this.expressions,
    TelegramChatDirectory this.directory,
  );

  /// The factory without the bot's security
  /// (`spring.telegram.bot.security.enabled: false`): a `from:` stops the
  /// start, never runs a route for anyone.
  const SenderConditionFactory.missing() : expressions = null, directory = null;

  /// Reads and evaluates the expressions; `null` without the bot's
  /// security.
  final MethodSecurityExpressionHandler? expressions;

  /// Knows the administrators of a chat.
  final TelegramChatDirectory? directory;

  @override
  RouteCondition? create(
    RouteFilters filters,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    if (filters.from.isEmpty) {
      return null;
    }
    final expressions = this.expressions;
    final directory = this.directory;
    if (expressions == null || directory == null) {
      problems.add(
        '${endpoint.description}: from: (${filters.from.join(', ')}) needs '
        "the bot's security, which spring.telegram.bot.security.enabled: "
        'false leaves out of the build',
      );
      return null;
    }
    for (final text in filters.from) {
      try {
        expressions.parse(text);
      } on Object catch (error) {
        problems.add('${endpoint.description}: from: "$text": $error');
        return null;
      }
    }
    return _SenderCondition(
      filters.from,
      expressions,
      directory,
      MethodSignature(
        name: endpoint.description,
        declaringType: 'BotRoute',
        targetType: 'BotRoute',
      ),
      endpoint.description,
    );
  }
}

final class _SenderCondition implements RouteCondition {
  _SenderCondition(
    this.texts,
    this.expressions,
    this.directory,
    this.signature,
    this.description,
  ) : needsAdministrators = texts.any(_chatAdmin.hasMatch);

  final List<String> texts;
  final MethodSecurityExpressionHandler expressions;
  final TelegramChatDirectory directory;
  final MethodSignature signature;
  final String description;
  final bool needsAdministrators;

  @override
  Object get key => ('from', texts.join(' and '));

  @override
  FutureOr<bool> test(BotContext context) {
    if (needsAdministrators) {
      if (_administratorsToLoad(context, directory) case final chat?) {
        return directory
            .administrators(chat)
            .then((_) => _evaluate(), onError: _unloaded);
      }
    }
    return _evaluate();
  }

  bool _evaluate() {
    try {
      final root = expressions.createRoot(
        () => SecurityContextHolder.getContext().authentication,
      );
      final context = expressions.createEvaluationContext(
        root,
        signature,
        const [],
      );
      return texts.every((text) => expressions.evaluate(text, context));
    } on Object catch (error) {
      _log.warning('$description: from: is not met, it failed: $error');
      return false;
    }
  }

  bool _unloaded(Object error) {
    _log.warning(
      '$description: from: is not met, the administrators of the chat '
      'are unknown: $error',
    );
    return false;
  }
}

// The chat whose administrators an update needs and the directory does
// not hold yet: a group or a channel the sender wrote in.
int? _administratorsToLoad(
  BotContext context,
  TelegramChatDirectory directory,
) {
  final chat = context.chat;
  final from = context.from;
  if (chat == null ||
      from == null ||
      chat.type == 'private' ||
      _writesAsTheChat(context.message, chat)) {
    return null;
  }
  return directory.isAdministrator(chat.id, from.id) == null ? chat.id : null;
}

/// What the security expressions (`from:`, `@PreAuthorize`) know of
/// Telegram: the properties of a [TelegramUser] principal
/// (`principal.id`, `principal.username`, `principal.languageCode`...),
/// and `isChatAdmin()`: whether the sender of the update administers its
/// chat (the owner included, and an administrator who writes as the
/// group), from the administrators the [directory] holds (fetched for
/// `spring.telegram.bot.chats.admin-cache`). `false` in a private chat
/// and for an update without a sender.
///
/// The routes' `from:` and the handlers whose `@PreAuthorize` uses it
/// fetch the administrators first ([ChatAdministratorsPreload]); read
/// elsewhere (in a service a handler calls) before they are fetched, it
/// fails, so a check never passes by default.
///
/// The directory is asked for when an expression first runs: method
/// security is made before the other beans, and the Telegram client
/// must not be made with it.
final class TelegramSecurityExpressions
    implements SecurityExpressionContextCustomizer {
  /// The expressions of the directory [directory] returns.
  TelegramSecurityExpressions(TelegramChatDirectory Function() directory)
    : _directory = directory;

  final TelegramChatDirectory Function() _directory;

  /// Knows the administrators of a chat.
  late final TelegramChatDirectory directory = _directory();

  static final _user = FunctionPropertyAccessor<TelegramUser>(
    getters: {
      'id': (user) => user.id,
      'name': (user) => user.name,
      'firstName': (user) => user.firstName,
      'lastName': (user) => user.lastName,
      'username': (user) => user.username,
      'languageCode': (user) => user.languageCode,
      'isPremium': (user) => user.isPremium,
      'isBot': (user) => user.isBot,
    },
  );

  @override
  void customize(StandardEvaluationContext context) => context
    ..addPropertyAccessor(_user)
    ..addMethodResolver(_IsChatAdmin(this));
}

final class _IsChatAdmin implements MethodResolver {
  const _IsChatAdmin(this.expressions);

  final TelegramSecurityExpressions expressions;

  @override
  MethodExecutor? resolve(
    EvaluationContext context,
    Object target,
    String name,
    List<Object?> arguments,
  ) {
    if (target is! MethodSecurityExpressionRoot || name != 'isChatAdmin') {
      return null;
    }
    return (_, _, args) {
      if (args.isNotEmpty) {
        throw ArgumentError('isChatAdmin takes no arguments, got $args');
      }
      return _isChatAdmin(expressions.directory);
    };
  }
}

bool _isChatAdmin(TelegramChatDirectory directory) {
  final context = BotContext.current;
  if (context == null) {
    throw StateError(
      'isChatAdmin() is about the chat of a Telegram update, and no '
      'update is handled here',
    );
  }
  final chat = context.chat;
  final from = context.from;
  if (chat == null || from == null || chat.type == 'private') {
    return false;
  }
  if (_writesAsTheChat(context.message, chat)) {
    return true;
  }
  return directory.isAdministrator(chat.id, from.id) ??
      (throw StateError(
        'isChatAdmin(): the administrators of chat ${chat.id} are not '
        "fetched: it is read in a route's from: and in the @PreAuthorize "
        'of a bot handler, which fetch them',
      ));
}

// Only an administrator writes as the group itself (anonymously).
bool _writesAsTheChat(Message? message, Chat chat) =>
    message?.senderChat?.id == chat.id;

/// Fetches the administrators of the update's chat before a handler
/// whose security expressions (`@PreAuthorize`, `@PostAuthorize`,
/// `@PreFilter`, `@PostFilter`, on the method or its class) use
/// `isChatAdmin()`: those are evaluated without waiting.
final class ChatAdministratorsPreload with MessageHandlerInterceptor {
  /// The preload of [directory].
  ChatAdministratorsPreload(this.directory);

  /// Knows the administrators of a chat.
  final TelegramChatDirectory directory;

  final _uses = Expando<bool>();

  @override
  FutureOr<bool> preHandle(
    GenericMessage<Object?> message,
    MessageEndpoint endpoint,
  ) {
    final uses = _uses[endpoint] ??= [
      ...endpoint.annotations,
      ...endpoint.classAnnotations,
    ].map(_expressionOf).nonNulls.any(_chatAdmin.hasMatch);
    if (!uses) {
      return true;
    }
    final chat = _administratorsToLoad(BotContext.of(message), directory);
    if (chat == null) {
      return true;
    }
    return directory
        .administrators(chat)
        .then(
          (_) => true,
          onError: (Object error) {
            _log.warning(
              '${endpoint.description}: the administrators of chat $chat are '
              'unknown, isChatAdmin() fails: $error',
            );
            return true;
          },
        );
  }

  static String? _expressionOf(Object annotation) => switch (annotation) {
    PreAuthorize(:final value) ||
    PostAuthorize(:final value) ||
    PreFilter(:final value) ||
    PostFilter(:final value) => value,
    _ => null,
  };
}
