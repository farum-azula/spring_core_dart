import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';

/// Which Telegram a bot lives in.
enum TelegramEnvironment {
  /// Telegram itself.
  production,

  /// Telegram's test environment: other accounts, other bots, plain HTTP
  /// for Mini Apps (`/bot<token>/test/<method>`).
  test,
}

/// Where the bot runs.
enum TelegramHosting {
  /// On a server of the application's own: long polling or a webhook,
  /// the token among its properties.
  self,

  /// On Telegram Serverless (phase 4 of the starter; until then the build
  /// and the start stop).
  telegram,
}

/// How the bot receives its updates.
enum TelegramUpdates {
  /// Long polling: `getUpdates` in a loop, no public address needed.
  polling,

  /// A webhook: Telegram posts each update to the application.
  webhook,
}

/// The bot: `spring.telegram.bot.*`.
@ConfigurationProperties('spring.telegram.bot')
class TelegramBotProperties {
  /// Whether the bot is in the build at all: `false` leaves the starter's
  /// bot out of it (read by the generator, not when the application
  /// runs).
  bool enabled = true;

  /// The bot's token from BotFather; set it from an environment variable
  /// (`${TELEGRAM_BOT_TOKEN}`), never in a file of the repository.
  String? token;

  /// Which Telegram the bot lives in.
  TelegramEnvironment environment = TelegramEnvironment.production;

  /// The client of the Bot API.
  TelegramClientProperties client = TelegramClientProperties();

  /// Where the bot runs; read by the generator too: the modules of the
  /// other hosting are not in the build.
  TelegramHosting hosting = TelegramHosting.self;

  /// How the bot receives its updates; read by the generator too: the
  /// other way is not in the build.
  TelegramUpdates updates = TelegramUpdates.polling;

  /// Long polling.
  TelegramPollingProperties polling = TelegramPollingProperties();

  /// The webhook.
  TelegramWebhookProperties webhook = TelegramWebhookProperties();

  /// The command menu.
  TelegramCommandsProperties commands = TelegramCommandsProperties();

  /// The languages (`ru`, `pt-br`) the menu and the profile are set for
  /// besides the default one: a text that is a message key
  /// (`{commands.note}`) is read from the message source in each.
  List<String> languages = [];

  /// The bot's name and descriptions: `spring.telegram.bot.profile.*`.
  TelegramProfileProperties profile = TelegramProfileProperties();

  /// The bot's settings (`setMySettings`): `spring.telegram.bot.settings.*`.
  TelegramSettingsProperties settings = TelegramSettingsProperties();

  /// How the updates of one chat are handled: in order, or as they come.
  UpdateOrdering ordering = UpdateOrdering.perChat;

  /// The most updates handled at once.
  int concurrency = 64;

  /// How long the parts of an album (a `MediaGroup` handler's) are waited
  /// for after the last one came.
  Duration mediaGroupWindow = const Duration(milliseconds: 500);

  /// The ids of the users who get `ROLE_ADMIN` (besides `ROLE_USER`).
  List<int> admins = [];

  /// The bot's security: `spring.telegram.bot.security.*`.
  TelegramSecurityProperties security = TelegramSecurityProperties();

  /// What the bot keeps of chats: `spring.telegram.bot.chats.*`.
  TelegramChatsProperties chats = TelegramChatsProperties();

  /// The limits of `@RateLimiter` on the bot's handlers:
  /// `spring.telegram.bot.rate-limit.*`.
  TelegramRateLimitProperties rateLimit = TelegramRateLimitProperties();

  /// The bot's observations: `spring.telegram.bot.observations.*`.
  TelegramObservationsProperties observations =
      TelegramObservationsProperties();
}

/// The bot's observations: `spring.telegram.bot.observations.*`.
class TelegramObservationsProperties {
  /// Whether the observations of the updates and of the Bot API calls are
  /// in the build (read by the generator, not when the application runs).
  bool enabled = true;
}

/// The limits of `@RateLimiter` on the bot's handlers:
/// `spring.telegram.bot.rate-limit.*`.
class TelegramRateLimitProperties {
  /// Whether the limits are in the build: `false` leaves them out, and a
  /// `@RateLimiter` on a bot's handler then stops the start (read by the
  /// generator, not when the application runs).
  bool enabled = true;

  /// What an update gets when the store cannot be reached, unless its
  /// limit says: refused (the default: a limit must not open when the
  /// store is down), or let through.
  RateLimitStoreFailure onStoreFailure = RateLimitStoreFailure.deny;

  /// The most subjects the store in memory keeps (when the application
  /// has no `RateLimitStore`).
  int memoryMaxEntries = 100000;
}

/// The bot's security: `spring.telegram.bot.security.*`.
class TelegramSecurityProperties {
  /// Whether each update runs with its sender's authentication, with
  /// `from:`, `isChatAdmin()`, `@AuthenticationPrincipal()` and the
  /// `telegramUser` bean (the security module). `false` leaves all of it
  /// out of the build: a `from:` or an `@AuthenticationPrincipal()` then
  /// fails the build, and a `BotRouter` route's `from:` stops the start.
  bool enabled = true;
}

/// What the bot keeps of chats (the chat directory):
/// `spring.telegram.bot.chats.*`.
class TelegramChatsProperties {
  /// How long what `getChat` told of a chat is kept (the channel of a
  /// discussion group).
  Duration cacheTtl = const Duration(hours: 1);

  /// How long the administrators of a chat are kept (`isChatAdmin()`).
  Duration adminCache = const Duration(minutes: 1);

