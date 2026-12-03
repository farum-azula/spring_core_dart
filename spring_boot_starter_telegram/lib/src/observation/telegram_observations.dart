import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/api/telegram_api_exception.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/update_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// Observes the handling of each update, its routing and security
/// included: `telegram.bot.updates`, tagged with the update's `kind` (its
/// API name, `album` for an album, `unknown` for a kind newer than the
/// model) and its `outcome` (`handled`, `unhandled`: no route took it,
/// `error`: it failed). Its duration is the handler's time. First of the
/// update interceptors; nothing while the registry has no handler.
final class TelegramUpdateObservation implements UpdateInterceptor, Ordered {
  /// The observation of the updates in [registry].
  const TelegramUpdateObservation(this.registry);

  /// The observation's name.
  static const String name = 'telegram.bot.updates';

  /// Where the observations go.
  final ObservationRegistry registry;

  @override
  int get order => Ordered.highestPrecedence;

  @override
  Future<bool> intercept(
    GenericMessage<Object?> message,
    Future<bool> Function() proceed,
  ) => registry.isNoop ? proceed() : _observed(message, proceed);

  Future<bool> _observed(
    GenericMessage<Object?> message,
    Future<bool> Function() proceed,
  ) async {
    final context = BotContext.of(message);
    final observation = registry.start(
      name,
      lowCardinalityKeyValues: {
        'kind': context.mediaGroup != null
            ? 'album'
            : context.kind?.apiName ?? 'unknown',
      },
    );
    try {
      final handled = await proceed();
      observation.lowCardinalityKeyValue(
        'outcome',
        handled ? 'handled' : 'unhandled',
      );
      return handled;
    } on Object catch (error, stack) {
      observation
        ..lowCardinalityKeyValue('outcome', 'error')
        ..error(error, stack);
      rethrow;
    } finally {
      observation.stop();
    }
  }
}

/// Observes each call of the Bot API: `telegram.bot.api.calls`, tagged
/// with its `method` and its `error` (Telegram's code of a refusal, `io`
/// when Telegram was out of reach, `none`). Its duration is the call's,
/// waits for a "too many requests" included. Nothing while the registry
/// has no handler.
final class TelegramApiObservation implements BotApiInterceptor {
  /// The observation of the calls in [registry].
  const TelegramApiObservation(this.registry);

  /// The observation's name.
  static const String name = 'telegram.bot.api.calls';

  /// Where the observations go.
  final ObservationRegistry registry;

  @override
  Future<Object?> intercept(
    String method,
    Map<String, Object?> parameters,
    Future<Object?> Function() proceed,
  ) => registry.isNoop ? proceed() : _observed(method, proceed);

  Future<Object?> _observed(
    String method,
    Future<Object?> Function() proceed,
  ) async {
    final observation = registry.start(
      name,
      lowCardinalityKeyValues: {'method': method},
    );
    try {
      final result = await proceed();
      observation.lowCardinalityKeyValue('error', 'none');
      return result;
    } on TelegramApiException catch (error, stack) {
      observation
        ..lowCardinalityKeyValue('error', '${error.errorCode}')
        ..error(error, stack);
      rethrow;
    } on Object catch (error, stack) {
      observation
        ..lowCardinalityKeyValue('error', 'io')
        ..error(error, stack);
      rethrow;
    } finally {
      observation.stop();
    }
  }
}
