import 'dart:async';

import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/media_group.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/messaging/annotations.dart';
import 'package:spring_boot_starter_telegram/src/messaging/destination_pattern.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// The filters of a route: its class's (`@BotController`) and its
/// method's, combined: the method narrows the class.
final class RouteFilters {
  /// The filters of [mapping] in a class of [controller].
  factory RouteFilters.of(
    BotController? controller,
    BotMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    Set<T> narrowed<T>(List<T> outer, List<T> inner, String what) {
      if (inner.isEmpty) return {...outer};
      if (outer.isEmpty) return {...inner};
      final both = outer.toSet().intersection(inner.toSet());
      if (both.isEmpty) {
        problems.add(
          '${endpoint.description}: its $what ($inner) are none of its '
          "class's ($outer)",
        );
      }
      return both;
    }

    return RouteFilters._(
      chats: narrowed(controller?.chats ?? const [], mapping.chats, 'chats'),
      channels: narrowed(
        controller?.channels ?? const [],
        mapping.channels,
        'channels',
      ),
      from: [?controller?.from, ?mapping.from],
      topic: mapping.topic,
    );
  }

  RouteFilters._({
    required this.chats,
    required this.channels,
    required this.from,
    required this.topic,
  });

  /// The chats; empty: every chat.
  final Set<ChatType> chats;

  /// The channels; empty: every channel.
  final Set<String> channels;

  /// The SpEL conditions on the sender, all required.
  final List<String> from;

  /// The forum topic, when the route has one.
  final int? topic;
}

/// A condition of a route on the update it may take.
abstract interface class RouteCondition {
  /// What tells this condition from another of its kind, for ambiguity.
  Object get key;

  /// Whether the update of [context] meets it; a condition that asks
  /// Telegram (a chat's channel, its administrators) answers later.
  FutureOr<bool> test(BotContext context);
}

/// Makes the condition of one filter of a route: the factories are asked
/// in order, each for its own filter (a new filter is a new factory, not
/// a branch in the router).
abstract interface class RouteConditionFactory {
  /// The condition of [filters] this factory makes, or `null` when the
  /// filter is not set; a mistake goes into [problems].
  RouteCondition? create(
    RouteFilters filters,
    MessageEndpoint endpoint,
    List<String> problems,
  );

  /// The built-in factories of the chats, the topic and the channels; the
  /// chats and channels the configuration names are resolved through
  /// [directory], their `${...}` placeholders through [placeholders].
  /// (The sender's, `from:`, comes with the bot's security.)
  static List<RouteConditionFactory> defaults(
    TelegramChatDirectory directory, {
    String Function(String text)? placeholders,
  }) => [
    _ChatsFactory(directory),
    const _TopicFactory(),
    _ChannelsFactory(directory, placeholders ?? _asWritten),
  ];

  static String _asWritten(String text) => text;
}

final class _Condition implements RouteCondition {
  _Condition(this.key, this._test);

  @override
  final Object key;

  final FutureOr<bool> Function(BotContext context) _test;

  @override
  FutureOr<bool> test(BotContext context) => _test(context);
}

// `private` is the user's chat, `group` any group, `discussion` a
// supergroup linked to a channel (asked of the directory, once an hour).
final class _ChatsFactory implements RouteConditionFactory {
  const _ChatsFactory(this.directory);

  final TelegramChatDirectory directory;

  static const Map<ChatType, Set<String>> _types = {
    ChatType.private: {'private'},
    ChatType.group: {'group', 'supergroup'},
  };

  @override
  RouteCondition? create(
    RouteFilters filters,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    if (filters.chats.isEmpty) {
      return null;
    }
    final types = {for (final chat in filters.chats) ...?_types[chat]};
    final discussion = filters.chats.contains(ChatType.discussion);
    return _Condition(
      ('chats', (filters.chats.map((c) => c.name).toList()..sort()).join()),
      (context) {
        final chat = context.chat;
        if (chat == null) return false;
        if (types.contains(chat.type)) return true;
        if (!discussion || chat.type != 'supergroup') return false;
        return directory
            .chat(chat.id)
            .then((known) => known?.linkedChatId != null);
      },
    );
  }
}

