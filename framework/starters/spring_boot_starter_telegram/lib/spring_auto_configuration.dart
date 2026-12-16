/// The beans the Telegram starter adds to an application.
///
/// The generator finds this library in every dependency that has one and
/// registers its modules (they are marked `@AutoConfigurationModule()`),
/// so listing the starter in `pubspec.yaml` is enough. Applications do
/// not import it; a test that builds a context by hand may name the
/// modules.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/a2ui/telegram_message_catalog.dart';
import 'package:spring_boot_starter_telegram/src/chats/chats.dart';
import 'package:spring_boot_starter_telegram/src/client/client.dart';
import 'package:spring_boot_starter_telegram/src/commands/commands.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/dispatch.dart';
import 'package:spring_boot_starter_telegram/src/health/health.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/client.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/properties/properties.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/server.dart';
import 'package:spring_boot_starter_telegram/src/observation/observation.dart';
import 'package:spring_boot_starter_telegram/src/ratelimit/rate_limit.dart';
import 'package:spring_boot_starter_telegram/src/security/security.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_scope.dart';
import 'package:spring_boot_starter_telegram/src/settings/settings.dart';
import 'package:spring_boot_starter_telegram/src/updates/polling/polling.dart';
import 'package:spring_boot_starter_telegram/src/updates/webhook/webhook.dart';

// The auto-configurations this starter builds on (the RestClient
// starter's and spring_security_core's, and through them logging and
// spring_boot_dart's), so a test of an application that lists only this
// starter can name them.
export 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
export 'package:spring_security_core/spring_auto_configuration.dart';

// The modules of a bot on a server of its own (`hosting: self`, the
// default): not in a Telegram Serverless build.
const AutoConfigurationBuild _selfHosted = AutoConfigurationBuild.named(
  'spring.telegram.bot.hosting',
  'self',
  whenMissing: BuildInclusion.always,
);

// The modules that need the bot's security.
const AutoConfigurationBuild _botSecurity = AutoConfigurationBuild(
  'spring.telegram.bot.security.enabled',
  whenMissing: BuildInclusion.always,
);

