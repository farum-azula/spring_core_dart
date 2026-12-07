import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// Who an update is counted as under a `@RateLimiter`'s `key`, on a
/// bot's handler: the resolvers are asked in order ([supports]); the
/// first that knows a key resolves it. The application's beans come
/// first, then the built-in ones: `user` (the sender), `chat` and
/// `#{...}` (a SpEL expression over the sender's authentication, with
/// the bot's security).
///
/// ```dart
/// // `key: topic` counts each topic of a forum apart.
/// @Component()
/// class TopicKeyResolver implements BotRateLimitKeyResolver {
///   @override
///   bool supports(String key) => key == 'topic';
///
///   @override
///   void validate(String key, MessageEndpoint endpoint) {}
///
///   @override
///   String? resolve(String key, BotContext context) =>
///       switch (context.message?.messageThreadId) {
///         final topic? => 'topic:${context.chat?.id}:$topic',
///         null => null,
///       };
/// }
/// ```
abstract interface class BotRateLimitKeyResolver {
  /// Whether this resolver knows the key [key].
  bool supports(String key);

  /// Checks [key] on [endpoint] at the start: throws a [StateError] that
  /// stops it when the key cannot work there.
  void validate(String key, MessageEndpoint endpoint);

  /// Who the update of [context] is counted as under [key]; `null`: it
  /// is not counted (it has no such subject).
  String? resolve(String key, BotContext context);
}

/// `user`: the update's sender (its chat without one, a channel's post).
final class UserRateLimitKey implements BotRateLimitKeyResolver {
  /// The resolver.
  const UserRateLimitKey();

  /// The key.
  static const String key = 'user';

  @override
  bool supports(String key) => key == UserRateLimitKey.key;

  @override
  void validate(String key, MessageEndpoint endpoint) {}

  @override
  String? resolve(String key, BotContext context) => switch (context) {
    BotContext(from: final from?) => 'user:${from.id}',
    BotContext(chat: final chat?) => 'chat:${chat.id}',
    _ => null,
  };
}

/// `chat`: the update's chat, all its members together.
final class ChatRateLimitKey implements BotRateLimitKeyResolver {
  /// The resolver.
  const ChatRateLimitKey();

  @override
  bool supports(String key) => key == 'chat';

  @override
  void validate(String key, MessageEndpoint endpoint) {}

  @override
  String? resolve(String key, BotContext context) => switch (context.chat) {
    final chat? => 'chat:${chat.id}',
    null => null,
  };
}

/// `#{...}`: a SpEL expression over the sender's authentication
/// (`authentication`, `principal`), read by [expressions]; `null` without
/// the bot's security, where such a key stops the start.
final class ExpressionRateLimitKey implements BotRateLimitKeyResolver {
  /// The resolver of [expressions].
  const ExpressionRateLimitKey(this.expressions);

  /// Reads and evaluates the expressions.
  final MethodSecurityExpressionHandler? expressions;

  static const _signature = MethodSignature(
    name: 'key',
    declaringType: 'RateLimiter',
    targetType: 'RateLimiter',
  );

  @override
  bool supports(String key) => key.startsWith('#{') && key.endsWith('}');

  @override
  void validate(String key, MessageEndpoint endpoint) {
    final expressions = this.expressions;
    if (expressions == null) {
      throw StateError(
        '${endpoint.description}: @RateLimiter(key: $key) needs the '
        "bot's security (spring.telegram.bot.security.enabled)",
      );
    }
    expressions.parse(_text(key));
  }

  @override
  String? resolve(String key, BotContext context) {
    final expressions = this.expressions!;
    final root = expressions.createRoot(
      () => SecurityContextHolder.getContext().authentication,
    );
    final value = expressions
        .parse(_text(key))
        .getValue(
          expressions.createEvaluationContext(root, _signature, const []),
        );
    final text = value?.toString() ?? '';
    return text.isEmpty ? null : 'key:$text';
  }

  static String _text(String key) => key.substring(2, key.length - 1);
}