final class _TopicFactory implements RouteConditionFactory {
  const _TopicFactory();

  @override
  RouteCondition? create(
    RouteFilters filters,
    MessageEndpoint endpoint,
    List<String> problems,
  ) => switch (filters.topic) {
    final topic? => _Condition(
      ('topic', topic),
      (context) => context.message?.messageThreadId == topic,
    ),
    null => null,
  };
}

// A channel's posts, or the comments of its discussion group: the
// channels named by id, `@username` or a placeholder, resolved once by
// the directory and compared by id (a renamed channel keeps its routes,
// a name taken over by another channel does not get them).
final class _ChannelsFactory implements RouteConditionFactory {
  const _ChannelsFactory(this.directory, this.placeholders);

  final TelegramChatDirectory directory;
  final String Function(String text) placeholders;

  @override
  RouteCondition? create(
    RouteFilters filters,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    if (filters.channels.isEmpty) {
      return null;
    }
    final references = <String>[];
    for (final channel in filters.channels) {
      final String reference;
      try {
        reference = placeholders(channel).trim();
      } on Object catch (error) {
        problems.add('${endpoint.description}: "$channel": $error');
        continue;
      }
      if (int.tryParse(reference) == null && !reference.startsWith('@')) {
        problems.add(
          '${endpoint.description}: "$reference" is no channel: give its '
          'id (-100...) or its @username',
        );
        continue;
      }
      directory.expect(reference);
      references.add(reference);
    }
    return _Condition(
      ('channels', (references.toList()..sort()).join(',')),
      (context) async {
        final chat = context.chat;
        if (chat == null) return false;
        final channel = chat.type == 'channel'
            ? chat.id
            : (await directory.chat(chat.id))?.linkedChatId;
        if (channel == null) return false;
        for (final reference in references) {
          final known =
              directory.resolved(reference) ??
              await directory.resolve(reference);
          if (known?.id == channel) return true;
        }
        return false;
      },
    );
  }
}

/// What a `@CommandMapping` puts in the command menu: the command, its
/// description (a text, or a message key in braces), the scope it was
/// given (the method's, else its class's `commandScope`), and the route's
/// filters, from which the menu derives a scope when none was given.
final class MenuCommand {
  /// The menu's entry of [command].
  const MenuCommand({
    required this.command,
    required this.description,
    required this.scope,
    required this.filters,
    required this.handler,
    this.ephemeral = false,
  });

  /// The command, with its `/`.
  final String command;

  /// What the menu says of it: a text, or a message key (`{commands.note}`);
  /// `null`: the command stays out of the menu.
  final String? description;

  /// Whether it answers with a message only its sender sees.
  final bool ephemeral;

  /// The scope it was given; `null`: derived from [filters].
  final BotCommandScope? scope;

  /// The route's filters.
  final RouteFilters filters;

  /// The handler, for messages: `NotesBot.note`.
  final String handler;
}

/// A route of the bot: a kind of update, what it matches in it, and the
/// conditions of its filters.
final class BotRoute implements MessageRoute {
  /// A route of [order] and [specificity].
  BotRoute({
    required this.order,
    required this.specificity,
    required this.kindKey,
    required this.description,
    required this.kinds,
    required this.conditions,
    required this.matcher,
    this.menu,
    Set<Object>? routingKeys,
  }) : routingKeys = routingKeys ?? (kinds.isEmpty ? null : kinds);

  @override
  final int order;

  @override
  final int specificity;

  /// What the route matches, for ambiguity: `('command', '/note')`.
  final Object kindKey;

  @override
  final String description;

  /// The update kinds it takes (for `allowed_updates`); empty: any.
  final Set<UpdateKind> kinds;

  /// The conditions of its filters.
  final List<RouteCondition> conditions;

  /// What the route puts in the command menu; `null`: nothing.
  final MenuCommand? menu;

  /// What the route matches in a message of its kinds: its variables, or
  /// `null`.
  final Map<String, String>? Function(GenericMessage<Object?>, BotContext)
  matcher;

