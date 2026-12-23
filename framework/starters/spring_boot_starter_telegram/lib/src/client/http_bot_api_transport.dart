import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_telegram/src/api/input_file.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_transport.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_token.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_api.dart';

/// The Bot API over HTTP, through the `telegram` group's [TelegramApi]
/// (the RestClient): the parameters as JSON, or as
/// `multipart/form-data` when a file is uploaded (a nested one as
/// `attach://`).
///
/// The token is in the group's base URL. The RestClient shows it in its
/// debug log only (what debugging needs); an error whose text would show it
/// at any level (no connection, an answer that is not JSON, one over the size
/// limit) is thrown again with `bot***` instead.
final class HttpBotApiTransport implements BotApiTransport {
  /// Calls through [api] for [token]; [baseUrl] and [testEnvironment]
  /// make the address of a file to download.
  HttpBotApiTransport(
    this.api,
    this.token, {
    Uri? baseUrl,
    this.testEnvironment = false,
  }) : baseUrl = baseUrl ?? Uri.parse('https://api.telegram.org');

  /// The `telegram` group's client.
  final TelegramApi api;

  /// The bot's token.
  final BotToken token;

  /// `https://api.telegram.org`, or a local Bot API server.
  final Uri baseUrl;

  /// Whether calls go to Telegram's test environment.
  final bool testEnvironment;

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) {
    final files = <MultipartBodyPart>[];
    final values = <String, Object?>{
      for (final MapEntry(:key, :value) in parameters.entries)
        if (value != null) key: _withFiles(value, files, top: key),
    };
    return _masked(
      () => files.isEmpty
          ? api.call(method, values)
          : api.upload(
              method,
              MultipartBody([
                for (final MapEntry(:key, :value) in values.entries)
                  if (value != _uploaded)
                    MultipartBodyPart.field(
                      key,
                      value is String ? value : jsonEncode(value),
                    ),
                ...files,
              ]),
            ),
    );
  }

  @override
  Future<Uint8List> download(String filePath) {
    final base = baseUrl.toString().replaceFirst(RegExp(r'/+$'), '');
    final test = testEnvironment ? '/test' : '';
    return _masked(
      () => api.download(
        Uri.parse('$base/file/bot${token.reveal()}$test/$filePath'),
      ),
    );
  }

  // [call], an error that names the address (no connection, a gateway's HTML
  // page, an answer over the size limit) thrown again without the token.
  Future<T> _masked<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ResourceAccessException catch (error) {
      final cause = error.cause;
      throw ResourceAccessException(
        _hide(error.message),
        cause: cause is HttpTransportException
            ? HttpTransportException(
                _hide(cause.message),
                isTimeout: cause.isTimeout,
                isRetryable: cause.isRetryable,
              )
            : null,
      );
    } on RestClientException catch (error) {
      throw RestClientException(_hide(error.message));
    } on DataBufferLimitException catch (error) {
      throw DataBufferLimitException(_hide(error.message), limit: error.limit);
    }
  }

  String _hide(String text) => text.replaceAll(token.reveal(), '***');

  // A file a top-level parameter uploads: the part takes its name.
  static const _uploaded = Object();

  // [value] with its files: a file Telegram has or downloads is its id or
  // URL; an uploaded one becomes a part, named after the parameter at the
  // top, `attach://fileN` deeper.
  static Object? _withFiles(
    Object? value,
    List<MultipartBodyPart> files, {
    String? top,
  }) => switch (value) {
    InputFileId(:final fileId) => fileId,
    InputFileUrl(:final url) => '$url',
    InputFileBytes(:final data, :final filename) when top != null => _upload(
      files,
      top,
      data,
      filename,
      _uploaded,
    ),
    InputFileBytes(:final data, :final filename) => _upload(
      files,
      'file${files.length}',
      data,
      filename,
      'attach://file${files.length}',
    ),
    final Map<String, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries)
        if (value != null) key: _withFiles(value, files),
    },
    final List<Object?> list => [
      for (final element in list) _withFiles(element, files),
    ],
    _ => value,
  };

  static Object _upload(
    List<MultipartBodyPart> files,
    String name,
    Uint8List data,
    String filename,
    Object reference,
  ) {
    files.add(MultipartBodyPart.file(name, data, filename: filename));
    return reference;
  }
}
