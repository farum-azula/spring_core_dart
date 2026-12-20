import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:spring_security_core/spring_security_core.dart'
    show MethodSecurityExpressionRoot;

/// Where a bot's handler runs.
enum ChatType {
  /// The private chat of a user with the bot.
  private,

  /// Any group the bot is in (a group or a supergroup), channels'
  /// comments included.
  group,

  /// A channel's comments only: a supergroup linked to a channel.
  discussion,
}

/// Marks a class of bot handlers: a `@Controller` whose methods' results
/// are the bot's replies, as `@RestController` does for the web.
///
/// Its attributes apply to every method of the class; a method narrows
/// them, never widens.
///
/// ```dart
/// @BotController(chats: [ChatType.private], callbackPrefix: 'notes')
/// class NotesBot {
///   @CommandMapping('/note', description: 'Add a note')
///   String note(@Payload() String text) => 'Saved: $text';
/// }
/// ```
class BotController extends Controller {
  /// A bot controller; [name] is the bean's name.
  const BotController({
    String? name,
    this.chats = const [],
    this.channels = const [],
    this.from,
    this.callbackPrefix,
    this.commandScope,
  }) : super(name);

  /// The chats the handlers run in; empty: every chat.
  final List<ChatType> chats;

  /// For comments, the discussion groups of these channels; for channel
  /// posts, these channels: ids, `@username`s or `${...}` placeholders.
  final List<String> channels;

  /// A SpEL condition on the sender every handler requires, in the
  /// language of `@PreAuthorize` without the arguments; the build compiles
  /// it.
  @SpelAttribute(
    root: MethodSecurityExpressionRoot,
    arguments: false,
    extendedBy: [EvaluationContextExtension],
  )
  final String? from;

  /// Put before every `@CallbackMapping` pattern of the class
  /// (`notes` + `delete:{id}` is `notes:delete:{id}`).
  final String? callbackPrefix;

  /// The menu the class's commands go into.
  final BotCommandScope? commandScope;
}

/// Marks a class whose `@MessageExceptionHandler`s handle the exceptions
/// of every bot controller and of the `BotRouter`s' functions.
///
/// It is the bot's own kind of advice ([ProtocolAdvice]): the
/// application's handler of plain `@MessageMapping`s, or another
/// protocol's, does not read it.
class BotControllerAdvice extends ControllerAdvice implements ProtocolAdvice {
  /// A bot controller advice; [name] is the bean's name.
  const BotControllerAdvice([super.name]);
}

/// The filters every bot mapping takes, narrowing its class's.
abstract class BotMapping extends MessageMapping {
  /// A mapping of [destination] with its filters.
  const BotMapping(
    super.destination, {
    this.chats = const [],
    this.channels = const [],
    this.from,
    this.topic,
  });

  /// The chats the handler runs in; empty: its class's.
  final List<ChatType> chats;

  /// The channels (see [BotController.channels]); empty: its class's.
  final List<String> channels;

  /// A SpEL condition on the sender, besides its class's, in the language
  /// of `@PreAuthorize` without the arguments; the build compiles it.
  @SpelAttribute(
    root: MethodSecurityExpressionRoot,
    arguments: false,
    extendedBy: [EvaluationContextExtension],
  )
  final String? from;

  /// The topic (`message_thread_id`) of a forum the handler runs in.
  final int? topic;
}

/// A command: a message whose first entity is a `bot_command` at its
/// start (`/note milk`); the text after it is the `@Payload()`. A deep
/// link arrives as `/start <parameter>`.
@BeanMethodAnnotation()
class CommandMapping extends BotMapping {
  /// The command `destination` (`/note`).
  const CommandMapping(
    super.destination, {
    this.description,
    this.scope,
    this.menu = true,
    this.ephemeral = false,
    super.chats,
    super.channels,
    super.from,
    super.topic,
  });

  /// What the menu says of it: a text, or a message key (`{commands.note}`).
  final String? description;

  /// The menu it goes into; `null`: its class's, else one derived from
  /// its chats.
  final BotCommandScope? scope;

  /// Whether it is in the menu.
  final bool menu;

  /// Whether the menu marks it as answered with a message only its sender
  /// sees (`is_ephemeral`).
  final bool ephemeral;
}