  @override
  Object get key => (
    kindKey,
    {for (final condition in conditions) condition.key}.join('|'),
  );

  /// Its kinds of update (`MediaGroup` for an album's); `null` (any) for
  /// a route of every kind.
  @override
  final Set<Object>? routingKeys;

  @override
  FutureOr<Map<String, String>?> match(GenericMessage<Object?> message) {
    final context = message.headers[BotContext.header];
    if (context is! BotContext ||
        (kinds.isNotEmpty && !kinds.contains(context.kind))) {
      return null;
    }
    final variables = matcher(message, context);
    if (variables == null) {
      return null;
    }
    for (var i = 0; i < conditions.length; i++) {
      final met = conditions[i].test(context);
      if (met is Future<bool>) {
        return _later(met, i + 1, context, variables);
      }
      if (!met) {
        return null;
      }
    }
    return context.variables = variables;
  }

  // The conditions from [next] on, once one answers later.
  Future<Map<String, String>?> _later(
    Future<bool> pending,
    int next,
    BotContext context,
    Map<String, String> variables,
  ) async {
    if (!await pending) {
      return null;
    }
    for (final condition in conditions.skip(next)) {
      if (!await condition.test(context)) {
        return null;
      }
    }
    return context.variables = variables;
  }
}

/// The orders of the kinds of routes: commands first, the fallback last.
abstract final class BotRouteOrder {
  /// Commands.
  static const int command = 10;

  /// Presses of inline buttons.
  static const int callback = 20;

  /// Texts of reply keyboards.
  static const int text = 30;

  /// Inline and widget queries.
  static const int query = 40;

  /// Updates by their type, channel posts.
  static const int byType = 50;

  /// What no other route took.
  static const int fallback = 60;
}

// What every bot route compiler shares: the mapping's kind, its filters
// and their conditions.
abstract base class _BotRouteCompiler<A extends BotMapping>
    implements MessageRouteCompiler {
  const _BotRouteCompiler(this.factories);

  final List<RouteConditionFactory> factories;

  @override
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    if (mapping is! A) {
      return null;
    }
    final controller = endpoint.classAnnotations
        .whereType<BotController>()
        .firstOrNull;
    final filters = RouteFilters.of(controller, mapping, endpoint, problems);
    if (!hasSender && filters.from.isNotEmpty) {
      problems.add(
        '${endpoint.description}: a channel post has no sender, so from: '
        '(${filters.from.join(', ')}) cannot hold',
      );
      return null;
    }
    _checkLinkedChannel(filters, endpoint, problems);
    final conditions = [
      for (final factory in factories)
        ?factory.create(filters, endpoint, problems),
    ];
    final built = route(
      mapping,
      controller,
      endpoint,
      filters,
      conditions,
      problems,
    );
    if (built != null &&
        (filters.chats.isNotEmpty ||
            filters.channels.isNotEmpty ||
            filters.topic != null) &&
        built.kinds.isNotEmpty &&
        built.kinds.every((k) => chatlessPayloads.contains(k.payloadType))) {
      problems.add(
        '${endpoint.description}: '
        '${built.kinds.map((k) => k.apiName).join(' and ')} updates come '
        "from no chat, so its filters on chats (its own or its class's) "
        'never hold; put them on the routes that have a chat',
      );
      return null;
    }
    return built;
  }

  /// Whether the updates of this kind have a sender (a channel post has
  /// none).
  bool get hasSender => true;

  /// Whether the route runs only in a channel's comments: `chats:
  /// [ChatType.discussion]`, or `channels:` (their discussion groups).
  bool onlyInComments(RouteFilters filters) =>
      filters.channels.isNotEmpty ||
      (filters.chats.length == 1 &&
          filters.chats.single == ChatType.discussion);

  // A `@LinkedChannel() Chat` that cannot be `null` needs a route that
  // runs only in comments.
  void _checkLinkedChannel(
    RouteFilters filters,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    for (final parameter in endpoint.parameters) {
      if (parameter.annotations.any((a) => a is LinkedChannel) &&
          !parameter.type.nullable &&
          !onlyInComments(filters)) {
        problems.add(
          '${endpoint.description}: @LinkedChannel() ${parameter.name} has '
          'no channel outside comments: run the route only in comments '
          '(chats: [ChatType.discussion] or channels:) or take a Chat?',
        );
      }
    }
  }

  BotRoute? route(
    A mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  );
}

