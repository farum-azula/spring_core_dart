import 'dart:typed_data';

import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/api/telegram_api_exception.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_transport.dart';
import 'package:spring_boot_starter_telegram/src/client/message_send_limiter.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_error_classifier.dart';

/// The Bot API: one method per method of the API
/// ([TelegramBotApiMethods]), [execute] for any method value, [call] for
/// a method newer than the model, [download] for a file's bytes.
///
/// Around each call: the [interceptors] (beans of `BotApiInterceptor`),
/// the [limiter] spaces out the messages, a refusal becomes the exception
/// the [classifiers] choose, and a "too many requests" is waited out and
/// repeated up to [maxRetries] times.
///
/// ```dart
/// final sent = await client.sendMessage(chatId: chat.id, text: 'Saved');
/// await client.execute(DeleteMessage(chatId: chat.id, messageId: id));
/// ```
class TelegramClient with TelegramBotApiMethods {
  /// A client sending through [transport].
  TelegramClient(
    this.transport, {
    List<TelegramErrorClassifier> classifiers = const [],
    MessageSendLimiter? limiter,
    this.maxRetries = 3,
    Future<void> Function(Duration)? wait,
    List<BotApiInterceptor> interceptors = const [],
  }) : classifiers = [...classifiers, ...TelegramErrorClassifier.defaults],
       interceptors = List.unmodifiable(interceptors),
       limiter = limiter ?? MessageSendLimiter(),
       _wait = wait ?? Future<void>.delayed;

  /// How the calls travel.
  final BotApiTransport transport;

  /// The application's classifiers, then the built-in ones.
  final List<TelegramErrorClassifier> classifiers;

  /// Spaces out the messages sent.
  final MessageSendLimiter limiter;

  /// How many times a call refused with a wait is repeated.
  final int maxRetries;

  /// Run around each call, in order.
  final List<BotApiInterceptor> interceptors;

  final Future<void> Function(Duration) _wait;

  /// The most a file may weigh to be downloaded through the Bot API.
  static const int maxDownloadSize = 20 * 1024 * 1024;

  @override
  Future<R> execute<R>(BotApiMethod<R> method) async =>
      method.readResult(await _send(method.methodName, method.parameters()));

  /// Calls [method] with [parameters] as JSON, for a method the model
  /// does not have yet; gives the answer's `result` as decoded JSON.
  Future<Object?> call(String method, Map<String, Object?> parameters) =>
      _send(method, parameters);

  /// The bytes of the file [fileId] (`getFile`, then the file), up to
  /// [maxDownloadSize].
  Future<Uint8List> download(String fileId) async {
    final file = await getFile(fileId: fileId);
    final path = file.filePath;
    if (path == null) {
      throw TelegramApiException(
        method: 'getFile',
        errorCode: 400,
        description: 'The file has no path: it is over 20 MB or gone',
      );
    }
    return await transport.download(path);
  }

  Future<Object?> _send(String method, Map<String, Object?> parameters) {
    if (interceptors.isEmpty) {
      return _call(method, parameters);
    }
    Future<Object?> proceed(int index) => index < interceptors.length
        ? interceptors[index].intercept(
            method,
            parameters,
            () => proceed(index + 1),
          )
        : _call(method, parameters);
    return proceed(0);
  }

  Future<Object?> _call(String method, Map<String, Object?> parameters) async {
    for (var attempt = 0; ; attempt++) {
      await limiter.acquire(method);
      final answer = await transport.send(method, parameters);
      if (answer['ok'] == true) {
        return answer['result'];
      }
      final error = _exception(method, answer);
      if (error is TelegramRetryAfterException && attempt < maxRetries) {
        await _wait(error.retryAfter);
        continue;
      }
      throw error;
    }
  }

  TelegramApiException _exception(String method, Map<String, Object?> answer) {
    final parameters = answer['parameters'];
    final error = TelegramApiError(
      method: method,
      errorCode: (answer['error_code'] as num?)?.toInt() ?? 0,
      description: answer['description'] as String? ?? 'No description',
      parameters: parameters is Map<String, Object?>
          ? ResponseParameters.fromJson(parameters)
          : null,
    );
    for (final classifier in classifiers) {
      if (classifier.classify(error) case final exception?) {
        return exception;
      }
    }
    return TelegramApiException(
      method: error.method,
      errorCode: error.errorCode,
      description: error.description,
      parameters: error.parameters,
    );
  }
}