/// A press of an inline button whose `callback_data` matches the pattern
/// (`delete:{id}`; `{name}` takes what is between colons), or, with
/// [CallbackMapping.game], the press of a game's button (`callback_game`)
/// of that game.
@BeanMethodAnnotation()
class CallbackMapping extends BotMapping {
  /// The presses of the pattern `destination`.
  const CallbackMapping(
    super.destination, {
    super.chats,
    super.channels,
    super.from,
    super.topic,
  }) : game = null;

  /// The presses of the game button of the game [game]
  /// (`game_short_name`).
  const CallbackMapping.game(
    String this.game, {
    super.chats,
    super.channels,
    super.from,
    super.topic,
  }) : super(null);

  /// The short name of the game whose button is pressed; `null` for a
  /// press of a button with `callback_data`.
  final String? game;
}

/// An inline query (`@bot text` typed in any chat) whose text matches the
/// pattern `query` (`{text}`, `find {term}`; a variable takes the rest of
/// the line), or any query without one. Its answer is an
/// `AnswerInlineQuery`.
@BeanMethodAnnotation()
class InlineQueryMapping extends BotMapping {
  /// The inline queries of the pattern `query`; all without one.
  const InlineQueryMapping({String? query, super.from}) : super(query);
}

/// A query of an HTML widget of the bot's messages (`widget_query`) whose
/// `data` matches the pattern `data` (`{name}` between colons, as a
/// press's), or any query without one. Its answer is an
/// `AnswerWidgetQuery`.
@BeanMethodAnnotation()
class WidgetQueryMapping extends BotMapping {
  /// The widget queries of the pattern `data`; all without one.
  const WidgetQueryMapping({
    String? data,
    super.chats,
    super.channels,
    super.from,
    super.topic,
  }) : super(data);
}

/// A message whose whole text is the given one (a reply keyboard's
/// button), or, with [TextMapping.matching], matches a regular
/// expression.
@BeanMethodAnnotation()
class TextMapping extends BotMapping {
  /// The messages whose text is `destination`.
  const TextMapping(
    super.destination, {
    super.chats,
    super.channels,
    super.from,
    super.topic,
  }) : pattern = null;

  /// The messages whose whole text matches [pattern].
  const TextMapping.matching(
    String this.pattern, {
    super.chats,
    super.channels,
    super.from,
    super.topic,
  }) : super(null);

  /// A regular expression the whole text matches.
  final String? pattern;
}

/// An update by its type: the handler's payload parameter's class picks
/// the update's kind (`CallbackQuery`, `PollAnswer`, ...) or a content of
/// a message (`Contact`, `Location`, `List<PhotoSize>`, ...). With
/// [fallback], what no other route took.
@BeanMethodAnnotation()
class UpdateMapping extends BotMapping {
  /// The updates of the handler's payload type; [update] picks one of the
  /// kinds of message update (the default `message`).
  const UpdateMapping({
    this.update,
    this.fallback = false,
    super.chats,
    super.channels,
    super.from,
    super.topic,
  }) : super(null);

  /// For a message's content: which kind of message update.
  final UpdateKind? update;

  /// Whether it takes what no other route took.
  final bool fallback;
}

/// A post of a channel the bot administers; with [edited], an edit of
/// one. A post has no sender: it runs anonymous.
@BeanMethodAnnotation()
class ChannelPostMapping extends BotMapping {
  /// The posts of [channels] (empty: of any channel), whose text is
  /// [text] or matches [pattern].
  const ChannelPostMapping({
    super.channels,
    this.text,
    this.pattern,
    this.edited = false,
  }) : super(null);

  /// The post's whole text.
  final String? text;

  /// A regular expression the post's text matches.
  final String? pattern;

  /// Whether it takes edits (`edited_channel_post`).
  final bool edited;
}

/// Marks a `Chat` parameter of a handler that runs in a channel's
/// comments: the channel the discussion group belongs to.
///
/// A `Chat` that cannot be `null` needs a route that runs only in
/// comments (`chats: [ChatType.discussion]` or `channels:`), else the
/// start stops; a `Chat?` is `null` elsewhere.
///
/// ```dart
/// @BotController(chats: [ChatType.discussion])
/// class Comments {
///   @CommandMapping('/source')
///   String source(@LinkedChannel() Chat channel) =>
///       'Comments of ${channel.title}';
/// }
/// ```
class LinkedChannel {
  /// The channel of the comments.
  const LinkedChannel();
}