/// `@CommandMapping`: a message whose command is the mapping's.
final class CommandRouteCompiler extends _BotRouteCompiler<CommandMapping> {
  /// The compiler, its filters made by `factories`.
  const CommandRouteCompiler(super.factories);

  static final _syntax = RegExp(r'^/[a-z0-9_]{1,32}$');

  @override
  BotRoute? route(
    CommandMapping mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  ) {
    final name = mapping.destination ?? '';
    if (!_syntax.hasMatch(name)) {
      problems.add(
        '${endpoint.description}: "$name" is no command: a / and 1 to 32 '
        'of a-z, 0-9 and _',
      );
      return null;
    }
    return BotRoute(
      order: BotRouteOrder.command,
      specificity: name.length,
      kindKey: ('command', name),
      description: "@CommandMapping('$name')",
      kinds: {UpdateKind.message},
      conditions: conditions,
      matcher: (message, context) =>
          context.command?.name == name ? const {} : null,
      menu: mapping.menu
          ? MenuCommand(
              command: name,
              description: mapping.description,
              ephemeral: mapping.ephemeral,
              scope: mapping.scope ?? controller?.commandScope,
              filters: filters,
              handler: endpoint.description,
            )
          : null,
    );
  }
}

/// `@CallbackMapping`: a press whose `callback_data` matches the pattern
/// (after the class's `callbackPrefix`).
final class CallbackRouteCompiler extends _BotRouteCompiler<CallbackMapping> {
  /// The compiler, its filters made by `factories`.
  const CallbackRouteCompiler(super.factories);

  @override
  BotRoute? route(
    CallbackMapping mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  ) {
    if (mapping.game case final game?) {
      return BotRoute(
        order: BotRouteOrder.callback,
        specificity: 1000,
        kindKey: ('game', game),
        description: "@CallbackMapping.game('$game')",
        kinds: {UpdateKind.callbackQuery},
        conditions: conditions,
        matcher: (message, context) =>
            context.callbackQuery?.gameShortName == game ? const {} : null,
      );
    }
    final text = [
      ?controller?.callbackPrefix,
      mapping.destination ?? '',
    ].join(':');
    final DestinationPattern pattern;
    try {
      pattern = DestinationPattern.parse(text, separator: ':');
    } on FormatException catch (error) {
      problems.add('${endpoint.description}: ${error.message} in "$text"');
      return null;
    }
    if (pattern.literalLength > 64) {
      problems.add(
        '${endpoint.description}: "$text" cannot fit in callback_data, '
        'which holds 64 bytes',
      );
      return null;
    }
    return BotRoute(
      order: BotRouteOrder.callback,
      specificity: pattern.literalLength,
      kindKey: ('callback', text),
      description: "@CallbackMapping('$text')",
      kinds: {UpdateKind.callbackQuery},
      conditions: conditions,
      matcher: (message, context) => switch (message.payload) {
        final String data => pattern.match(data),
        _ => null,
      },
    );
  }
}

