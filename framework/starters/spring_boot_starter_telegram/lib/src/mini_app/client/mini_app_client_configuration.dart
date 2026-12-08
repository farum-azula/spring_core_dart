import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_haptics.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_init_data_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_links.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_permissions.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_popups.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_start.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_storages.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/properties/telegram_mini_app_properties.dart';

/// The message code of the prompt to reopen the app when its init data
/// expired.
const String miniAppExpiredMessageCode = 'telegram.mini-app.expired';

/// The Mini App's client side, in the browser: the bridge, its services,
/// the start, and the init data on the calls to its server.
@Configuration()
class TelegramMiniAppClientConfiguration {
  /// The page's `Telegram.WebApp`.
  @Bean()
  TelegramWebApp telegramWebApp() => TelegramWebApp.current();

  /// The start policy, applied now (`spring.telegram.mini-app.expand`,
  /// `vertical-swipes`, `closing-confirmation`); its `firstFrame` runs
  /// after the app's first frame.
  @Bean()
  MiniAppStart miniAppStart(
    TelegramWebApp app,
    TelegramMiniAppProperties properties,
  ) => MiniAppStart(app)
    ..start(
      expand: properties.expand,
      verticalSwipes: properties.verticalSwipes,
      closingConfirmation: properties.closingConfirmation,
    );

  /// Popups as futures.
  @Bean()
  MiniAppPopups miniAppPopups(TelegramWebApp app) => MiniAppPopups(app);

  /// Haptic feedback.
  @Bean()
  MiniAppHaptics miniAppHaptics(TelegramWebApp app) => MiniAppHaptics(app);

  /// Links, invoices, sharing and `sendData`.
  @Bean()
  MiniAppLinks miniAppLinks(TelegramWebApp app) => MiniAppLinks(app);

  /// The user's contact and write access.
  @Bean()
  MiniAppPermissions miniAppPermissions(TelegramWebApp app) =>
      MiniAppPermissions(app);

  /// Telegram's cloud storage of the bot and the user.
  @Bean()
  MiniAppCloudStorage miniAppCloudStorage(TelegramWebApp app) =>
      MiniAppCloudStorage(app);

  /// The device's storage.
  @Bean()
  MiniAppDeviceStorage miniAppDeviceStorage(TelegramWebApp app) =>
      MiniAppDeviceStorage(app);

  /// The device's secure storage.
  @Bean()
  MiniAppSecureStorage miniAppSecureStorage(TelegramWebApp app) =>
      MiniAppSecureStorage(app);

  /// Every HTTP service group without a base URL calls the page's origin
  /// (the bot's server), with the init data; a `401` there shows the
  /// prompt to reopen the app.
  @Bean()
  MiniAppServiceGroups miniAppServiceGroups(
    TelegramWebApp app,
    MiniAppPopups popups,
    MessageSource? messages,
  ) => MiniAppServiceGroups(
    MiniAppInitDataInterceptor(
      app,
      onExpired: () => popups.alert(
        messages?.getMessage(
              miniAppExpiredMessageCode,
              defaultMessage: _expired,
            ) ??
            _expired,
      ),
    ),
  );

  static const _expired =
      'This session has expired: close the app and open it again.';
}