/// The bot: the client of the Bot API (the `telegram` group's
/// `TelegramApi`, the transport, the `TelegramClient`), the handlers of
/// the application's bot controllers and the dispatcher, and the chat
/// directory, from `spring.telegram.bot.*`.
///
/// Only on a server ([ModulePlatform.server]): the token never ships in an
/// app or a browser. In the build unless `spring.telegram.bot.enabled` is
/// `false`.
@AutoConfigurationModule(
  after: [
    'springBootStarterRestclientAutoConfiguration',
    'springSecurityCoreAutoConfiguration',
  ],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.bot.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramAutoConfiguration = BeanModule(
  'springBootStarterTelegramAutoConfiguration',
  const [],
  imports: [telegramClientBeans, telegramChatsBeans, telegramDispatchBeans],
);

/// The bot's security: each update runs with its sender's
/// `TelegramAuthentication` (`ROLE_USER`, `ROLE_ADMIN` for
/// `spring.telegram.bot.admins`), `from:` and `@PreAuthorize` know
/// `isChatAdmin()` and the sender's properties, handlers take
/// `@AuthenticationPrincipal()`, a denied press gets an alert, and the
/// `telegramUser` bean is the sender of the update being handled. In the
/// build unless `spring.telegram.bot.security.enabled` is `false`.
@AutoConfigurationModule(
  after: ['springBootStarterTelegramAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.bot.security.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramSecurityAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramSecurityAutoConfiguration',
      telegramScopeBeans,
      imports: [telegramSecurityBeans],
    );

/// Long polling (`spring.telegram.bot.updates: polling`, the default) and
/// the runner that starts the bot with the application. In the build
/// unless `updates` names another way.
@AutoConfigurationModule(
  after: ['springBootStarterTelegramAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild.named(
    'spring.telegram.bot.updates',
    'polling',
    whenMissing: BuildInclusion.always,
    parents: [_selfHosted],
  ),
)
final BeanModule springBootStarterTelegramPollingAutoConfiguration = BeanModule(
  'springBootStarterTelegramPollingAutoConfiguration',
  const [],
  imports: [telegramPollingBeans],
);

/// The webhook (`spring.telegram.bot.updates: webhook`): a mapping of the
/// web starter's server at `spring.telegram.bot.webhook.path`, and the
/// runner that starts the bot with the application (setting the webhook
/// when `webhook.url` is set). In the build only when `updates` is
/// `webhook`; it needs the web starter (the start stops without it).
@AutoConfigurationModule(
  after: ['springBootStarterTelegramAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild.named(
    'spring.telegram.bot.updates',
    'webhook',
    whenMissing: BuildInclusion.never,
    parents: [_selfHosted],
  ),
)
final BeanModule springBootStarterTelegramWebhookAutoConfiguration = BeanModule(
  'springBootStarterTelegramWebhookAutoConfiguration',
  const [],
  imports: [telegramWebhookBeans],
);

/// The command menu: the `@CommandMapping`s set with `setMyCommands` at
/// the start where they differ from Telegram's, in each scope and
/// language, and in the menu of each discussion group the bot first sees.
/// In the build unless `spring.telegram.bot.commands.register` is
/// `false`.
@AutoConfigurationModule(
  after: ['springBootStarterTelegramAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.bot.commands.register',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramCommandsAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramCommandsAutoConfiguration',
      const [],
      imports: [telegramCommandsBeans],
    );

/// The bot's profile (`spring.telegram.bot.profile.*`: its name and
/// descriptions per language) and settings (`spring.telegram.bot
/// .settings.*`, `setMySettings`), set at the start where they differ. In
/// the build unless `spring.telegram.bot.settings.register` is `false`.
@AutoConfigurationModule(
  after: ['springBootStarterTelegramAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.bot.settings.register',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramSettingsAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramSettingsAutoConfiguration',
      const [],
      imports: [telegramSettingsBeans],
    );

/// The bot's observations in the application's `ObservationRegistry`:
/// `telegram.bot.updates` (by kind and outcome, the handler's time) and
/// `telegram.bot.api.calls` (by method and error). Nothing is recorded
/// while the registry has no handler. In the build unless
/// `spring.telegram.bot.observations.enabled` is `false`.
@AutoConfigurationModule(
  after: ['springBootStarterTelegramAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.bot.observations.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramObservationAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramObservationAutoConfiguration',
      const [],
      imports: [telegramObservationBeans],
    );

/// The actuator's `telegram` health: `getMe` (cached), and with a webhook
/// its waiting updates and last delivery error. In the build unless
/// `management.health.telegram.enabled` is `false`.
@AutoConfigurationModule(
  after: [
    'springBootStarterTelegramAutoConfiguration',
    'springBootStarterTelegramPollingAutoConfiguration',
    'springBootStarterTelegramWebhookAutoConfiguration',
  ],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'management.health.telegram.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramHealthAutoConfiguration = BeanModule(
  'springBootStarterTelegramHealthAutoConfiguration',
  const [],
  imports: [telegramHealthBeans],
);

/// The limits of `@RateLimiter` on the bot's handlers (a press past one
/// gets an alert, a message a reply), in the application's
/// `RateLimitStore` or in memory. In the build unless
/// `spring.telegram.bot.rate-limit.enabled` is `false`, and then a
/// `@RateLimiter` on a bot's handler stops the start.
@AutoConfigurationModule(
  after: ['springBootStarterTelegramSecurityAutoConfiguration'],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.bot.rate-limit.enabled',
    whenMissing: BuildInclusion.always,
  ),
)
final BeanModule springBootStarterTelegramRateLimitAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramRateLimitAutoConfiguration',
      const [],
      imports: [telegramRateLimitBeans],
    );

/// The Mini App's server side, with the web starter's server: a request
/// under `spring.telegram.mini-app.path` without valid init data is
/// `401`, a valid one runs with the user's `TelegramAuthentication`
/// (the bot's security), through the server's filters or, with the web
/// security starter, in Spring Security's chain; `TelegramInitData` and
/// `@AuthenticationPrincipal() TelegramUser` in the controllers;
/// `TelegramMiniApp` (the address and the buttons), the menu button, and
/// the front's build served. In the
/// build with `spring.telegram.mini-app.enabled: true`, `hosting: self`
/// and the bot's security.
@AutoConfigurationModule(
  after: [
    'springBootStarterTelegramSecurityAutoConfiguration',
    'springBootStarterSecurityAutoConfiguration',
  ],
  platform: ModulePlatform.server,
  build: AutoConfigurationBuild(
    'spring.telegram.mini-app.enabled',
    whenMissing: BuildInclusion.never,
    parents: [_selfHosted, _botSecurity],
  ),
)
final BeanModule springBootStarterTelegramMiniAppServerAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramMiniAppServerAutoConfiguration',
      const [],
      imports: [telegramMiniAppPropertiesBeans, telegramMiniAppServerBeans],
    );

/// The Mini App's client side, in the browser (a Flutter web app): the
/// `TelegramWebApp` bridge, its services (popups, haptics, links,
/// permissions, the three storages), the start (`expand`, the vertical
/// swipe kept inside the app), and the init data on the calls of the HTTP
/// service groups to the page's origin. In the build with
/// `spring.telegram.mini-app.enabled: true`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  platform: ModulePlatform.web,
  build: AutoConfigurationBuild(
    'spring.telegram.mini-app.enabled',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterTelegramMiniAppClientAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramMiniAppClientAutoConfiguration',
      const [],
      imports: [telegramMiniAppPropertiesBeans, telegramMiniAppClientBeans],
    );

/// The A2UI catalog of a Telegram message (`TelegramMessageCatalog`) as
/// the resource `resources:a2ui/telegram_message_catalog.json`, for an
/// agent of the AI starter to read at start. No beans: in the build only
/// when `spring.ai.a2ui.catalogs` names the resource, so an application
/// that does not use it ships none of it.
@AutoConfigurationModule(
  build: AutoConfigurationBuild.named(
    'spring.ai.a2ui.catalogs',
    TelegramMessageCatalog.location,
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterTelegramA2uiCatalogAutoConfiguration =
    BeanModule(
      'springBootStarterTelegramA2uiCatalogAutoConfiguration',
      const [],
      resources: const {
        TelegramMessageCatalog.path: EmbeddedResource.text(
          TelegramMessageCatalog.document,
        ),
      },
    );