/// `@InlineQueryMapping` and `@WidgetQueryMapping`: a query whose text
/// (an inline query's `query`, a widget query's `data`) matches the
/// pattern; without one, any query of the kind.
final class QueryRouteCompiler<A extends BotMapping>
    extends _BotRouteCompiler<A> {
  /// The compiler of the queries of [kind], the pattern's segments split
  /// by [separator]; [name] names the mapping in messages.
  const QueryRouteCompiler(
    super.factories, {
    required this.kind,
    required this.separator,
    required this.name,
  });

  /// The kind of update the queries are.
  final UpdateKind kind;

  /// What separates a pattern's segments.
  final String separator;

  /// The mapping, for messages: `@InlineQueryMapping`.
  final String name;

  @override
  BotRoute? route(
    A mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  ) {
    final text = mapping.destination;
    if (text == null) {
      return BotRoute(
        order: BotRouteOrder.query,
        specificity: 0,
        kindKey: (name, '*'),
        description: '$name()',
        kinds: {kind},
        conditions: conditions,
        matcher: (message, context) => const {},
      );
    }
    final DestinationPattern pattern;
    try {
      pattern = DestinationPattern.parse(text, separator: separator);
    } on FormatException catch (error) {
      problems.add('${endpoint.description}: ${error.message} in "$text"');
      return null;
    }
    return BotRoute(
      order: BotRouteOrder.query,
      specificity: pattern.literalLength + 1,
      kindKey: (name, text),
      description: "$name('$text')",
      kinds: {kind},
      conditions: conditions,
      matcher: (message, context) => switch (message.payload) {
        final String data => pattern.match(data),
        _ => null,
      },
    );
  }
}

/// `@TextMapping`: a message (no command) whose whole text is the
/// mapping's, or matches its pattern.
final class TextRouteCompiler extends _BotRouteCompiler<TextMapping> {
  /// The compiler, its filters made by `factories`.
  const TextRouteCompiler(super.factories);

  @override
  BotRoute? route(
    TextMapping mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  ) {
    final text = mapping.destination;
    final pattern = mapping.pattern;
    final RegExp? expression;
    try {
      expression = pattern == null ? null : RegExp('^(?:$pattern)\$');
    } on FormatException catch (error) {
      problems.add(_noExpression(endpoint, pattern!, error));
      return null;
    }
    return BotRoute(
      order: BotRouteOrder.text,
      specificity: text == null ? 0 : 100,
      kindKey: ('text', text ?? '~$pattern'),
      description: text == null
          ? "@TextMapping.matching('$pattern')"
          : "@TextMapping('$text')",
      kinds: {UpdateKind.message},
      conditions: conditions,
      matcher: (message, context) {
        final value = message.payload;
        if (context.command != null || value is! String) return null;
        final matches = expression?.hasMatch(value) ?? value == text;
        return matches ? const {} : null;
      },
    );
  }
}

/// `@UpdateMapping`: an update by its handler's payload type (a kind's
/// payload or a content of a message), or, with `fallback`, anything.
final class UpdateRouteCompiler extends _BotRouteCompiler<UpdateMapping> {
  /// The compiler, its filters made by `factories`.
  const UpdateRouteCompiler(super.factories);

  @override
  BotRoute? route(
    UpdateMapping mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  ) {
    if (mapping.fallback) {
      return BotRoute(
        order: BotRouteOrder.fallback,
        specificity: 0,
        kindKey: 'fallback',
        description: '@UpdateMapping(fallback: true)',
        kinds: const {},
        conditions: conditions,
        matcher: (message, context) => const {},
        // Any update's, an album's only through its MediaGroup routes.
        routingKeys: UpdateKind.values.toSet(),
      );
    }
    for (final parameter in endpoint.parameters) {
      final type = parameter.type.type;
      final kinds = {
        for (final kind in UpdateKind.values)
          if (kind.payloadType == type) kind,
      };
      if (type != Message && kinds.isNotEmpty) {
        final update = mapping.update;
        if (update != null && !kinds.contains(update)) {
          problems.add(
            '${endpoint.description}: update: ${update.apiName} brings no '
            '$type (${kinds.map((k) => k.apiName).join(', ')} do)',
          );
          return null;
        }
        final picked = update == null ? kinds : {update};
        return BotRoute(
          order: BotRouteOrder.byType,
          specificity: 5,
          kindKey: ('update', picked.map((k) => k.apiName).join(',')),
          description: '@UpdateMapping() of $type',
          kinds: picked,
          conditions: conditions,
          matcher: (message, context) => const {},
        );
      }
      if (type == MediaGroup) {
        final kind = _messageKind(mapping, endpoint, type, problems);
        if (kind == null) {
          return null;
        }
        return BotRoute(
          order: BotRouteOrder.byType,
          specificity: 10,
          kindKey: ('album', kind.apiName),
          description: '@UpdateMapping() of MediaGroup',
          kinds: {kind},
          conditions: conditions,
          matcher: (message, context) =>
              context.mediaGroup == null ? null : const {},
          routingKeys: const {MediaGroup},
        );
      }
      final content = messageContents[type];
      if (content != null || type == String) {
        final kind = _messageKind(mapping, endpoint, type, problems);
        if (kind == null) {
          return null;
        }
        return BotRoute(
          order: BotRouteOrder.byType,
          specificity: 10,
          kindKey: ('content', kind.apiName, '$type'),
          description: '@UpdateMapping() of $type',
          kinds: {kind},
          conditions: conditions,
          matcher: (message, context) {
            final read = context.message;
            if (read == null) return null;
            final found = content == null
                ? (context.command == null ? message.payload : null)
                : content(read);
            return found == null ? null : const {};
          },
        );
      }
    }
    problems.add(
      '${endpoint.description}: @UpdateMapping() needs a parameter of an '
      "update's type (CallbackQuery, PollAnswer, ...) or of a message's "
      'content (Contact, Location, List<PhotoSize>, String, ...), or a '
      'MediaGroup',
    );
    return null;
  }
}

