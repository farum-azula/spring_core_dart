import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The Mini App: `spring.telegram.mini-app.*`, read by its server side
/// (the endpoints, the menu button, the front's files) and by its client
/// side (how it starts in Telegram).
@ConfigurationProperties('spring.telegram.mini-app')
class TelegramMiniAppProperties {
  /// Whether the Mini App is in the build, its server side and its client
  /// side: off until set (read by the generator, not when the application
  /// runs).
  bool enabled = false;

  /// The public address of the front, the one Telegram opens (the buttons
  /// and the menu): a server does not know the address it is reached at
  /// from outside, so it is always set, usually from an environment
  /// variable. A Mini App button made without it throws a `StateError`
  /// naming this property; `menu-button: true` without it stops the start.
  String? url;

  /// The path of the Mini App's endpoints. Without the web security
  /// starter, every request under it needs valid init data
  /// (`Authorization: tma <initData>`), else `401`; with it, a request with
  /// valid init data runs as its Telegram user, one with init data that are
  /// not valid is `401`, and the chains' rules decide the others.
  String path = '/api';

  /// How old init data may be (its `auth_date`).
  Duration authMaxAge = const Duration(hours: 1);

  /// Whether the start sets the bot's menu button to open the Mini App.
  bool menuButton = false;

  /// The text of the menu button.
  String menuButtonText = 'Open';

  /// The directory of the front's build the server serves (after
  /// `spring.web.resources.static-locations`).
  String staticLocation = 'build/web';

  /// Whether the app asks Telegram for the full height when it starts.
  bool expand = true;

  /// Whether a vertical swipe may collapse or close the app: off, so a
  /// swipe scrolls the app and never closes it.
  bool verticalSwipes = false;

  /// Whether Telegram asks the user before closing the app.
  bool closingConfirmation = false;

  /// The route the settings button opens; no settings button without
  /// one.
  String? settingsRoute;
}