  /// Whether the chats the routes name (`channels:`) are resolved at the
  /// start: a name that does not exist stops it, Telegram out of reach
  /// is a warning and a retry when a route needs the chat.
  bool resolveAtStart = true;
}

/// The webhook (`spring.telegram.bot.updates: webhook`):
/// `spring.telegram.bot.webhook.*`. It needs the web starter, whose server
/// answers Telegram's calls.
class TelegramWebhookProperties {
  /// The path Telegram posts the updates to.
  String path = '/telegram';

  /// The secret Telegram sends in each call
  /// (`X-Telegram-Bot-Api-Secret-Token`): 1 to 256 of `A-Za-z0-9_-`, from
  /// an environment variable. Without it the start stops.
  String? secretToken;

  /// The public HTTPS address of the webhook
  /// (`https://bot.example.com/telegram`), set with `setWebhook` at the
  /// start; unset, the webhook is left as it is.
  String? url;

  /// Whether the start sets the webhook (`setWebhook`) when [url] is set;
  /// `false` leaves it to the operator.
  bool register = true;

  /// The networks Telegram calls from; a call from elsewhere is refused
  /// with `403`. Empty turns the check off. Behind a proxy, the web
  /// starter's forwarded headers rules give the caller's address.
  List<String> allowedNetworks = ['149.154.160.0/20', '91.108.4.0/22'];

  /// Whether the last call of a handler's answer goes into the webhook's
  /// response, saving a request (its result is not known).
  bool replyInResponse = true;

  /// The most calls Telegram makes at once (1 to 100).
  int maxConnections = 40;

  /// Whether the updates waiting when the webhook is set are dropped.
  bool dropPendingUpdates = false;
}

/// The command menu: `spring.telegram.bot.commands.*`.
class TelegramCommandsProperties {
  /// Whether the start sets the menu from the `@CommandMapping`s
  /// (`setMyCommands`), only where it differs from Telegram's.
  bool register = true;
}

/// The bot's name and descriptions, set at the start where they differ
/// from Telegram's, in the default language and in each of
/// `spring.telegram.bot.languages`; each a text or a message key
/// (`{bot.name}`). Unset: left as BotFather has them.
class TelegramProfileProperties {
  /// The bot's name (0 to 64 characters).
  String? name;

  /// What the empty chat with the bot shows (0 to 512 characters).
  String? description;

  /// What its profile page and shares show (0 to 120 characters).
  String? shortDescription;
}

/// The bot's settings, set at the start with `setMySettings` when one is
/// set (unset: left as they are).
class TelegramSettingsProperties {
  /// Whether the start applies them (the module that does is in the
  /// build).
  bool register = true;

  /// Whether the bot takes inline queries.
  bool? supportsInlineQueries;

  /// What the field shows before an inline query is typed.
  String? inlineQueryPlaceholder;

  /// Whether inline queries carry the user's location.
  bool? needsInlineQueryLocation;

  /// One chosen inline result in this many is reported (0: none).
  int? inlineFeedbackShareDenominator;

  /// Whether the bot may be added to groups.
  bool? canJoinGroups;

  /// Whether it reads every message of its groups (privacy mode off).
  bool? canReadAllGroupMessages;

  /// Whether it may be connected to a business account.
  bool? canConnectToBusiness;

  /// Whether it may manage other bots.
  bool? canManageBots;

  /// Whether it takes guest queries.
  bool? supportsGuestQueries;

  /// Whether it takes join request queries.
  bool? supportsJoinRequestQueries;

  /// Whether its private chats have topics.
  bool? hasTopicsEnabled;

  /// Whether users may create topics in its private chats.
  bool? allowsUsersToCreateTopics;

  /// Whether the topics show in a sidebar.
  bool? hasTopicSidebar;

  /// Whether it may talk with other bots.
  bool? canCommunicateWithBots;

  /// How its callback queries are delivered (`callback_query_mode`).
  String? callbackQueryMode;

  /// Whether any setting is set.
  bool get isSet =>
      supportsInlineQueries != null ||
      inlineQueryPlaceholder != null ||
      needsInlineQueryLocation != null ||
      inlineFeedbackShareDenominator != null ||
      canJoinGroups != null ||
      canReadAllGroupMessages != null ||
      canConnectToBusiness != null ||
      canManageBots != null ||
      supportsGuestQueries != null ||
      supportsJoinRequestQueries != null ||
      hasTopicsEnabled != null ||
      allowsUsersToCreateTopics != null ||
      hasTopicSidebar != null ||
      canCommunicateWithBots != null ||
      callbackQueryMode != null;
}

/// Long polling: `spring.telegram.bot.polling.*`.
class TelegramPollingProperties {
  /// How long a call waits for updates (at most 50 s).
  Duration timeout = const Duration(seconds: 30);

  /// The most updates a call brings (1–100).
  int limit = 100;

  /// Whether the updates waiting when the bot starts are dropped.
  bool dropPendingUpdates = false;
}

/// The client of the Bot API: `spring.telegram.bot.client.*`.
class TelegramClientProperties {
  /// The Bot API's address; another one for a local Bot API server.
  String baseUrl = 'https://api.telegram.org';

  /// How many times a call refused with "too many requests" is repeated
  /// after the wait Telegram asks for.
  int maxRetries = 3;

  /// The most messages sent a second, in all.
  int messagesPerSecond = 30;

  /// How long an answer may take: more than a long poll's wait.
  Duration readTimeout = const Duration(seconds: 60);
}
