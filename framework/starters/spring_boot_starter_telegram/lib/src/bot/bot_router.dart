import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/messaging/annotations.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// The bot's routes as functions: each method registers the same mapping
/// an annotation is (`command` makes a `CommandMapping`, `callback` a
/// `CallbackMapping`, ...) with a function to call, and the routes go the
/// way the annotated ones do: the same compilers, filters (`chats`,
/// `channels`, `from`, `topic`), security, command menu, replies and
/// exception advice; `rateLimit:` is a `@RateLimiter` on the route. The
/// annotations are this, written on methods.
///
/// A route's `from:` and its `rateLimit:` key are interpreted, unless
/// `expressions:` gives their compiled form, as the build gives it to the
/// annotated handlers: a `CompiledExpression` of the mapping's class (or
/// `RateLimiter`), the attribute, the text (a key's `#{...}` without its
/// delimiters) and the Dart function of a `SpelInput` whose root is the
/// `MethodSecurityExpressionRoot` of the update. When the function throws,
/// the text is interpreted, and the interpreter's answer is final.
///
/// ```dart
/// BotRouter()
///   ..command(
///     '/stats',
///     (context) => stats.today(),
///     from: "hasRole('ADMIN')",
///     expressions: [
///       CompiledExpression(
///         CommandMapping,
///         'from',
///         "hasRole('ADMIN')",
///         (input) => (input.root! as MethodSecurityExpressionRoot)
///             .hasRole('ADMIN'),
///       ),
///     ],
///   );
/// ```
///
/// A `BotRouter` bean is read at the start, after the annotated
/// controllers; several are read in their order (`@Order`). A function
/// takes the update's [BotContext] (its `text`, `variable('id')`, chat,
/// sender, client) and returns what a handler method returns: a `String`,
/// a `CallbackAnswer`, a Bot API method, nothing.
///
/// ```dart
/// @Configuration()
/// class NotesRoutes {
///   @Bean()
///   BotRouter notes(Notes notes) => BotRouter()
///     ..command(
///       '/note',
///       (context) => 'Saved: ${notes.add(context.text ?? '')}',
///       description: 'Add a note',
///       chats: [ChatType.private],
///     )
///     ..callback(
///       'notes:done:{id}',
///       (context) => notes.done(int.parse(context.variable('id')!))
///           ? const CallbackAnswer('Done')
///           : const CallbackAnswer('Not your note', true),
///     )
///     ..on((Contact contact, BotContext context) =>
///         'Noted ${contact.firstName}');
/// }
/// ```
///
/// Spring (Java): what `RouterFunctions.route()` is to annotated
/// controllers in Spring WebFlux.
final class BotRouter {
  /// A router without routes.
  BotRouter();

  final _registrations = <MessageHandlerRegistration>[];

  /// The routes registered, in order.
  List<MessageHandlerRegistration> get registrations =>
      List.unmodifiable(_registrations);

