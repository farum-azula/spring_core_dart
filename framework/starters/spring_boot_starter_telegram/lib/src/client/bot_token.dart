/// A bot's token (`123456:ABC-DEF...`), kept out of logs and messages:
/// [toString] shows only the bot's id.
///
/// The client puts it in the path of each call and nowhere else; read it
/// with [reveal] only to send it.
final class BotToken {
  /// The token [value]; throws a [FormatException] unless it is shaped as
  /// Telegram's (`<bot id>:<secret>`), without showing it.
  BotToken(String value) : _value = value.trim() {
    if (!RegExp(r'^\d+:[A-Za-z0-9_-]{20,}$').hasMatch(_value)) {
      throw const FormatException(
        'A bot token is <bot id>:<secret> as BotFather gives it',
      );
    }
  }

  final String _value;

  /// The bot's id: the part before the colon.
  int get botId => int.parse(_value.substring(0, _value.indexOf(':')));

  /// The token itself, to send it.
  String reveal() => _value;

  @override
  String toString() => 'BotToken($botId:***)';
}
