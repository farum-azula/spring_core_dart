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

/// How the build compiles the `#{...}` of a `@RateLimiter`'s `key` on a
/// bot's handler (or its class): an expression about the sender, whose
/// root is the `MethodSecurityExpressionRoot` of the update, as
/// `@PreAuthorize`'s without the arguments. The generator reads it; the
/// compiled expression goes into the handler's `IntrospectedMethod`, where
/// the interceptor finds it ([ExpressionRateLimitKey.resolveCompiled]).
const SpelAttribute botRateLimitKeyExpressions = SpelAttribute(
  root: MethodSecurityExpressionRoot,
  arguments: false,
  form: SpelForm.template,
  extendedBy: [EvaluationContextExtension],
);

/// `#{...}`: a SpEL expression over the sender's authentication
/// (`authentication`, `principal`), read by [expressions]; `null` without
/// the bot's security, where such a key stops the start.
///
/// The build compiles the key of a `@RateLimiter` on a handler
/// ([botRateLimitKeyExpressions]); [resolveCompiled] runs that function
/// instead of interpreting the text, and interprets the text when it
/// throws.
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
    return _subject(_interpret(key, root, null));
  }

  /// The compiled expression of [key] among those [find] gives by their
  /// text (the key without `#{` and `}`), or `null`.
  CompiledExpressionFunction? compiledKey(
    String key,
    CompiledExpression? Function(String expression) find,
  ) => find(_text(key).trim())?.evaluate;

  /// Who the update of [context] is counted as under [key], whose compiled
  /// form is [compiled]: a function of a `SpelInput` whose root is the
  /// update's `MethodSecurityExpressionRoot`. When it throws or gives a
  /// `Future`, [key] is interpreted, and what the interpreter answers (its
  /// error too) is final.
  String? resolveCompiled(
    String key,
    CompiledExpressionFunction compiled,
    BotContext context,
  ) {
    final expressions = this.expressions!;
    final root = expressions.createRoot(
      () => SecurityContextHolder.getContext().authentication,
    );
    // Made once: for the properties of a value whose type the build did not
    // know, and for the interpreter.
    StandardEvaluationContext? made;
    StandardEvaluationContext evaluationContext() => made ??= expressions
        .createEvaluationContext(root, _signature, const []);
    Object? value;
    try {
      value = compiled(
        SpelInput(
          const [],
          root: root,
          beans: expressions.beanFactory,
          extensions: expressions.extensions,
          properties: SpelInput.readingThrough(evaluationContext),
        ),
      );
    } on Object {
      return _subject(_interpret(key, root, evaluationContext()));
    }
    // A value still to come is no key the compiled form gives: the
    // interpreter's answer, as when it throws.
    if (value is Future) {
      return _subject(_interpret(key, root, evaluationContext()));
    }
    return _subject(value);
  }

  Object? _interpret(
    String key,
    MethodSecurityExpressionRoot root,
    StandardEvaluationContext? made,
  ) {
    final expressions = this.expressions!;
    return expressions
        .parse(_text(key))
        .getValue(
          made ??
              expressions.createEvaluationContext(root, _signature, const []),
        );
  }

  static String? _subject(Object? value) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? null : 'key:$text';
  }

  static String _text(String key) => key.substring(2, key.length - 1);
}
