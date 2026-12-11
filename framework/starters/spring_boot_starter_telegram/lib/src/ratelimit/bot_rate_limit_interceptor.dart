import 'dart:async';
import 'dart:math' as math;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_messages.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';
import 'package:spring_boot_starter_telegram/src/ratelimit/bot_rate_limit_key.dart';

const _log = SpringLog('spring.telegram.bot.ratelimit');

/// The message code of the answer to an update past its limit, `{0}` the
/// seconds to wait.
const String rateLimitedMessageCode = 'telegram.bot.rate-limited';

/// Puts `@RateLimiter` on a bot's handlers into effect (on the method, on
/// its class, or a `BotRouter` route's `rateLimit:`; both apply when both
/// are there): before the handler, each limit takes a permit from the
/// bucket of the update's subject (its `key`: `user` by default, `chat`,
/// `#{...}`, or the application's [BotRateLimitKeyResolver]s), and an
/// update past a limit is not handled: a press is answered with an alert,
/// a message with a reply, "Too many requests: try again in N s"
/// (`telegram.bot.rate-limited` in the messages, `{0}` the seconds).
///
/// The buckets live in the [store] (the application's `RateLimitStore`,
/// else in memory), under `telegram:<name>:<subject>`. A store out of
/// reach refuses the update ([RateLimitStoreFailure.deny], the default)
/// or lets it through, as the limit's `onStoreFailure` or
/// `spring.telegram.bot.rate-limit.on-store-failure` says.
final class BotRateLimitInterceptor with MessageHandlerInterceptor {
  /// The interceptor of [store]; [keys] tell the subjects, [messages] the
  /// answer's text, [placeholders] resolves the limits' `${...}`.
  BotRateLimitInterceptor(
    this.store, {
    List<BotRateLimitKeyResolver> keys = const [],
    this.messages = const BotMessages(),
    this.onStoreFailure = RateLimitStoreFailure.deny,
    String Function(String text)? placeholders,
  }) : keys = List.unmodifiable(keys),
       _placeholders = placeholders ?? _asWritten;

  /// Where the buckets live.
  final RateLimitStore store;

  /// The key resolvers, in order.
  final List<BotRateLimitKeyResolver> keys;

  /// The answer's text.
  final BotMessages messages;

  /// What a store out of reach does, unless a limit says.
  final RateLimitStoreFailure onStoreFailure;

  final String Function(String text) _placeholders;

  final _rules = Expando<List<_Rule>>();

  static String _asWritten(String text) => text;

  /// Reads the limits of [endpoint] (once): a limit or a key that cannot
  /// be read stops the start.
  @override
  void check(MessageEndpoint endpoint, List<String> problems) {
    try {
      _rulesOf(endpoint);
    } on StateError catch (error) {
      problems.add(error.message);
    }
  }

  List<_Rule> _rulesOf(MessageEndpoint endpoint) =>
      _rules[endpoint] ??= List.unmodifiable([
        for (final limiter
            in endpoint.classAnnotations.whereType<RateLimiter>())
          _rule(limiter, endpoint, _className(endpoint)),
        for (final limiter in endpoint.annotations.whereType<RateLimiter>())
          _rule(limiter, endpoint, endpoint.description),
      ]);

  static String _className(MessageEndpoint endpoint) {
    final dot = endpoint.description.indexOf('.');
    return dot < 0
        ? endpoint.description
        : endpoint.description.substring(0, dot);
  }

  _Rule _rule(RateLimiter limiter, MessageEndpoint endpoint, String name) {
    final key = limiter.key?.trim() ?? UserRateLimitKey.key;
    final resolver = keys.firstWhere(
      (resolver) => resolver.supports(key),
      orElse: () => throw StateError(
        '${endpoint.description}: @RateLimiter(key: $key) is no key of a '
        "bot's handler (user, chat, #{...}, or a BotRateLimitKeyResolver's)",
      ),
    )..validate(key, endpoint);
    final RateLimit limit;
    try {
      limit = RateLimit.parse(
        _placeholders(limiter.limit).trim(),
        burst: limiter.burst,
      )..requireValid();
    } on FormatException catch (error) {
      throw StateError(
        '${endpoint.description}: @RateLimiter(${limiter.limit}): '
        '${error.message}',
      );
    } on ArgumentError catch (error) {
      throw StateError(
        '${endpoint.description}: @RateLimiter(${limiter.limit}): '
        '${error.message}',
      );
    }
    return _Rule(
      limiter.name ?? name,
      key,
      _resolveOf(resolver, key, limiter, endpoint),
      limit,
      limiter.onStoreFailure ?? onStoreFailure,
    );
  }

