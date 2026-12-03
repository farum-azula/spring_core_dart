/// A call of the Bot API: its method's name, its parameters as JSON, and
/// how its answer is read.
///
/// The generated method classes implement it (`SendMessage` is a
/// `BotApiMethod<Message>`); `TelegramClient.execute` runs any of them.
///
/// ```dart
/// final sent = await client.execute(
///   SendMessage(chatId: chat.id, text: 'Saved'),
/// );
/// ```
abstract interface class BotApiMethod<R> {
  /// The method's name on the Bot API: `sendMessage`.
  String get methodName;

  /// The parameters as JSON; an `InputFile` value is uploaded by the
  /// transport.
  Map<String, Object?> parameters();

  /// The value of an `ok` answer's `result`.
  R readResult(Object? json);
}
