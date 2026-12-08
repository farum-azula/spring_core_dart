import 'dart:typed_data';

/// How a call of the Bot API travels: over HTTP with the token
/// (`HttpBotApiTransport`), through Telegram Serverless's `api`, or to a
/// test's double. It is the only part of the client that knows.
abstract interface class BotApiTransport {
  /// Sends [method] with [parameters] (an `InputFile` among them is sent
  /// as Telegram expects) and gives the whole answer: `ok`, then `result`,
  /// or `error_code`, `description` and `parameters`.
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  );

  /// The bytes of the file at [filePath] (a `File`'s `file_path`).
  Future<Uint8List> download(String filePath);
}
