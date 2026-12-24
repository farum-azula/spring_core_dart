import 'dart:async';

import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_routes.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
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
///
/// An expression runs as the build compiled it into the handler's
/// `IntrospectedMethod` (or as a `BotRouter` route's `expressions:` give
/// it), through `MethodSecurityExpressionHandler.evaluateCall`: when the
/// compiled form throws or has none, the text is interpreted, and the
/// interpreter's answer (its error too) is final.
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
        'from: (${filters.from.join(', ')}) needs '
        "the bot's security, which spring.telegram.bot.security.enabled: "
        'false leaves out of the build',
      );
      return null;
    }
    for (final text in filters.from) {
      try {
        expressions.parse(text);
      } on Object catch (error) {
        problems.add('from: "$text": $error');
        return null;
      }
    }
    return _SenderCondition(
      filters.from,
      [for (final text in filters.from) _compiled(endpoint, text)],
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

// The compiled form of the `from:` [text] of [endpoint] (its class's or its
// mapping's), or `null`.
CompiledExpressionFunction? _compiled(MessageEndpoint endpoint, String text) {
  for (final annotation in [
    ...endpoint.classAnnotations,
    ...endpoint.annotations,
  ]) {
    final from = switch (annotation) {
      BotController(:final from) || BotMapping(:final from) => from,
      _ => null,
    };
    if (from == text) {
      if (endpoint.compiledExpression(annotation.runtimeType, 'from', text)
          case final compiled?) {
        return compiled.evaluate;
      }
    }
  }
  return null;
}

final class _SenderCondition implements RouteCondition {
  _SenderCondition(
    this.texts,
    this.compiled,
    this.expressions,
    this.directory,
    this.signature,
    this.description,
  ) : needsAdministrators = texts.any(_chatAdmin.hasMatch);

  final List<String> texts;
  // The compiled form of each of [texts], or null.
  final List<CompiledExpressionFunction?> compiled;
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
      for (final (index, text) in texts.indexed) {
        if (!expressions.evaluateCall(
          text,
          compiled[index],
          root,
          signature,
          const [],
        )) {
          return false;
        }
      }
      return true;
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

/// What expressions (`from:`, `@PreAuthorize`, a cache key, a query's
/// `:#{...}`) know of Telegram: the properties of a [TelegramUser]
/// principal (`principal.id`, `principal.username`,
/// `principal.languageCode`...), and the function `isChatAdmin()`:
/// whether the sender of the update administers its chat (the owner
/// included, and an administrator who writes as the group), from the
/// administrators the [directory] holds (fetched for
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
@SpelContributes(
  names: {'isChatAdmin'},
  members: {
    TelegramUser: {
      'id',
      'name',
      'firstName',
      'lastName',
      'username',
      'languageCode',
      'isPremium',
      'isBot',
    },
  },
)
final class TelegramEvaluationContextExtension
    extends EvaluationContextExtension {
  /// The extension of the directory [directory] returns.
  TelegramEvaluationContextExtension(
    TelegramChatDirectory Function() directory,
  ) : _directory = directory;

  final TelegramChatDirectory Function() _directory;

  /// Knows the administrators of a chat.
  late final TelegramChatDirectory directory = _directory();

  /// `telegram`.
  @override
  String get extensionId => 'telegram';

  /// `isChatAdmin()`.
  @override
  late final Map<String, Object> functions = {
    'isChatAdmin': () => _isChatAdmin(directory),
  };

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
  void customize(StandardEvaluationContext context) =>
      context.addPropertyAccessor(_user);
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
final class ChatAdministratorsPreload implements MessageHandlerInterceptor {
  /// The preload of [directory].
  const ChatAdministratorsPreload(this.directory);

  /// Knows the administrators of a chat.
  final TelegramChatDirectory directory;

  /// The preload before the calls of [endpoint] when its security
  /// expressions use `isChatAdmin()`; the others are left alone.
  @override
  MessageInterception? bind(MessageEndpoint endpoint, List<String> problems) {
    final usesChatAdmin = [
      ...endpoint.annotations,
      ...endpoint.classAnnotations,
    ].map(_expressionOf).nonNulls.any(_chatAdmin.hasMatch);
    return usesChatAdmin
        ? _AdministratorsPreloaded(directory, endpoint.description)
        : null;
  }

  static String? _expressionOf(Object annotation) => switch (annotation) {
    PreAuthorize(:final value) ||
    PostAuthorize(:final value) ||
    PreFilter(:final value) ||
    PostFilter(:final value) => value,
    _ => null,
  };
}

// The administrators of the update's chat, fetched before each call of
// one endpoint.
final class _AdministratorsPreloaded with MessageInterception {
  const _AdministratorsPreloaded(this._directory, this._endpoint);

  final TelegramChatDirectory _directory;
  final String _endpoint;

  @override
  FutureOr<bool> preHandle(GenericMessage<Object?> message) {
    final chat = _administratorsToLoad(BotContext.of(message), _directory);
    if (chat == null) {
      return true;
    }
    return _directory
        .administrators(chat)
        .then(
          (_) => true,
          onError: (Object error) {
            _log.warning(
              '$_endpoint: the administrators of chat $chat are unknown, '
              'isChatAdmin() fails: $error',
            );
            return true;
          },
        );
  }
}
