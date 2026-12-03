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

  /// How the updates of one chat are handled: in order, or as they come.
  UpdateOrdering ordering = UpdateOrdering.perChat;

  /// The most updates handled at once.
  int concurrency = 64;

  /// The ids of the users who get `ROLE_ADMIN` (besides `ROLE_USER`).
  List<int> admins = [];

  /// The bot's security: `spring.telegram.bot.security.*`.
  TelegramSecurityProperties security = TelegramSecurityProperties();

  /// What the bot keeps of chats: `spring.telegram.bot.chats.*`.
  TelegramChatsProperties chats = TelegramChatsProperties();
}

/// The bot's security: `spring.telegram.bot.security.*`.
class TelegramSecurityProperties {
  /// Whether each update runs with its sender's authentication, with
  /// `from:`, `isChatAdmin()`, `@AuthenticationPrincipal()` and the
  /// `telegramUser` bean (the security module). `false` leaves all of it
  /// out of the build: a `from:` or an `@AuthenticationPrincipal()` then
  /// stops the start.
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

  /// The languages (`ru`, `pt-br`) the menu is set for besides the
  /// default one: a description that is a message key (`{commands.note}`)
  /// is read from the message source in each.
  List<String> languages = [];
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
