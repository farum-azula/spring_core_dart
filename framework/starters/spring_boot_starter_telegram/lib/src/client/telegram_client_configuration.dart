import 'dart:typed_data';

import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_telegram/src/api/telegram_api_exception.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_transport.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_token.dart';
import 'package:spring_boot_starter_telegram/src/client/http_bot_api_transport.dart';
import 'package:spring_boot_starter_telegram/src/client/message_send_limiter.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_api.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_error_classifier.dart';

/// The client of the Bot API: the `telegram` group of HTTP services (its
/// `TelegramApi` client), the transport over it, and the
/// `TelegramClient`.
@Configuration()
@ImportHttpServices(group: 'telegram', types: [TelegramApi])
class TelegramClientConfiguration {
  /// The group's base URL, the bot's own (`<base>/bot<token>`, and
  /// `/test` in Telegram's test environment), and its read timeout from
  /// `spring.telegram.bot.*`; a 4xx or 5xx of a method is read as an answer,
  /// since Telegram's refusals are JSON, and one of a file is a
  /// [TelegramApiException]. Without a token the group has the
  /// Bot API's address only: the transport stops the start, unless a test
  /// replaced it (`TelegramTester`).
  @Bean()
  RestClientHttpServiceGroupConfigurer telegramGroup(
    TelegramBotProperties properties,
  ) {
    final bot = _hasToken(properties)
        ? _botUrl(properties)
        : properties.client.baseUrl;
    return RestClientHttpServiceGroupConfigurer.of(
      (groups) => groups
          .filterByName(['telegram'])
          .forEachClient(
            (group, builder) => builder
              ..baseUrl(bot)
              ..readTimeout(properties.client.readTimeout)
              ..defaultStatusHandler((status) => status.isError, (
                request,
                response,
              ) {
                // A file: no refusal in JSON to read, and an error page is
                // not the file.
                if (request.method == HttpMethod.get) {
                  throw TelegramApiException(
                    method: 'download',
                    errorCode: response.statusCode.value,
                    description: 'The file could not be downloaded',
                  );
                }
              }),
          ),
    );
  }

  /// The Bot API's address, allowed to the HTTP transport.
  @Bean()
  AllowedAddressesContributor telegramAddresses(
    TelegramBotProperties properties,
  ) => AllowedAddressesContributor.of([properties.client.baseUrl]);

  /// The transport over the `telegram` group. Without a token, a
  /// transport whose every call fails naming the property: a bot with
  /// routes stops at the start (its `getMe`), an application that only
  /// has the starter among its dependencies starts without a bot.
  @Bean()
  BotApiTransport botApiTransport(
    TelegramApi api,
    TelegramBotProperties properties,
  ) => properties.hosting == TelegramHosting.telegram
      ? throw StateError(
          'spring.telegram.bot.hosting: telegram (Telegram Serverless) '
          'comes with phase 4 of the starter; use self',
        )
      : _hasToken(properties)
      ? HttpBotApiTransport(
          api,
          _token(properties),
          baseUrl: Uri.parse(properties.client.baseUrl),
          testEnvironment: properties.environment == TelegramEnvironment.test,
        )
      : const _WithoutToken();

  /// The client: the application's error classifiers first. No destroy
  /// method: the client's `close()` is the Bot API's method that closes
  /// the bot's instance on Telegram's server, not a release of resources.
  @Bean(destroyMethod: '')
  TelegramClient telegramClient(
    BotApiTransport transport,
    TelegramBotProperties properties,
    List<TelegramErrorClassifier> classifiers,
    List<BotApiInterceptor> interceptors,
  ) => TelegramClient(
    transport,
    classifiers: classifiers,
    interceptors: interceptors,
    limiter: MessageSendLimiter(
      messagesPerSecond: properties.client.messagesPerSecond,
    ),
    maxRetries: properties.client.maxRetries,
  );

  static bool _hasToken(TelegramBotProperties properties) =>
      properties.token?.trim().isNotEmpty ?? false;

  static BotToken _token(TelegramBotProperties properties) =>
      BotToken(properties.token!);

  static String _botUrl(TelegramBotProperties properties) {
    final base = properties.client.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final test = properties.environment == TelegramEnvironment.test
        ? '/test'
        : '';
    return '$base/bot${_token(properties).reveal()}$test';
  }
}

// The transport of a bot without a token: every call fails naming the
// property.
final class _WithoutToken implements BotApiTransport {
  const _WithoutToken();

  static StateError get _missing => StateError(
    'spring.telegram.bot.token is not set: give the token BotFather gave '
    'the bot, from an environment variable (spring.telegram.bot.token: '
    r'${TELEGRAM_BOT_TOKEN})',
  );

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) => Future.error(_missing);

  @override
  Future<Uint8List> download(String filePath) => Future.error(_missing);
}