// The kind of message update a message's content comes in: `update:`
// (one whose payload is a message), else `message`.
UpdateKind? _messageKind(
  UpdateMapping mapping,
  MessageEndpoint endpoint,
  Type content,
  List<String> problems,
) {
  final kind = mapping.update ?? UpdateKind.message;
  if (kind.payloadType == Message) {
    return kind;
  }
  final messages = [
    for (final kind in UpdateKind.values)
      if (kind.payloadType == Message) kind.apiName,
  ];
  problems.add(
    '${endpoint.description}: update: ${kind.apiName} brings no message, '
    'so no $content; a message comes in ${messages.join(', ')}',
  );
  return null;
}

// A pattern that is no regular expression.
String _noExpression(
  MessageEndpoint endpoint,
  String pattern,
  FormatException error,
) =>
    '${endpoint.description}: "$pattern" is no regular expression '
    '(${error.message})';

/// `@ChannelPostMapping`: a post (or an edited one) of a channel.
final class ChannelPostRouteCompiler
    extends _BotRouteCompiler<ChannelPostMapping> {
  /// The compiler, its filters made by `factories`.
  const ChannelPostRouteCompiler(super.factories);

  @override
  bool get hasSender => false;

  @override
  bool onlyInComments(RouteFilters filters) => false;

  @override
  BotRoute? route(
    ChannelPostMapping mapping,
    BotController? controller,
    MessageEndpoint endpoint,
    RouteFilters filters,
    List<RouteCondition> conditions,
    List<String> problems,
  ) {
    final chats = controller?.chats ?? const [];
    if (chats.isNotEmpty) {
      problems.add(
        '${endpoint.description}: a channel post comes from no chat of '
        "$chats (its class's chats)",
      );
      return null;
    }
    final text = mapping.text;
    final pattern = mapping.pattern;
    final RegExp? expression;
    try {
      expression = pattern == null ? null : RegExp(pattern);
    } on FormatException catch (error) {
      problems.add(_noExpression(endpoint, pattern!, error));
      return null;
    }
    return BotRoute(
      order: BotRouteOrder.byType,
      specificity: text != null ? 20 : (pattern != null ? 15 : 1),
      kindKey: ('post', mapping.edited, text ?? '~${pattern ?? ''}'),
      description: '@ChannelPostMapping()',
      kinds: {
        if (mapping.edited)
          UpdateKind.editedChannelPost
        else
          UpdateKind.channelPost,
      },
      conditions: conditions,
      matcher: (message, context) {
        final value = message.payload;
        if (text != null) return value == text ? const {} : null;
        if (expression != null) {
          return value is String && expression.hasMatch(value)
              ? const {}
              : null;
        }
        return const {};
      },
    );
  }
}
