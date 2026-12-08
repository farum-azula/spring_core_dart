import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// Escapes text for a message with `parse_mode: HTML`: `&`, `<`, `>` and
/// `"`, so a user's text is never read as markup.
///
/// ```dart
/// SendMessage(chatId: chat.id, text: '<b>${Html.escape(name)}</b>',
///     parseMode: 'HTML');
/// ```
abstract final class Html {
  /// [text] with `&`, `<`, `>` and `"` as entities.
  static String escape(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

/// Escapes text for a message with `parse_mode: MarkdownV2`, so a user's
/// text is never read as markup.
abstract final class MarkdownV2 {
  static final RegExp _special = RegExp(r'[_*\[\]()~`>#+\-=|{}.!\\]');
  static final RegExp _code = RegExp(r'[`\\]');

  /// [text] with every character MarkdownV2 reserves after a backslash.
  static String escape(String text) =>
      text.replaceAllMapped(_special, (match) => '\\${match[0]}');

  /// [text] for inside `code` or a `pre` block: `` ` `` and `\` escaped.
  static String escapeCode(String text) =>
      text.replaceAllMapped(_code, (match) => '\\${match[0]}');
}

/// A text with its formatting as `entities` (offsets in UTF-16 code units,
/// as Dart's strings count), built piece by piece, so nothing of a user's
/// text is ever parsed as markup. A handler returns it as it returns a
/// `String`: a message to the chat with its entities (a press gets its
/// text).
///
/// A piece is a `String` or another `FormattedText`, whose formatting it
/// keeps (bold inside a link).
///
/// ```dart
/// @CommandMapping('/note')
/// FormattedText note(@Payload() String text) =>
///     FormattedText('Saved ')..bold(text)..plain(' — ')..link('open', url);
/// ```
final class FormattedText {
  /// A text starting with [text], unformatted.
  FormattedText([String text = '']) {
    _text.write(text);
  }

  final _text = StringBuffer();
  final _entities = <MessageEntity>[];

  /// The text, without its formatting.
  String get text => _text.toString();

  /// Its formatting, by where it starts: the longer first, and of two
  /// over the same text the one around the other (added later) first.
  List<MessageEntity> get entities {
    final indexed = [..._entities.indexed]
      ..sort((a, b) {
        final (i, x) = a;
        final (j, y) = b;
        if (x.offset != y.offset) return x.offset - y.offset;
        if (x.length != y.length) return y.length - x.length;
        return j - i;
      });
    return List.unmodifiable([for (final (_, entity) in indexed) entity]);
  }

  /// Adds [piece] as it is.
  FormattedText plain(Object piece) => _add(piece, null);

  /// Adds [piece] in bold.
  FormattedText bold(Object piece) => _add(piece, 'bold');

  /// Adds [piece] in italics.
  FormattedText italic(Object piece) => _add(piece, 'italic');

  /// Adds [piece] underlined.
  FormattedText underline(Object piece) => _add(piece, 'underline');

  /// Adds [piece] struck through.
  FormattedText strikethrough(Object piece) => _add(piece, 'strikethrough');

  /// Adds [piece] hidden until tapped.
  FormattedText spoiler(Object piece) => _add(piece, 'spoiler');

  /// Adds [code] as inline code.
  FormattedText code(String code) => _add(code, 'code');

  /// Adds [code] as a block of code in [language].
  FormattedText pre(String code, {String? language}) =>
      _add(code, 'pre', language: language);

  /// Adds [piece] as a quotation; [expandable] folds a long one.
  FormattedText blockquote(Object piece, {bool expandable = false}) =>
      _add(piece, expandable ? 'expandable_blockquote' : 'blockquote');

  /// Adds [piece] as a link to [url].
  FormattedText link(Object piece, String url) =>
      _add(piece, 'text_link', url: url);

  /// Adds [piece] as a mention of [user] (one without a `@username` too).
  FormattedText mention(Object piece, User user) =>
      _add(piece, 'text_mention', user: user);

  /// Adds the custom emoji [emojiId], [emoji] shown where it cannot be.
  FormattedText customEmoji(String emoji, String emojiId) =>
      _add(emoji, 'custom_emoji', customEmojiId: emojiId);

  /// Adds a line break.
  FormattedText newLine() => _add('\n', null);

  FormattedText _add(
    Object piece,
    String? type, {
    String? url,
    User? user,
    String? language,
    String? customEmojiId,
  }) {
    final start = _text.length;
    switch (piece) {
      case final FormattedText inner:
        _text.write(inner.text);
        for (final entity in inner._entities) {
          _entities.add(_moved(entity, start));
        }
      default:
        _text.write(piece);
    }
    final length = _text.length - start;
    if (type != null && length > 0) {
      _entities.add(
        MessageEntity(
          type: type,
          offset: start,
          length: length,
          url: url,
          user: user,
          language: language,
          customEmojiId: customEmojiId,
        ),
      );
    }
    return this;
  }

  static MessageEntity _moved(MessageEntity entity, int by) => MessageEntity(
    type: entity.type,
    offset: entity.offset + by,
    length: entity.length,
    url: entity.url,
    user: entity.user,
    language: entity.language,
    customEmojiId: entity.customEmojiId,
    unixTime: entity.unixTime,
    dateTimeFormat: entity.dateTimeFormat,
  );

  @override
  String toString() => text;
}