  // How [resolver] resolves [key] of [limiter] on [endpoint]: through the
  // compiled form the build wrote into the handler, when the key is a
  // `#{...}` of the built-in resolver that has one.
  static String? Function(BotContext context) _resolveOf(
    BotRateLimitKeyResolver resolver,
    String key,
    RateLimiter limiter,
    MessageEndpoint endpoint,
  ) {
    if (resolver case final ExpressionRateLimitKey expressions) {
      final compiled = expressions.compiledKey(
        key,
        (expression) => endpoint.compiledExpression(
          limiter.runtimeType,
          'key',
          expression,
        ),
      );
      if (compiled != null) {
        return (context) => expressions.resolveCompiled(key, compiled, context);
      }
    }
    return (context) => resolver.resolve(key, context);
  }

  @override
  FutureOr<bool> preHandle(
    GenericMessage<Object?> message,
    MessageEndpoint endpoint,
  ) {
    final rules = _rulesOf(endpoint);
    return rules.isEmpty ? true : _acquire(rules, BotContext.of(message));
  }

  Future<bool> _acquire(List<_Rule> rules, BotContext context) async {
    for (final rule in rules) {
      final subject = rule.resolve(context);
      if (subject == null) {
        continue;
      }
      final RateLimitDecision decision;
      try {
        decision = await store.tryAcquire(
          'telegram:${rule.name}:$subject',
          rule.limit,
        );
      } on Object catch (error) {
        final allow = rule.onStoreFailure == RateLimitStoreFailure.allow;
        _log.warning(
          'The rate limit store failed for ${rule.name}: '
          '${error.runtimeType}; the update is '
          '${allow ? 'let through' : 'refused'}',
        );
        if (allow) {
          continue;
        }
        await _refuse(context, const Duration(minutes: 1));
        return false;
      }
      if (!decision.allowed) {
        _log.debug(
          () =>
              'Update ${context.update.updateId} past ${rule.name}: '
              'again in ${decision.retryAfter.inSeconds} s',
        );
        await _refuse(context, decision.retryAfter);
        return false;
      }
    }
    return true;
  }

  Future<void> _refuse(BotContext context, Duration retryAfter) async {
    final seconds = (retryAfter.inMilliseconds / 1000).ceil();
    final text = messages.get(
      rateLimitedMessageCode,
      args: [math.max(1, seconds)],
      defaultMessage: 'Too many requests: try again in {0} s',
    );
    try {
      if (context.callbackQuery case final query?) {
        context.callbackAnswered = true;
        await context.send(
          AnswerCallbackQuery(
            callbackQueryId: query.id,
            text: text,
            showAlert: true,
          ),
        );
      } else if (context.chat case final chat?) {
        await context.send(SendMessage(chatId: chat.id, text: text));
      }
    } on Object catch (error) {
      _log.debug(() => 'The answer to an update past its limit failed: $error');
    }
  }
}

final class _Rule {
  const _Rule(
    this.name,
    this.key,
    this.resolve,
    this.limit,
    this.onStoreFailure,
  );

  final String name;
  final String key;
  final String? Function(BotContext context) resolve;
  final RateLimit limit;
  final RateLimitStoreFailure onStoreFailure;
}

/// Without the bot's rate limiting (`spring.telegram.bot.rate-limit
/// .enabled: false` leaves it out of the build), a `@RateLimiter` on a
/// bot's handler stops the start: a limit nobody applies is no limit.
final class UnreadRateLimits with MessageHandlerInterceptor {
  /// The check.
  const UnreadRateLimits();

  @override
  void check(MessageEndpoint endpoint, List<String> problems) {
    if (endpoint.annotations.any((a) => a is RateLimiter) ||
        endpoint.classAnnotations.any((a) => a is RateLimiter)) {
      problems.add(
        "${endpoint.description} has @RateLimiter, but the bot's rate "
        'limiting is out of the build '
        '(spring.telegram.bot.rate-limit.enabled: false)',
      );
    }
  }
}