  /// A command (`/note`): a message whose first entity is the command;
  /// its rest is `context.text`. With a [description] it is in the menu
  /// (unless [menu] is `false`), in [scope] or the one its filters give.
  BotRouter command<R>(
    String name,
    FutureOr<R> Function(BotContext context) handler, {
    String? description,
    BotCommandScope? scope,
    bool menu = true,
    bool ephemeral = false,
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "command('$name')",
    CommandMapping(
      name,
      description: description,
      scope: scope,
      menu: menu,
      ephemeral: ephemeral,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// A press of an inline button whose `callback_data` matches [pattern]
  /// (`delete:{id}`: `context.variable('id')`).
  BotRouter callback<R>(
    String pattern,
    FutureOr<R> Function(BotContext context) handler, {
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "callback('$pattern')",
    CallbackMapping(
      pattern,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// A press of the game button (`callback_game`) of the game
  /// [shortName].
  BotRouter game<R>(
    String shortName,
    FutureOr<R> Function(BotContext context) handler, {
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "game('$shortName')",
    CallbackMapping.game(
      shortName,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// An inline query whose text matches [query] (`find {term}`:
  /// `context.variable('term')`); any query without one. It answers with
  /// an `AnswerInlineQuery`.
  BotRouter inlineQuery<R>(
    FutureOr<R> Function(BotContext context) handler, {
    String? query,
    String? from,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "inlineQuery('${query ?? ''}')",
    InlineQueryMapping(query: query, from: from),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// A query of an HTML widget whose `data` matches [data]; any query
  /// without one. It answers with an `AnswerWidgetQuery`.
  BotRouter widgetQuery<R>(
    FutureOr<R> Function(BotContext context) handler, {
    String? data,
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "widgetQuery('${data ?? ''}')",
    WidgetQueryMapping(
      data: data,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// A message whose whole text is [text] (a reply keyboard's button).
  BotRouter text<R>(
    String text,
    FutureOr<R> Function(BotContext context) handler, {
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "text('$text')",
    TextMapping(
      text,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// A message whose whole text matches the regular expression [pattern].
  BotRouter textMatching<R>(
    String pattern,
    FutureOr<R> Function(BotContext context) handler, {
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    "textMatching('$pattern')",
    TextMapping.matching(
      pattern,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// An update by the type of [handler]'s first parameter: a kind's
  /// payload (`PollAnswer`, `ChatMemberUpdated`, ...) or a message's
  /// content (`Contact`, `Location`, `List<PhotoSize>`, a `String` no
  /// other route took), as `@UpdateMapping()` reads it; [update] picks one
  /// of the kinds of update that carry a message.
  ///
  /// ```dart
  /// router.on((Contact contact, BotContext context) => 'Noted');
  /// ```
  BotRouter on<T, R>(
    FutureOr<R> Function(T value, BotContext context) handler, {
    UpdateKind? update,
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    'on<$T>()',
    UpdateMapping(
      update: update,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    (context, value) => handler(value as T, context),
    parameters: [IntrospectedParameter('value', type: ClassType<T>())],
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// A post of a channel the bot administers (of [channels], all when
  /// empty), or, with [edited], an edited one; with [text] or [pattern],
  /// only a post whose text is it or matches it.
  BotRouter channelPost<R>(
    FutureOr<R> Function(BotContext context) handler, {
    List<String> channels = const [],
    String? text,
    String? pattern,
    bool edited = false,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    'channelPost()',
    ChannelPostMapping(
      channels: channels,
      text: text,
      pattern: pattern,
      edited: edited,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  /// What no other route took.
  BotRouter fallback<R>(
    FutureOr<R> Function(BotContext context) handler, {
    List<ChatType> chats = const [],
    List<String> channels = const [],
    String? from,
    int? topic,
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) => _add(
    'fallback()',
    UpdateMapping(
      fallback: true,
      chats: chats,
      channels: channels,
      from: from,
      topic: topic,
    ),
    _resultType<R>(),
    _context(handler),
    rateLimit: rateLimit,
    expressions: expressions,
  );

  BotRouter _add(
    String description,
    MessageMapping mapping,
    TypeInfo<Object?>? resultType,
    FutureOr<Object?> Function(BotContext context, Object? value) call, {
    List<IntrospectedParameter> parameters = const [],
    RateLimiter? rateLimit,
    List<CompiledExpression> expressions = const [],
  }) {
    _registrations.add(
      MessageHandlerRegistration(
        mapping,
        _FunctionEndpoint(
          'BotRouter.$description',
          [mapping, ?rateLimit],
          resultType,
          parameters,
          call,
          List.unmodifiable(expressions),
        ),
      ),
    );
    return this;
  }

  static FutureOr<Object?> Function(BotContext context, Object? value)
  _context<R>(FutureOr<R> Function(BotContext context) handler) =>
      (context, _) => handler(context);

  // What the replies are chosen by: the result's type; nothing for `void`
  // and `Null`.
  static TypeInfo<Object?>? _resultType<R>() {
    if (R == _void || R == Null) {
      return null;
    }
    return ClassType<R>();
  }

  static final Type _void = _typeOf<void>();

  static Type _typeOf<T>() => T;
}

// A function a router registered: its parameter (the value of `on`), if
// any, bound as a method's parameter is.
final class _FunctionEndpoint implements MessageEndpoint {
  _FunctionEndpoint(
    this.description,
    this.annotations,
    this.resultType,
    this.parameters,
    this._call,
    this._expressions,
  );

  final List<CompiledExpression> _expressions;

  @override
  final String description;

  @override
  final TypeInfo<Object?>? resultType;

  @override
  final List<IntrospectedParameter> parameters;

  final FutureOr<Object?> Function(BotContext context, Object? value) _call;

  @override
  final List<Object> annotations;

  @override
  List<Object> get classAnnotations => const [];

  @override
  String? get beanName => null;

  @override
  CompiledExpression? compiledExpression(
    Type annotation,
    String attribute,
    String expression,
  ) => CompiledExpression.find(_expressions, annotation, attribute, expression);

  @override
  FutureOr<Object?> Function(GenericMessage<Object?> message) bind(
    List<MessageArgumentResolver> resolvers,
  ) {
    if (parameters.isEmpty) {
      return (message) => _call(BotContext.of(message), null);
    }
    final parameter = parameters.single;
    final resolver = resolvers.firstWhere(
      (r) => r.supportsParameter(parameter),
    );
    return (message) {
      final context = BotContext.of(message);
      final value = resolver.resolveArgument(parameter, message);
      return value is Future<Object?>
          ? value.then((resolved) => _call(context, resolved))
          : _call(context, value);
    };
  }

  @override
  String toString() => description;
}
