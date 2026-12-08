// Written by tool/telegram_bot_api.dart: do not edit.
// ignore_for_file: lines_longer_than_80_chars

part of 'telegram_bot_api.dart';

/// Rich formatted message.
final class RichMessage {
  /// A RichMessage of its fields.
  const RichMessage({required this.blocks, this.isRtl});

  /// Reads a RichMessage from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichMessage.fromJson(Map<String, Object?> json) => RichMessage(
    blocks: [
      for (final e in json['blocks']! as List<Object?>)
        RichBlock.fromJson(e! as Map<String, Object?>),
    ],
    isRtl: json['is_rtl'] == null ? null : json['is_rtl']! as bool,
  );

  /// Content of the message
  final List<RichBlock> blocks;

  /// Optional. True, if the rich message must be shown right-to-left
  final bool? isRtl;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'blocks': [for (final e in blocks) e.toJson()],
    'is_rtl': ?isRtl,
  };
}

/// Describes a rich message to be sent. Exactly one of the fields html,
/// markdown, or blocks must be used.
final class InputRichMessage {
  /// An InputRichMessage of its fields.
  const InputRichMessage({
    this.blocks,
    this.html,
    this.markdown,
    this.media,
    this.isRtl,
    this.skipEntityDetection,
  });

  /// Reads an InputRichMessage from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputRichMessage.fromJson(Map<String, Object?> json) =>
      InputRichMessage(
        blocks: json['blocks'] == null
            ? null
            : [
                for (final e in json['blocks']! as List<Object?>)
                  InputRichBlock.fromJson(e! as Map<String, Object?>),
              ],
        html: json['html'] == null ? null : json['html']! as String,
        markdown: json['markdown'] == null ? null : json['markdown']! as String,
        media: json['media'] == null
            ? null
            : [
                for (final e in json['media']! as List<Object?>)
                  InputRichMessageMedia.fromJson(e! as Map<String, Object?>),
              ],
        isRtl: json['is_rtl'] == null ? null : json['is_rtl']! as bool,
        skipEntityDetection: json['skip_entity_detection'] == null
            ? null
            : json['skip_entity_detection']! as bool,
      );

  /// Optional. Content of the rich message to send described as a list of
  /// blocks
  final List<InputRichBlock>? blocks;

  /// Optional. Content of the rich message to send described using HTML
  /// formatting. See rich message formatting options for more details. Use the
  /// media field to specify the media used in the message.
  final String? html;

  /// Optional. Content of the rich message to send described using Markdown
  /// formatting. See rich message formatting options for more details. Use the
  /// media field to specify the media used in the message.
  final String? markdown;

  /// Optional. List of media that are specified in the markdown or html fields
  /// using tg://photo?id=, tg://video?id=, tg://document?id=, and
  /// tg://audio?id= links
  final List<InputRichMessageMedia>? media;

  /// Optional. Pass True if the rich message must be shown right-to-left
  final bool? isRtl;

  /// Optional. Pass True to skip automatic detection of entities (e.g., URLs,
  /// email addresses, username mentions, hashtags, cashtags, bot commands, or
  /// phone numbers) in the text
  final bool? skipEntityDetection;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    if (blocks case final blocks?)
      'blocks': [for (final e in blocks) e.toJson()],
    'html': ?html,
    'markdown': ?markdown,
    if (media case final media?) 'media': [for (final e in media) e.toJson()],
    'is_rtl': ?isRtl,
    'skip_entity_detection': ?skipEntityDetection,
  };
}

/// Describes a media element embedded in an outgoing rich message.
final class InputRichMessageMedia {
  /// An InputRichMessageMedia of its fields.
  const InputRichMessageMedia({required this.id, required this.media});

  /// Reads an InputRichMessageMedia from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichMessageMedia.fromJson(Map<String, Object?> json) =>
      InputRichMessageMedia(
        id: json['id']! as String,
        media: InputRichMedia.fromJson(json['media']! as Map<String, Object?>),
      );

  /// Unique identifier of the media used in a tg://photo?id=, tg://video?id=,
  /// tg://document?id=, or tg://audio?id= link. 1-64 characters, only A-Z, a-z,
  /// 0-9, _ and - are allowed.
  final String id;

  /// The media to be sent. Everything except the media itself and its
  /// properties is ignored.
  final InputRichMedia media;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'id': id, 'media': media.toJson()};
}

/// This object represents a button in a RichMessage. Exactly one of the fields
/// other than text and style must be used to specify the type of the button.
final class RichMessageButton {
  /// A RichMessageButton of its fields.
  const RichMessageButton({
    required this.text,
    this.style,
    this.url,
    this.callbackData,
    this.webApp,
    this.loginUrl,
    this.switchInlineQuery,
    this.switchInlineQueryCurrentChat,
    this.switchInlineQueryChosenChat,
    this.copyText,
    this.disabled,
  });

  /// Reads a RichMessageButton from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichMessageButton.fromJson(
    Map<String, Object?> json,
  ) => RichMessageButton(
    text: RichText.fromJson(json['text']! as Map<String, Object?>),
    style: json['style'] == null ? null : json['style']! as String,
    url: json['url'] == null ? null : json['url']! as String,
    callbackData: json['callback_data'] == null
        ? null
        : json['callback_data']! as String,
    webApp: json['web_app'] == null
        ? null
        : WebAppInfo.fromJson(json['web_app']! as Map<String, Object?>),
    loginUrl: json['login_url'] == null
        ? null
        : LoginUrl.fromJson(json['login_url']! as Map<String, Object?>),
    switchInlineQuery: json['switch_inline_query'] == null
        ? null
        : json['switch_inline_query']! as String,
    switchInlineQueryCurrentChat:
        json['switch_inline_query_current_chat'] == null
        ? null
        : json['switch_inline_query_current_chat']! as String,
    switchInlineQueryChosenChat: json['switch_inline_query_chosen_chat'] == null
        ? null
        : SwitchInlineQueryChosenChat.fromJson(
            json['switch_inline_query_chosen_chat']! as Map<String, Object?>,
          ),
    copyText: json['copy_text'] == null
        ? null
        : CopyTextButton.fromJson(json['copy_text']! as Map<String, Object?>),
    disabled: json['disabled'] == null
        ? null
        : DisabledButton.fromJson(json['disabled']! as Map<String, Object?>),
  );

  /// Text of the button. May contain only plain text, RichTextCustomEmoji and
  /// RichTextDateTime entities.
  final RichText text;

  /// Optional. Style of the button. Must be one of “danger”, “success”,
  /// “primary”, or “link” (the button is shown as a regular link without
  /// borders). Apps may use theme-specific colors for the button background and
  /// text based on the style. The style “link” is allowed only for callback
  /// buttons.
  final String? style;

  /// Optional. HTTP or tg:// URL to be opened when the button is pressed. Links
  /// tg://user?id=&lt;user_id&gt; can be used to mention a user by their
  /// identifier without using a username, if this is allowed by their privacy
  /// settings.
  final String? url;

  /// Optional. Data to be sent in a callback query to the bot when the button
  /// is pressed, 1-64 bytes
  final String? callbackData;

  /// Optional. Description of the Web App that will be launched when the user
  /// presses the button. The Web App will be able to send an arbitrary message
  /// on behalf of the user using the method answerWebAppQuery. Available only
  /// in private chats between a user and the bot. Not supported for messages
  /// sent on behalf of a business account.
  final WebAppInfo? webApp;

  /// Optional. An HTTPS URL used to automatically authorize the user. Can be
  /// used as a replacement for the Telegram Login Widget. Not supported for
  /// ephemeral messages.
  final LoginUrl? loginUrl;

  /// Optional. If set, pressing the button will prompt the user to select one
  /// of their chats, open that chat and insert the bot's username and the
  /// specified inline query in the input field. May be empty, in which case
  /// just the bot's username will be inserted. Not supported for messages sent
  /// in channel direct messages chats and on behalf of a business account.
  final String? switchInlineQuery;

  /// Optional. If set, pressing the button will insert the bot's username and
  /// the specified inline query in the current chat's input field. May be
  /// empty, in which case only the bot's username will be inserted. Not
  /// supported in channels and for messages sent in channel direct messages
  /// chats and on behalf of a business account.
  final String? switchInlineQueryCurrentChat;

  /// Optional. If set, pressing the button will prompt the user to select one
  /// of their chats of the specified type, open that chat and insert the bot's
  /// username and the specified inline query in the input field. Not supported
  /// for messages sent in channel direct messages chats and on behalf of a
  /// business account.
  final SwitchInlineQueryChosenChat? switchInlineQueryChosenChat;

  /// Optional. A button that copies the specified text to the clipboard
  final CopyTextButton? copyText;

  /// Optional. If set, then the button is disabled and does nothing
  final DisabledButton? disabled;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text.toJson(),
    'style': ?style,
    'url': ?url,
    'callback_data': ?callbackData,
    'web_app': ?webApp?.toJson(),
    'login_url': ?loginUrl?.toJson(),
    'switch_inline_query': ?switchInlineQuery,
    'switch_inline_query_current_chat': ?switchInlineQueryCurrentChat,
    'switch_inline_query_chosen_chat': ?switchInlineQueryChosenChat?.toJson(),
    'copy_text': ?copyText?.toJson(),
    'disabled': ?disabled?.toJson(),
  };
}

/// This object represents a rich formatted text. Currently, it can be either a
/// String for plain text, an Array of RichText, or any of the following types:
sealed class RichText {
  const RichText();

  /// Reads the member the JSON describes; an unknown one is [UnknownRichText].
  factory RichText.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'bold':
        return RichTextBold.fromJson(json);
      case 'italic':
        return RichTextItalic.fromJson(json);
      case 'underline':
        return RichTextUnderline.fromJson(json);
      case 'strikethrough':
        return RichTextStrikethrough.fromJson(json);
      case 'spoiler':
        return RichTextSpoiler.fromJson(json);
      case 'date_time':
        return RichTextDateTime.fromJson(json);
      case 'text_mention':
        return RichTextTextMention.fromJson(json);
      case 'subscript':
        return RichTextSubscript.fromJson(json);
      case 'superscript':
        return RichTextSuperscript.fromJson(json);
      case 'marked':
        return RichTextMarked.fromJson(json);
      case 'code':
        return RichTextCode.fromJson(json);
      case 'custom_emoji':
        return RichTextCustomEmoji.fromJson(json);
      case 'mathematical_expression':
        return RichTextMathematicalExpression.fromJson(json);
      case 'url':
        return RichTextUrl.fromJson(json);
      case 'email_address':
        return RichTextEmailAddress.fromJson(json);
      case 'phone_number':
        return RichTextPhoneNumber.fromJson(json);
      case 'bank_card_number':
        return RichTextBankCardNumber.fromJson(json);
      case 'ton_address':
        return RichTextTonAddress.fromJson(json);
      case 'mention':
        return RichTextMention.fromJson(json);
      case 'hashtag':
        return RichTextHashtag.fromJson(json);
      case 'cashtag':
        return RichTextCashtag.fromJson(json);
      case 'bot_command':
        return RichTextBotCommand.fromJson(json);
      case 'button':
        return RichTextButton.fromJson(json);
      case 'anchor':
        return RichTextAnchor.fromJson(json);
      case 'anchor_link':
        return RichTextAnchorLink.fromJson(json);
      case 'reference':
        return RichTextReference.fromJson(json);
      case 'reference_link':
        return RichTextReferenceLink.fromJson(json);
      default:
        return UnknownRichText(json);
    }
  }

  /// The kind of RichText.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A RichText of a kind newer than the model, kept as Telegram sent it.
final class UnknownRichText extends RichText {
  /// The member [json].
  const UnknownRichText(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// A bold text.
final class RichTextBold implements RichText {
  /// A RichTextBold of its fields.
  const RichTextBold({required this.text});

  /// Reads a RichTextBold from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextBold.fromJson(Map<String, Object?> json) => RichTextBold(
    text: RichText.fromJson(json['text']! as Map<String, Object?>),
  );

  /// The text
  final RichText text;

  @override
  String get type => 'bold';

  @override
  Map<String, Object?> toJson() => {'type': 'bold', 'text': text.toJson()};
}

/// An italicized text.
final class RichTextItalic implements RichText {
  /// A RichTextItalic of its fields.
  const RichTextItalic({required this.text});

  /// Reads a RichTextItalic from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextItalic.fromJson(Map<String, Object?> json) => RichTextItalic(
    text: RichText.fromJson(json['text']! as Map<String, Object?>),
  );

  /// The text
  final RichText text;

  @override
  String get type => 'italic';

  @override
  Map<String, Object?> toJson() => {'type': 'italic', 'text': text.toJson()};
}

/// An underlined text.
final class RichTextUnderline implements RichText {
  /// A RichTextUnderline of its fields.
  const RichTextUnderline({required this.text});

  /// Reads a RichTextUnderline from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextUnderline.fromJson(Map<String, Object?> json) =>
      RichTextUnderline(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// The text
  final RichText text;

  @override
  String get type => 'underline';

  @override
  Map<String, Object?> toJson() => {'type': 'underline', 'text': text.toJson()};
}

/// A strikethrough text.
final class RichTextStrikethrough implements RichText {
  /// A RichTextStrikethrough of its fields.
  const RichTextStrikethrough({required this.text});

  /// Reads a RichTextStrikethrough from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextStrikethrough.fromJson(Map<String, Object?> json) =>
      RichTextStrikethrough(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// The text
  final RichText text;

  @override
  String get type => 'strikethrough';

  @override
  Map<String, Object?> toJson() => {
    'type': 'strikethrough',
    'text': text.toJson(),
  };
}

/// A text covered by a spoiler.
final class RichTextSpoiler implements RichText {
  /// A RichTextSpoiler of its fields.
  const RichTextSpoiler({required this.text});

  /// Reads a RichTextSpoiler from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextSpoiler.fromJson(Map<String, Object?> json) =>
      RichTextSpoiler(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// The text
  final RichText text;

  @override
  String get type => 'spoiler';

  @override
  Map<String, Object?> toJson() => {'type': 'spoiler', 'text': text.toJson()};
}

/// Formatted date and time.
final class RichTextDateTime implements RichText {
  /// A RichTextDateTime of its fields.
  const RichTextDateTime({
    required this.text,
    required this.unixTime,
    required this.dateTimeFormat,
  });

  /// Reads a RichTextDateTime from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextDateTime.fromJson(Map<String, Object?> json) =>
      RichTextDateTime(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        unixTime: (json['unix_time']! as num).toInt(),
        dateTimeFormat: json['date_time_format']! as String,
      );

  /// The text
  final RichText text;

  /// The Unix time associated with the entity
  final int unixTime;

  /// The string that defines the formatting of the date and time. See date-time
  /// entity formatting for more details.
  final String dateTimeFormat;

  @override
  String get type => 'date_time';

  @override
  Map<String, Object?> toJson() => {
    'type': 'date_time',
    'text': text.toJson(),
    'unix_time': unixTime,
    'date_time_format': dateTimeFormat,
  };
}

/// A mention of a Telegram user by their identifier.
final class RichTextTextMention implements RichText {
  /// A RichTextTextMention of its fields.
  const RichTextTextMention({required this.text, required this.user});

  /// Reads a RichTextTextMention from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextTextMention.fromJson(Map<String, Object?> json) =>
      RichTextTextMention(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        user: User.fromJson(json['user']! as Map<String, Object?>),
      );

  /// The text
  final RichText text;

  /// The mentioned user
  final User user;

  @override
  String get type => 'text_mention';

  @override
  Map<String, Object?> toJson() => {
    'type': 'text_mention',
    'text': text.toJson(),
    'user': user.toJson(),
  };
}

/// A subscript text.
final class RichTextSubscript implements RichText {
  /// A RichTextSubscript of its fields.
  const RichTextSubscript({required this.text});

  /// Reads a RichTextSubscript from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextSubscript.fromJson(Map<String, Object?> json) =>
      RichTextSubscript(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// The text
  final RichText text;

  @override
  String get type => 'subscript';

  @override
  Map<String, Object?> toJson() => {'type': 'subscript', 'text': text.toJson()};
}

/// A superscript text.
final class RichTextSuperscript implements RichText {
  /// A RichTextSuperscript of its fields.
  const RichTextSuperscript({required this.text});

  /// Reads a RichTextSuperscript from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextSuperscript.fromJson(Map<String, Object?> json) =>
      RichTextSuperscript(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// The text
  final RichText text;

  @override
  String get type => 'superscript';

  @override
  Map<String, Object?> toJson() => {
    'type': 'superscript',
    'text': text.toJson(),
  };
}

/// A marked text.
final class RichTextMarked implements RichText {
  /// A RichTextMarked of its fields.
  const RichTextMarked({required this.text});

  /// Reads a RichTextMarked from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextMarked.fromJson(Map<String, Object?> json) => RichTextMarked(
    text: RichText.fromJson(json['text']! as Map<String, Object?>),
  );

  /// The text
  final RichText text;

  @override
  String get type => 'marked';

  @override
  Map<String, Object?> toJson() => {'type': 'marked', 'text': text.toJson()};
}

/// A monowidth text.
final class RichTextCode implements RichText {
  /// A RichTextCode of its fields.
  const RichTextCode({required this.text});

  /// Reads a RichTextCode from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextCode.fromJson(Map<String, Object?> json) => RichTextCode(
    text: RichText.fromJson(json['text']! as Map<String, Object?>),
  );

  /// The text
  final RichText text;

  @override
  String get type => 'code';

  @override
  Map<String, Object?> toJson() => {'type': 'code', 'text': text.toJson()};
}

/// A custom emoji.
final class RichTextCustomEmoji implements RichText {
  /// A RichTextCustomEmoji of its fields.
  const RichTextCustomEmoji({
    required this.customEmojiId,
    required this.alternativeText,
  });

  /// Reads a RichTextCustomEmoji from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextCustomEmoji.fromJson(Map<String, Object?> json) =>
      RichTextCustomEmoji(
        customEmojiId: json['custom_emoji_id']! as String,
        alternativeText: json['alternative_text']! as String,
      );

  /// Unique identifier of the custom emoji. Use getCustomEmojiStickers to get
  /// full information about the sticker.
  final String customEmojiId;

  /// Alternative emoji for the custom emoji
  final String alternativeText;

  @override
  String get type => 'custom_emoji';

  @override
  Map<String, Object?> toJson() => {
    'type': 'custom_emoji',
    'custom_emoji_id': customEmojiId,
    'alternative_text': alternativeText,
  };
}

/// A mathematical expression.
final class RichTextMathematicalExpression implements RichText {
  /// A RichTextMathematicalExpression of its fields.
  const RichTextMathematicalExpression({required this.expression});

  /// Reads a RichTextMathematicalExpression from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory RichTextMathematicalExpression.fromJson(Map<String, Object?> json) =>
      RichTextMathematicalExpression(expression: json['expression']! as String);

  /// The expression in LaTeX format
  final String expression;

  @override
  String get type => 'mathematical_expression';

  @override
  Map<String, Object?> toJson() => {
    'type': 'mathematical_expression',
    'expression': expression,
  };
}

/// A text with a link.
final class RichTextUrl implements RichText {
  /// A RichTextUrl of its fields.
  const RichTextUrl({required this.text, required this.url});

  /// Reads a RichTextUrl from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextUrl.fromJson(Map<String, Object?> json) => RichTextUrl(
    text: RichText.fromJson(json['text']! as Map<String, Object?>),
    url: json['url']! as String,
  );

  /// The text
  final RichText text;

  /// URL of the link
  final String url;

  @override
  String get type => 'url';

  @override
  Map<String, Object?> toJson() => {
    'type': 'url',
    'text': text.toJson(),
    'url': url,
  };
}

/// A text with an email address.
final class RichTextEmailAddress implements RichText {
  /// A RichTextEmailAddress of its fields.
  const RichTextEmailAddress({required this.text, required this.emailAddress});

  /// Reads a RichTextEmailAddress from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextEmailAddress.fromJson(Map<String, Object?> json) =>
      RichTextEmailAddress(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        emailAddress: json['email_address']! as String,
      );

  /// The text
  final RichText text;

  /// The email address
  final String emailAddress;

  @override
  String get type => 'email_address';

  @override
  Map<String, Object?> toJson() => {
    'type': 'email_address',
    'text': text.toJson(),
    'email_address': emailAddress,
  };
}

/// A text with a phone number.
final class RichTextPhoneNumber implements RichText {
  /// A RichTextPhoneNumber of its fields.
  const RichTextPhoneNumber({required this.text, required this.phoneNumber});

  /// Reads a RichTextPhoneNumber from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextPhoneNumber.fromJson(Map<String, Object?> json) =>
      RichTextPhoneNumber(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        phoneNumber: json['phone_number']! as String,
      );

  /// The text
  final RichText text;

  /// The phone number
  final String phoneNumber;

  @override
  String get type => 'phone_number';

  @override
  Map<String, Object?> toJson() => {
    'type': 'phone_number',
    'text': text.toJson(),
    'phone_number': phoneNumber,
  };
}

/// A text with a bank card number.
final class RichTextBankCardNumber implements RichText {
  /// A RichTextBankCardNumber of its fields.
  const RichTextBankCardNumber({
    required this.text,
    required this.bankCardNumber,
  });

  /// Reads a RichTextBankCardNumber from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory RichTextBankCardNumber.fromJson(Map<String, Object?> json) =>
      RichTextBankCardNumber(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        bankCardNumber: json['bank_card_number']! as String,
      );

  /// The text
  final RichText text;

  /// The bank card number
  final String bankCardNumber;

  @override
  String get type => 'bank_card_number';

  @override
  Map<String, Object?> toJson() => {
    'type': 'bank_card_number',
    'text': text.toJson(),
    'bank_card_number': bankCardNumber,
  };
}

/// An address in the TON blockchain.
final class RichTextTonAddress implements RichText {
  /// A RichTextTonAddress of its fields.
  const RichTextTonAddress({required this.text, required this.address});

  /// Reads a RichTextTonAddress from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextTonAddress.fromJson(Map<String, Object?> json) =>
      RichTextTonAddress(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        address: json['address']! as String,
      );

  /// Text of the address
  final RichText text;

  /// The address
  final String address;

  @override
  String get type => 'ton_address';

  @override
  Map<String, Object?> toJson() => {
    'type': 'ton_address',
    'text': text.toJson(),
    'address': address,
  };
}

/// A mention by a username.
final class RichTextMention implements RichText {
  /// A RichTextMention of its fields.
  const RichTextMention({required this.text, required this.username});

  /// Reads a RichTextMention from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextMention.fromJson(Map<String, Object?> json) =>
      RichTextMention(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        username: json['username']! as String,
      );

  /// The text
  final RichText text;

  /// The username
  final String username;

  @override
  String get type => 'mention';

  @override
  Map<String, Object?> toJson() => {
    'type': 'mention',
    'text': text.toJson(),
    'username': username,
  };
}

/// A hashtag.
final class RichTextHashtag implements RichText {
  /// A RichTextHashtag of its fields.
  const RichTextHashtag({required this.text, required this.hashtag});

  /// Reads a RichTextHashtag from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextHashtag.fromJson(Map<String, Object?> json) =>
      RichTextHashtag(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        hashtag: json['hashtag']! as String,
      );

  /// The text
  final RichText text;

  /// The hashtag
  final String hashtag;

  @override
  String get type => 'hashtag';

  @override
  Map<String, Object?> toJson() => {
    'type': 'hashtag',
    'text': text.toJson(),
    'hashtag': hashtag,
  };
}

/// A cashtag.
final class RichTextCashtag implements RichText {
  /// A RichTextCashtag of its fields.
  const RichTextCashtag({required this.text, required this.cashtag});

  /// Reads a RichTextCashtag from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextCashtag.fromJson(Map<String, Object?> json) =>
      RichTextCashtag(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        cashtag: json['cashtag']! as String,
      );

  /// The text
  final RichText text;

  /// The cashtag
  final String cashtag;

  @override
  String get type => 'cashtag';

  @override
  Map<String, Object?> toJson() => {
    'type': 'cashtag',
    'text': text.toJson(),
    'cashtag': cashtag,
  };
}

/// A bot command.
final class RichTextBotCommand implements RichText {
  /// A RichTextBotCommand of its fields.
  const RichTextBotCommand({required this.text, required this.botCommand});

  /// Reads a RichTextBotCommand from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextBotCommand.fromJson(Map<String, Object?> json) =>
      RichTextBotCommand(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        botCommand: json['bot_command']! as String,
      );

  /// The text
  final RichText text;

  /// The bot command
  final String botCommand;

  @override
  String get type => 'bot_command';

  @override
  Map<String, Object?> toJson() => {
    'type': 'bot_command',
    'text': text.toJson(),
    'bot_command': botCommand,
  };
}

/// A button.
final class RichTextButton implements RichText {
  /// A RichTextButton of its fields.
  const RichTextButton({required this.button});

  /// Reads a RichTextButton from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextButton.fromJson(Map<String, Object?> json) => RichTextButton(
    button: RichMessageButton.fromJson(json['button']! as Map<String, Object?>),
  );

  /// The button
  final RichMessageButton button;

  @override
  String get type => 'button';

  @override
  Map<String, Object?> toJson() => {
    'type': 'button',
    'button': button.toJson(),
  };
}

/// An anchor.
final class RichTextAnchor implements RichText {
  /// A RichTextAnchor of its fields.
  const RichTextAnchor({required this.name});

  /// Reads a RichTextAnchor from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextAnchor.fromJson(Map<String, Object?> json) =>
      RichTextAnchor(name: json['name']! as String);

  /// The name of the anchor
  final String name;

  @override
  String get type => 'anchor';

  @override
  Map<String, Object?> toJson() => {'type': 'anchor', 'name': name};
}

/// A link to an anchor.
final class RichTextAnchorLink implements RichText {
  /// A RichTextAnchorLink of its fields.
  const RichTextAnchorLink({required this.text, required this.anchorName});

  /// Reads a RichTextAnchorLink from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextAnchorLink.fromJson(Map<String, Object?> json) =>
      RichTextAnchorLink(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        anchorName: json['anchor_name']! as String,
      );

  /// The link text
  final RichText text;

  /// The name of the anchor. If the name is empty, then the link brings the
  /// user back to the top of the message.
  final String anchorName;

  @override
  String get type => 'anchor_link';

  @override
  Map<String, Object?> toJson() => {
    'type': 'anchor_link',
    'text': text.toJson(),
    'anchor_name': anchorName,
  };
}

/// A reference.
final class RichTextReference implements RichText {
  /// A RichTextReference of its fields.
  const RichTextReference({required this.text, required this.name});

  /// Reads a RichTextReference from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichTextReference.fromJson(Map<String, Object?> json) =>
      RichTextReference(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        name: json['name']! as String,
      );

  /// Text of the reference
  final RichText text;

  /// The name of the reference
  final String name;

  @override
  String get type => 'reference';

  @override
  Map<String, Object?> toJson() => {
    'type': 'reference',
    'text': text.toJson(),
    'name': name,
  };
}

/// A link to a reference.
final class RichTextReferenceLink implements RichText {
  /// A RichTextReferenceLink of its fields.
  const RichTextReferenceLink({
    required this.text,
    required this.referenceName,
  });

  /// Reads a RichTextReferenceLink from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichTextReferenceLink.fromJson(Map<String, Object?> json) =>
      RichTextReferenceLink(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        referenceName: json['reference_name']! as String,
      );

  /// The link text
  final RichText text;

  /// The name of the reference
  final String referenceName;

  @override
  String get type => 'reference_link';

  @override
  Map<String, Object?> toJson() => {
    'type': 'reference_link',
    'text': text.toJson(),
    'reference_name': referenceName,
  };
}

/// Caption of a rich formatted block.
final class RichBlockCaption {
  /// A RichBlockCaption of its fields.
  const RichBlockCaption({required this.text, this.credit});

  /// Reads a RichBlockCaption from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockCaption.fromJson(Map<String, Object?> json) =>
      RichBlockCaption(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        credit: json['credit'] == null
            ? null
            : RichText.fromJson(json['credit']! as Map<String, Object?>),
      );

  /// Block caption
  final RichText text;

  /// Optional. Block credit which corresponds to the HTML tag &lt;cite&gt;
  final RichText? credit;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text.toJson(),
    'credit': ?credit?.toJson(),
  };
}

/// Cell in a table.
final class RichBlockTableCell {
  /// A RichBlockTableCell of its fields.
  const RichBlockTableCell({
    required this.align,
    required this.valign,
    this.text,
    this.isHeader,
    this.colspan,
    this.rowspan,
  });

  /// Reads a RichBlockTableCell from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichBlockTableCell.fromJson(
    Map<String, Object?> json,
  ) => RichBlockTableCell(
    text: json['text'] == null
        ? null
        : RichText.fromJson(json['text']! as Map<String, Object?>),
    isHeader: json['is_header'] == null ? null : json['is_header']! as bool,
    colspan: json['colspan'] == null ? null : (json['colspan']! as num).toInt(),
    rowspan: json['rowspan'] == null ? null : (json['rowspan']! as num).toInt(),
    align: json['align']! as String,
    valign: json['valign']! as String,
  );

  /// Optional. Text in the cell. If omitted, then the cell is invisible.
  final RichText? text;

  /// Optional. True, if the cell is a header cell
  final bool? isHeader;

  /// Optional. The number of columns the cell spans if it is bigger than 1
  final int? colspan;

  /// Optional. The number of rows the cell spans if it is bigger than 1
  final int? rowspan;

  /// Horizontal cell content alignment. Currently, must be one of “left”,
  /// “center”, or “right”.
  final String align;

  /// Vertical cell content alignment. Currently, must be one of “top”,
  /// “middle”, or “bottom”.
  final String valign;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': ?text?.toJson(),
    'is_header': ?isHeader,
    'colspan': ?colspan,
    'rowspan': ?rowspan,
    'align': align,
    'valign': valign,
  };
}

/// An item of a list.
final class RichBlockListItem {
  /// A RichBlockListItem of its fields.
  const RichBlockListItem({
    required this.label,
    required this.blocks,
    this.hasCheckbox,
    this.isChecked,
    this.value,
    this.type,
  });

  /// Reads a RichBlockListItem from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockListItem.fromJson(Map<String, Object?> json) =>
      RichBlockListItem(
        label: json['label']! as String,
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            RichBlock.fromJson(e! as Map<String, Object?>),
        ],
        hasCheckbox: json['has_checkbox'] == null
            ? null
            : json['has_checkbox']! as bool,
        isChecked: json['is_checked'] == null
            ? null
            : json['is_checked']! as bool,
        value: json['value'] == null ? null : (json['value']! as num).toInt(),
        type: json['type'] == null ? null : json['type']! as String,
      );

  /// Label of the item
  final String label;

  /// The content of the item
  final List<RichBlock> blocks;

  /// Optional. True, if the item has a checkbox
  final bool? hasCheckbox;

  /// Optional. True, if the item has a checked checkbox
  final bool? isChecked;

  /// Optional. For ordered lists, the numeric value of the item label
  final int? value;

  /// Optional. For ordered lists, the type of the item label; must be one of
  /// “a” for lowercase letters, “A” for uppercase letters, “i” for lowercase
  /// Roman numerals, “I” for uppercase Roman numerals, or “1” for decimal
  /// numbers
  final String? type;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'label': label,
    'blocks': [for (final e in blocks) e.toJson()],
    'has_checkbox': ?hasCheckbox,
    'is_checked': ?isChecked,
    'value': ?value,
    'type': ?type,
  };
}

/// This object represents a block in a rich formatted message. Currently, it
/// can be any of the following types:
sealed class RichBlock {
  const RichBlock();

  /// Reads the member the JSON describes; an unknown one is [UnknownRichBlock].
  factory RichBlock.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'paragraph':
        return RichBlockParagraph.fromJson(json);
      case 'heading':
        return RichBlockSectionHeading.fromJson(json);
      case 'pre':
        return RichBlockPreformatted.fromJson(json);
      case 'footer':
        return RichBlockFooter.fromJson(json);
      case 'divider':
        return RichBlockDivider.fromJson(json);
      case 'mathematical_expression':
        return RichBlockMathematicalExpression.fromJson(json);
      case 'anchor':
        return RichBlockAnchor.fromJson(json);
      case 'list':
        return RichBlockList.fromJson(json);
      case 'blockquote':
        return RichBlockBlockQuotation.fromJson(json);
      case 'expandable_blockquote':
        return RichBlockExpandableBlockQuotation.fromJson(json);
      case 'pullquote':
        return RichBlockPullQuotation.fromJson(json);
      case 'collage':
        return RichBlockCollage.fromJson(json);
      case 'slideshow':
        return RichBlockSlideshow.fromJson(json);
      case 'table':
        return RichBlockTable.fromJson(json);
      case 'details':
        return RichBlockDetails.fromJson(json);
      case 'map':
        return RichBlockMap.fromJson(json);
      case 'buttons':
        return RichBlockButtons.fromJson(json);
      case 'animation':
        return RichBlockAnimation.fromJson(json);
      case 'audio':
        return RichBlockAudio.fromJson(json);
      case 'document':
        return RichBlockDocument.fromJson(json);
      case 'photo':
        return RichBlockPhoto.fromJson(json);
      case 'video':
        return RichBlockVideo.fromJson(json);
      case 'voice_note':
        return RichBlockVoiceNote.fromJson(json);
      case 'thinking':
        return RichBlockThinking.fromJson(json);
      default:
        return UnknownRichBlock(json);
    }
  }

  /// The kind of RichBlock.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A RichBlock of a kind newer than the model, kept as Telegram sent it.
final class UnknownRichBlock extends RichBlock {
  /// The member [json].
  const UnknownRichBlock(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// A text paragraph, corresponding to the HTML tag &lt;p&gt;.
final class RichBlockParagraph implements RichBlock {
  /// A RichBlockParagraph of its fields.
  const RichBlockParagraph({required this.text});

  /// Reads a RichBlockParagraph from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichBlockParagraph.fromJson(Map<String, Object?> json) =>
      RichBlockParagraph(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// Text of the block
  final RichText text;

  @override
  String get type => 'paragraph';

  @override
  Map<String, Object?> toJson() => {'type': 'paragraph', 'text': text.toJson()};
}

/// A section heading, corresponding to the HTML tags &lt;h1&gt;, &lt;h2&gt;,
/// &lt;h3&gt;, &lt;h4&gt;, &lt;h5&gt;, or &lt;h6&gt;.
final class RichBlockSectionHeading implements RichBlock {
  /// A RichBlockSectionHeading of its fields.
  const RichBlockSectionHeading({required this.text, required this.size});

  /// Reads a RichBlockSectionHeading from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory RichBlockSectionHeading.fromJson(Map<String, Object?> json) =>
      RichBlockSectionHeading(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        size: (json['size']! as num).toInt(),
      );

  /// Text of the block
  final RichText text;

  /// Relative size of the text font; 1-6, 1 is the largest, 6 is the smallest
  final int size;

  @override
  String get type => 'heading';

  @override
  Map<String, Object?> toJson() => {
    'type': 'heading',
    'text': text.toJson(),
    'size': size,
  };
}

/// A preformatted text block, corresponding to the nested HTML tags &lt;pre&gt;
/// and &lt;code&gt;.
final class RichBlockPreformatted implements RichBlock {
  /// A RichBlockPreformatted of its fields.
  const RichBlockPreformatted({required this.text, this.language});

  /// Reads a RichBlockPreformatted from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichBlockPreformatted.fromJson(Map<String, Object?> json) =>
      RichBlockPreformatted(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        language: json['language'] == null ? null : json['language']! as String,
      );

  /// Text of the block
  final RichText text;

  /// Optional. The programming language of the text
  final String? language;

  @override
  String get type => 'pre';

  @override
  Map<String, Object?> toJson() => {
    'type': 'pre',
    'text': text.toJson(),
    'language': ?language,
  };
}

/// A footer, corresponding to the HTML tag &lt;footer&gt;.
final class RichBlockFooter implements RichBlock {
  /// A RichBlockFooter of its fields.
  const RichBlockFooter({required this.text});

  /// Reads a RichBlockFooter from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockFooter.fromJson(Map<String, Object?> json) =>
      RichBlockFooter(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// Text of the block
  final RichText text;

  @override
  String get type => 'footer';

  @override
  Map<String, Object?> toJson() => {'type': 'footer', 'text': text.toJson()};
}

/// A divider, corresponding to the HTML tag &lt;hr/&gt;.
final class RichBlockDivider implements RichBlock {
  /// A RichBlockDivider of its fields.
  const RichBlockDivider();

  /// Reads a RichBlockDivider from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockDivider.fromJson(Map<String, Object?> _) =>
      const RichBlockDivider();

  @override
  String get type => 'divider';

  @override
  Map<String, Object?> toJson() => {'type': 'divider'};
}

/// A block with a mathematical expression in LaTeX format, corresponding to the
/// custom HTML tag &lt;tg-math-block&gt;.
final class RichBlockMathematicalExpression implements RichBlock {
  /// A RichBlockMathematicalExpression of its fields.
  const RichBlockMathematicalExpression({required this.expression});

  /// Reads a RichBlockMathematicalExpression from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory RichBlockMathematicalExpression.fromJson(Map<String, Object?> json) =>
      RichBlockMathematicalExpression(
        expression: json['expression']! as String,
      );

  /// The mathematical expression in LaTeX format
  final String expression;

  @override
  String get type => 'mathematical_expression';

  @override
  Map<String, Object?> toJson() => {
    'type': 'mathematical_expression',
    'expression': expression,
  };
}

/// A block with an anchor, corresponding to the HTML tag &lt;a&gt; with the
/// attribute name.
final class RichBlockAnchor implements RichBlock {
  /// A RichBlockAnchor of its fields.
  const RichBlockAnchor({required this.name});

  /// Reads a RichBlockAnchor from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockAnchor.fromJson(Map<String, Object?> json) =>
      RichBlockAnchor(name: json['name']! as String);

  /// The name of the anchor
  final String name;

  @override
  String get type => 'anchor';

  @override
  Map<String, Object?> toJson() => {'type': 'anchor', 'name': name};
}

/// A list of blocks, corresponding to the HTML tag &lt;ul&gt; or &lt;ol&gt;
/// with multiple nested tags &lt;li&gt;.
final class RichBlockList implements RichBlock {
  /// A RichBlockList of its fields.
  const RichBlockList({required this.items});

  /// Reads a RichBlockList from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockList.fromJson(Map<String, Object?> json) => RichBlockList(
    items: [
      for (final e in json['items']! as List<Object?>)
        RichBlockListItem.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Items of the list
  final List<RichBlockListItem> items;

  @override
  String get type => 'list';

  @override
  Map<String, Object?> toJson() => {
    'type': 'list',
    'items': [for (final e in items) e.toJson()],
  };
}

/// A block quotation, corresponding to the HTML tag &lt;blockquote&gt;.
final class RichBlockBlockQuotation implements RichBlock {
  /// A RichBlockBlockQuotation of its fields.
  const RichBlockBlockQuotation({required this.blocks, this.credit});

  /// Reads a RichBlockBlockQuotation from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory RichBlockBlockQuotation.fromJson(Map<String, Object?> json) =>
      RichBlockBlockQuotation(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            RichBlock.fromJson(e! as Map<String, Object?>),
        ],
        credit: json['credit'] == null
            ? null
            : RichText.fromJson(json['credit']! as Map<String, Object?>),
      );

  /// Content of the block
  final List<RichBlock> blocks;

  /// Optional. Credit of the block
  final RichText? credit;

  @override
  String get type => 'blockquote';

  @override
  Map<String, Object?> toJson() => {
    'type': 'blockquote',
    'blocks': [for (final e in blocks) e.toJson()],
    'credit': ?credit?.toJson(),
  };
}

/// A block quotation, corresponding to the HTML tag &lt;blockquote&gt; with the
/// custom attribute "expandable".
final class RichBlockExpandableBlockQuotation implements RichBlock {
  /// A RichBlockExpandableBlockQuotation of its fields.
  const RichBlockExpandableBlockQuotation({required this.blocks, this.credit});

  /// Reads a RichBlockExpandableBlockQuotation from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory RichBlockExpandableBlockQuotation.fromJson(
    Map<String, Object?> json,
  ) => RichBlockExpandableBlockQuotation(
    blocks: [
      for (final e in json['blocks']! as List<Object?>)
        RichBlock.fromJson(e! as Map<String, Object?>),
    ],
    credit: json['credit'] == null
        ? null
        : RichText.fromJson(json['credit']! as Map<String, Object?>),
  );

  /// Content of the block
  final List<RichBlock> blocks;

  /// Optional. Credit of the block
  final RichText? credit;

  @override
  String get type => 'expandable_blockquote';

  @override
  Map<String, Object?> toJson() => {
    'type': 'expandable_blockquote',
    'blocks': [for (final e in blocks) e.toJson()],
    'credit': ?credit?.toJson(),
  };
}

/// A quotation with centered text, loosely corresponding to the HTML tag
/// &lt;aside&gt;.
final class RichBlockPullQuotation implements RichBlock {
  /// A RichBlockPullQuotation of its fields.
  const RichBlockPullQuotation({required this.text, this.credit});

  /// Reads a RichBlockPullQuotation from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory RichBlockPullQuotation.fromJson(Map<String, Object?> json) =>
      RichBlockPullQuotation(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        credit: json['credit'] == null
            ? null
            : RichText.fromJson(json['credit']! as Map<String, Object?>),
      );

  /// Text of the block
  final RichText text;

  /// Optional. Credit of the block
  final RichText? credit;

  @override
  String get type => 'pullquote';

  @override
  Map<String, Object?> toJson() => {
    'type': 'pullquote',
    'text': text.toJson(),
    'credit': ?credit?.toJson(),
  };
}

/// A collage, corresponding to the custom HTML tag &lt;tg-collage&gt;.
final class RichBlockCollage implements RichBlock {
  /// A RichBlockCollage of its fields.
  const RichBlockCollage({required this.blocks, this.caption});

  /// Reads a RichBlockCollage from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockCollage.fromJson(Map<String, Object?> json) =>
      RichBlockCollage(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            RichBlock.fromJson(e! as Map<String, Object?>),
        ],
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// Elements of the collage
  final List<RichBlock> blocks;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'collage';

  @override
  Map<String, Object?> toJson() => {
    'type': 'collage',
    'blocks': [for (final e in blocks) e.toJson()],
    'caption': ?caption?.toJson(),
  };
}

/// A slideshow, corresponding to the custom HTML tag &lt;tg-slideshow&gt;.
final class RichBlockSlideshow implements RichBlock {
  /// A RichBlockSlideshow of its fields.
  const RichBlockSlideshow({required this.blocks, this.caption});

  /// Reads a RichBlockSlideshow from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichBlockSlideshow.fromJson(Map<String, Object?> json) =>
      RichBlockSlideshow(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            RichBlock.fromJson(e! as Map<String, Object?>),
        ],
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// Elements of the slideshow
  final List<RichBlock> blocks;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'slideshow';

  @override
  Map<String, Object?> toJson() => {
    'type': 'slideshow',
    'blocks': [for (final e in blocks) e.toJson()],
    'caption': ?caption?.toJson(),
  };
}

/// A table, corresponding to the HTML tag &lt;table&gt;.
final class RichBlockTable implements RichBlock {
  /// A RichBlockTable of its fields.
  const RichBlockTable({
    required this.cells,
    this.isBordered,
    this.isStriped,
    this.isCompact,
    this.caption,
  });

  /// Reads a RichBlockTable from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockTable.fromJson(Map<String, Object?> json) => RichBlockTable(
    cells: [
      for (final e in json['cells']! as List<Object?>)
        [
          for (final e in e! as List<Object?>)
            RichBlockTableCell.fromJson(e! as Map<String, Object?>),
        ],
    ],
    isBordered: json['is_bordered'] == null
        ? null
        : json['is_bordered']! as bool,
    isStriped: json['is_striped'] == null ? null : json['is_striped']! as bool,
    isCompact: json['is_compact'] == null ? null : json['is_compact']! as bool,
    caption: json['caption'] == null
        ? null
        : RichText.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// Cells of the table
  final List<List<RichBlockTableCell>> cells;

  /// Optional. True, if the table has borders
  final bool? isBordered;

  /// Optional. True, if the table is striped
  final bool? isStriped;

  /// Optional. True, if table cells have smaller indents
  final bool? isCompact;

  /// Optional. Caption of the table
  final RichText? caption;

  @override
  String get type => 'table';

  @override
  Map<String, Object?> toJson() => {
    'type': 'table',
    'cells': [
      for (final e in cells) [for (final e in e) e.toJson()],
    ],
    'is_bordered': ?isBordered,
    'is_striped': ?isStriped,
    'is_compact': ?isCompact,
    'caption': ?caption?.toJson(),
  };
}

/// An expandable block for details disclosure, corresponding to the HTML tag
/// &lt;details&gt;.
final class RichBlockDetails implements RichBlock {
  /// A RichBlockDetails of its fields.
  const RichBlockDetails({
    required this.summary,
    required this.blocks,
    this.isOpen,
  });

  /// Reads a RichBlockDetails from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockDetails.fromJson(Map<String, Object?> json) =>
      RichBlockDetails(
        summary: RichText.fromJson(json['summary']! as Map<String, Object?>),
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            RichBlock.fromJson(e! as Map<String, Object?>),
        ],
        isOpen: json['is_open'] == null ? null : json['is_open']! as bool,
      );

  /// Always shown summary of the block
  final RichText summary;

  /// Content of the block
  final List<RichBlock> blocks;

  /// Optional. True, if the content of the block is visible by default
  final bool? isOpen;

  @override
  String get type => 'details';

  @override
  Map<String, Object?> toJson() => {
    'type': 'details',
    'summary': summary.toJson(),
    'blocks': [for (final e in blocks) e.toJson()],
    'is_open': ?isOpen,
  };
}

/// A block with a map, corresponding to the custom HTML tag &lt;tg-map&gt;.
final class RichBlockMap implements RichBlock {
  /// A RichBlockMap of its fields.
  const RichBlockMap({
    required this.location,
    required this.zoom,
    required this.width,
    required this.height,
    this.caption,
  });

  /// Reads a RichBlockMap from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockMap.fromJson(Map<String, Object?> json) => RichBlockMap(
    location: Location.fromJson(json['location']! as Map<String, Object?>),
    zoom: (json['zoom']! as num).toInt(),
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    caption: json['caption'] == null
        ? null
        : RichBlockCaption.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// Location of the center of the map
  final Location location;

  /// Map zoom level
  final int zoom;

  /// Expected width of the map
  final int width;

  /// Expected height of the map
  final int height;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'map';

  @override
  Map<String, Object?> toJson() => {
    'type': 'map',
    'location': location.toJson(),
    'zoom': zoom,
    'width': width,
    'height': height,
    'caption': ?caption?.toJson(),
  };
}

/// A block containing a list of buttons that are shown in one row,
/// corresponding to the custom HTML tag &lt;tg-button-row&gt;.
final class RichBlockButtons implements RichBlock {
  /// A RichBlockButtons of its fields.
  const RichBlockButtons({required this.buttons, this.align});

  /// Reads a RichBlockButtons from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockButtons.fromJson(Map<String, Object?> json) =>
      RichBlockButtons(
        buttons: [
          for (final e in json['buttons']! as List<Object?>)
            RichMessageButton.fromJson(e! as Map<String, Object?>),
        ],
        align: json['align'] == null ? null : json['align']! as String,
      );

  /// The buttons
  final List<RichMessageButton> buttons;

  /// Optional. Horizontal alignment of the buttons. Currently, must be one of
  /// “left”, “center”, or “right”.
  final String? align;

  @override
  String get type => 'buttons';

  @override
  Map<String, Object?> toJson() => {
    'type': 'buttons',
    'buttons': [for (final e in buttons) e.toJson()],
    'align': ?align,
  };
}

/// A block with an animation, corresponding to the HTML tag &lt;video&gt;.
final class RichBlockAnimation implements RichBlock {
  /// A RichBlockAnimation of its fields.
  const RichBlockAnimation({
    required this.animation,
    this.hasSpoiler,
    this.caption,
  });

  /// Reads a RichBlockAnimation from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichBlockAnimation.fromJson(
    Map<String, Object?> json,
  ) => RichBlockAnimation(
    animation: Animation.fromJson(json['animation']! as Map<String, Object?>),
    hasSpoiler: json['has_spoiler'] == null
        ? null
        : json['has_spoiler']! as bool,
    caption: json['caption'] == null
        ? null
        : RichBlockCaption.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// The animation
  final Animation animation;

  /// Optional. True, if the media preview is covered by a spoiler animation
  final bool? hasSpoiler;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'animation';

  @override
  Map<String, Object?> toJson() => {
    'type': 'animation',
    'animation': animation.toJson(),
    'has_spoiler': ?hasSpoiler,
    'caption': ?caption?.toJson(),
  };
}

/// A block with a music file, corresponding to the HTML tag &lt;audio&gt;.
final class RichBlockAudio implements RichBlock {
  /// A RichBlockAudio of its fields.
  const RichBlockAudio({required this.audio, this.caption});

  /// Reads a RichBlockAudio from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockAudio.fromJson(Map<String, Object?> json) => RichBlockAudio(
    audio: Audio.fromJson(json['audio']! as Map<String, Object?>),
    caption: json['caption'] == null
        ? null
        : RichBlockCaption.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// The audio
  final Audio audio;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'audio';

  @override
  Map<String, Object?> toJson() => {
    'type': 'audio',
    'audio': audio.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a general file, corresponding to the custom HTML tag
/// &lt;tg-document&gt;.
final class RichBlockDocument implements RichBlock {
  /// A RichBlockDocument of its fields.
  const RichBlockDocument({required this.document, this.caption});

  /// Reads a RichBlockDocument from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockDocument.fromJson(Map<String, Object?> json) =>
      RichBlockDocument(
        document: Document.fromJson(json['document']! as Map<String, Object?>),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The document
  final Document document;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'document';

  @override
  Map<String, Object?> toJson() => {
    'type': 'document',
    'document': document.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a photo, corresponding to the HTML tag &lt;img&gt;.
final class RichBlockPhoto implements RichBlock {
  /// A RichBlockPhoto of its fields.
  const RichBlockPhoto({required this.photo, this.hasSpoiler, this.caption});

  /// Reads a RichBlockPhoto from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockPhoto.fromJson(Map<String, Object?> json) => RichBlockPhoto(
    photo: [
      for (final e in json['photo']! as List<Object?>)
        PhotoSize.fromJson(e! as Map<String, Object?>),
    ],
    hasSpoiler: json['has_spoiler'] == null
        ? null
        : json['has_spoiler']! as bool,
    caption: json['caption'] == null
        ? null
        : RichBlockCaption.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// Available sizes of the photo
  final List<PhotoSize> photo;

  /// Optional. True, if the media preview is covered by a spoiler animation
  final bool? hasSpoiler;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'photo',
    'photo': [for (final e in photo) e.toJson()],
    'has_spoiler': ?hasSpoiler,
    'caption': ?caption?.toJson(),
  };
}

/// A block with a video, corresponding to the HTML tag &lt;video&gt;.
final class RichBlockVideo implements RichBlock {
  /// A RichBlockVideo of its fields.
  const RichBlockVideo({required this.video, this.hasSpoiler, this.caption});

  /// Reads a RichBlockVideo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockVideo.fromJson(Map<String, Object?> json) => RichBlockVideo(
    video: Video.fromJson(json['video']! as Map<String, Object?>),
    hasSpoiler: json['has_spoiler'] == null
        ? null
        : json['has_spoiler']! as bool,
    caption: json['caption'] == null
        ? null
        : RichBlockCaption.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// The video
  final Video video;

  /// Optional. True, if the media preview is covered by a spoiler animation
  final bool? hasSpoiler;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'video': video.toJson(),
    'has_spoiler': ?hasSpoiler,
    'caption': ?caption?.toJson(),
  };
}

/// A block with a voice note, corresponding to the HTML tag &lt;audio&gt;.
final class RichBlockVoiceNote implements RichBlock {
  /// A RichBlockVoiceNote of its fields.
  const RichBlockVoiceNote({required this.voiceNote, this.caption});

  /// Reads a RichBlockVoiceNote from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory RichBlockVoiceNote.fromJson(Map<String, Object?> json) =>
      RichBlockVoiceNote(
        voiceNote: Voice.fromJson(json['voice_note']! as Map<String, Object?>),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The voice note
  final Voice voiceNote;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'voice_note';

  @override
  Map<String, Object?> toJson() => {
    'type': 'voice_note',
    'voice_note': voiceNote.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a “Thinking…” placeholder, corresponding to the custom HTML tag
/// &lt;tg-thinking&gt;. The block may be used only in sendRichMessageDraft;
/// therefore, it can't be received in messages. See
/// https://t.me/addemoji/AIActions for examples of custom emoji that are
/// recommended for usage in the block.
final class RichBlockThinking implements RichBlock {
  /// A RichBlockThinking of its fields.
  const RichBlockThinking({required this.text});

  /// Reads a RichBlockThinking from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RichBlockThinking.fromJson(Map<String, Object?> json) =>
      RichBlockThinking(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// Text of the block. See https://t.me/addemoji/AIActions for examples of
  /// custom emoji that are recommended for usage in the block.
  final RichText text;

  @override
  String get type => 'thinking';

  @override
  Map<String, Object?> toJson() => {'type': 'thinking', 'text': text.toJson()};
}

/// An item of a list to be sent.
final class InputRichBlockListItem {
  /// An InputRichBlockListItem of its fields.
  const InputRichBlockListItem({
    required this.blocks,
    this.hasCheckbox,
    this.isChecked,
    this.value,
    this.type,
  });

  /// Reads an InputRichBlockListItem from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockListItem.fromJson(Map<String, Object?> json) =>
      InputRichBlockListItem(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            InputRichBlock.fromJson(e! as Map<String, Object?>),
        ],
        hasCheckbox: json['has_checkbox'] == null
            ? null
            : json['has_checkbox']! as bool,
        isChecked: json['is_checked'] == null
            ? null
            : json['is_checked']! as bool,
        value: json['value'] == null ? null : (json['value']! as num).toInt(),
        type: json['type'] == null ? null : json['type']! as String,
      );

  /// The content of the item
  final List<InputRichBlock> blocks;

  /// Optional. Pass True if the item has a checkbox
  final bool? hasCheckbox;

  /// Optional. Pass True if the item has a checked checkbox
  final bool? isChecked;

  /// Optional. For ordered lists, the numeric value of the item label
  final int? value;

  /// Optional. For ordered lists, the type of the item label; must be one of
  /// “a” for lowercase letters, “A” for uppercase letters, “i” for lowercase
  /// Roman numerals, “I” for uppercase Roman numerals, or “1” for decimal
  /// numbers
  final String? type;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'blocks': [for (final e in blocks) e.toJson()],
    'has_checkbox': ?hasCheckbox,
    'is_checked': ?isChecked,
    'value': ?value,
    'type': ?type,
  };
}

/// This object represents a block in a rich formatted message to be sent.
/// Currently, it can be any of the following types:
sealed class InputRichBlock {
  const InputRichBlock();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputRichBlock].
  factory InputRichBlock.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'paragraph':
        return InputRichBlockParagraph.fromJson(json);
      case 'heading':
        return InputRichBlockSectionHeading.fromJson(json);
      case 'pre':
        return InputRichBlockPreformatted.fromJson(json);
      case 'footer':
        return InputRichBlockFooter.fromJson(json);
      case 'divider':
        return InputRichBlockDivider.fromJson(json);
      case 'mathematical_expression':
        return InputRichBlockMathematicalExpression.fromJson(json);
      case 'anchor':
        return InputRichBlockAnchor.fromJson(json);
      case 'list':
        return InputRichBlockList.fromJson(json);
      case 'blockquote':
        return InputRichBlockBlockQuotation.fromJson(json);
      case 'expandable_blockquote':
        return InputRichBlockExpandableBlockQuotation.fromJson(json);
      case 'pullquote':
        return InputRichBlockPullQuotation.fromJson(json);
      case 'collage':
        return InputRichBlockCollage.fromJson(json);
      case 'slideshow':
        return InputRichBlockSlideshow.fromJson(json);
      case 'table':
        return InputRichBlockTable.fromJson(json);
      case 'details':
        return InputRichBlockDetails.fromJson(json);
      case 'map':
        return InputRichBlockMap.fromJson(json);
      case 'buttons':
        return InputRichBlockButtons.fromJson(json);
      case 'animation':
        return InputRichBlockAnimation.fromJson(json);
      case 'audio':
        return InputRichBlockAudio.fromJson(json);
      case 'document':
        return InputRichBlockDocument.fromJson(json);
      case 'photo':
        return InputRichBlockPhoto.fromJson(json);
      case 'video':
        return InputRichBlockVideo.fromJson(json);
      case 'voice_note':
        return InputRichBlockVoiceNote.fromJson(json);
      case 'thinking':
        return InputRichBlockThinking.fromJson(json);
      default:
        return UnknownInputRichBlock(json);
    }
  }

  /// The kind of InputRichBlock.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputRichBlock of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputRichBlock extends InputRichBlock {
  /// The member [json].
  const UnknownInputRichBlock(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// A text paragraph, corresponding to the HTML tag &lt;p&gt;.
final class InputRichBlockParagraph implements InputRichBlock {
  /// An InputRichBlockParagraph of its fields.
  const InputRichBlockParagraph({required this.text});

  /// Reads an InputRichBlockParagraph from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockParagraph.fromJson(Map<String, Object?> json) =>
      InputRichBlockParagraph(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// Text of the block
  final RichText text;

  @override
  String get type => 'paragraph';

  @override
  Map<String, Object?> toJson() => {'type': 'paragraph', 'text': text.toJson()};
}

/// A section heading, corresponding to the HTML tags &lt;h1&gt;, &lt;h2&gt;,
/// &lt;h3&gt;, &lt;h4&gt;, &lt;h5&gt;, or &lt;h6&gt;.
final class InputRichBlockSectionHeading implements InputRichBlock {
  /// An InputRichBlockSectionHeading of its fields.
  const InputRichBlockSectionHeading({required this.text, required this.size});

  /// Reads an InputRichBlockSectionHeading from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InputRichBlockSectionHeading.fromJson(Map<String, Object?> json) =>
      InputRichBlockSectionHeading(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        size: (json['size']! as num).toInt(),
      );

  /// Text of the block
  final RichText text;

  /// Relative size of the text font; 1-6, 1 is the largest, 6 is the smallest
  final int size;

  @override
  String get type => 'heading';

  @override
  Map<String, Object?> toJson() => {
    'type': 'heading',
    'text': text.toJson(),
    'size': size,
  };
}

/// A preformatted text block, corresponding to the nested HTML tags &lt;pre&gt;
/// and &lt;code&gt;.
final class InputRichBlockPreformatted implements InputRichBlock {
  /// An InputRichBlockPreformatted of its fields.
  const InputRichBlockPreformatted({required this.text, this.language});

  /// Reads an InputRichBlockPreformatted from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockPreformatted.fromJson(Map<String, Object?> json) =>
      InputRichBlockPreformatted(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        language: json['language'] == null ? null : json['language']! as String,
      );

  /// Text of the block
  final RichText text;

  /// Optional. The programming language of the text
  final String? language;

  @override
  String get type => 'pre';

  @override
  Map<String, Object?> toJson() => {
    'type': 'pre',
    'text': text.toJson(),
    'language': ?language,
  };
}

/// A footer, corresponding to the HTML tag &lt;footer&gt;.
final class InputRichBlockFooter implements InputRichBlock {
  /// An InputRichBlockFooter of its fields.
  const InputRichBlockFooter({required this.text});

  /// Reads an InputRichBlockFooter from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockFooter.fromJson(Map<String, Object?> json) =>
      InputRichBlockFooter(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// Text of the block
  final RichText text;

  @override
  String get type => 'footer';

  @override
  Map<String, Object?> toJson() => {'type': 'footer', 'text': text.toJson()};
}

/// A divider, corresponding to the HTML tag &lt;hr/&gt;.
final class InputRichBlockDivider implements InputRichBlock {
  /// An InputRichBlockDivider of its fields.
  const InputRichBlockDivider();

  /// Reads an InputRichBlockDivider from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockDivider.fromJson(Map<String, Object?> _) =>
      const InputRichBlockDivider();

  @override
  String get type => 'divider';

  @override
  Map<String, Object?> toJson() => {'type': 'divider'};
}

/// A block with a mathematical expression in LaTeX format, corresponding to the
/// custom HTML tag &lt;tg-math-block&gt;.
final class InputRichBlockMathematicalExpression implements InputRichBlock {
  /// An InputRichBlockMathematicalExpression of its fields.
  const InputRichBlockMathematicalExpression({required this.expression});

  /// Reads an InputRichBlockMathematicalExpression from the JSON of the Bot
  /// API; unknown fields are ignored.
  factory InputRichBlockMathematicalExpression.fromJson(
    Map<String, Object?> json,
  ) => InputRichBlockMathematicalExpression(
    expression: json['expression']! as String,
  );

  /// The mathematical expression in LaTeX format
  final String expression;

  @override
  String get type => 'mathematical_expression';

  @override
  Map<String, Object?> toJson() => {
    'type': 'mathematical_expression',
    'expression': expression,
  };
}

/// A block with an anchor, corresponding to the HTML tag &lt;a&gt; with the
/// attribute name.
final class InputRichBlockAnchor implements InputRichBlock {
  /// An InputRichBlockAnchor of its fields.
  const InputRichBlockAnchor({required this.name});

  /// Reads an InputRichBlockAnchor from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockAnchor.fromJson(Map<String, Object?> json) =>
      InputRichBlockAnchor(name: json['name']! as String);

  /// The name of the anchor
  final String name;

  @override
  String get type => 'anchor';

  @override
  Map<String, Object?> toJson() => {'type': 'anchor', 'name': name};
}

/// A list of blocks, corresponding to the HTML tag &lt;ul&gt; or &lt;ol&gt;
/// with multiple nested tags &lt;li&gt;.
final class InputRichBlockList implements InputRichBlock {
  /// An InputRichBlockList of its fields.
  const InputRichBlockList({required this.items});

  /// Reads an InputRichBlockList from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockList.fromJson(Map<String, Object?> json) =>
      InputRichBlockList(
        items: [
          for (final e in json['items']! as List<Object?>)
            InputRichBlockListItem.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Items of the list
  final List<InputRichBlockListItem> items;

  @override
  String get type => 'list';

  @override
  Map<String, Object?> toJson() => {
    'type': 'list',
    'items': [for (final e in items) e.toJson()],
  };
}

/// A block quotation, corresponding to the HTML tag &lt;blockquote&gt;.
final class InputRichBlockBlockQuotation implements InputRichBlock {
  /// An InputRichBlockBlockQuotation of its fields.
  const InputRichBlockBlockQuotation({required this.blocks, this.credit});

  /// Reads an InputRichBlockBlockQuotation from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InputRichBlockBlockQuotation.fromJson(Map<String, Object?> json) =>
      InputRichBlockBlockQuotation(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            InputRichBlock.fromJson(e! as Map<String, Object?>),
        ],
        credit: json['credit'] == null
            ? null
            : RichText.fromJson(json['credit']! as Map<String, Object?>),
      );

  /// Content of the block
  final List<InputRichBlock> blocks;

  /// Optional. Credit of the block
  final RichText? credit;

  @override
  String get type => 'blockquote';

  @override
  Map<String, Object?> toJson() => {
    'type': 'blockquote',
    'blocks': [for (final e in blocks) e.toJson()],
    'credit': ?credit?.toJson(),
  };
}

/// A block quotation, corresponding to the HTML tag &lt;blockquote&gt; with the
/// custom attribute "expandable".
final class InputRichBlockExpandableBlockQuotation implements InputRichBlock {
  /// An InputRichBlockExpandableBlockQuotation of its fields.
  const InputRichBlockExpandableBlockQuotation({
    required this.blocks,
    this.credit,
  });

  /// Reads an InputRichBlockExpandableBlockQuotation from the JSON of the Bot
  /// API; unknown fields are ignored.
  factory InputRichBlockExpandableBlockQuotation.fromJson(
    Map<String, Object?> json,
  ) => InputRichBlockExpandableBlockQuotation(
    blocks: [
      for (final e in json['blocks']! as List<Object?>)
        InputRichBlock.fromJson(e! as Map<String, Object?>),
    ],
    credit: json['credit'] == null
        ? null
        : RichText.fromJson(json['credit']! as Map<String, Object?>),
  );

  /// Content of the block
  final List<InputRichBlock> blocks;

  /// Optional. Credit of the block
  final RichText? credit;

  @override
  String get type => 'expandable_blockquote';

  @override
  Map<String, Object?> toJson() => {
    'type': 'expandable_blockquote',
    'blocks': [for (final e in blocks) e.toJson()],
    'credit': ?credit?.toJson(),
  };
}

/// A quotation with centered text, loosely corresponding to the HTML tag
/// &lt;aside&gt;.
final class InputRichBlockPullQuotation implements InputRichBlock {
  /// An InputRichBlockPullQuotation of its fields.
  const InputRichBlockPullQuotation({required this.text, this.credit});

  /// Reads an InputRichBlockPullQuotation from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockPullQuotation.fromJson(Map<String, Object?> json) =>
      InputRichBlockPullQuotation(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
        credit: json['credit'] == null
            ? null
            : RichText.fromJson(json['credit']! as Map<String, Object?>),
      );

  /// Text of the block
  final RichText text;

  /// Optional. Credit of the block
  final RichText? credit;

  @override
  String get type => 'pullquote';

  @override
  Map<String, Object?> toJson() => {
    'type': 'pullquote',
    'text': text.toJson(),
    'credit': ?credit?.toJson(),
  };
}

/// A collage, corresponding to the custom HTML tag &lt;tg-collage&gt;.
final class InputRichBlockCollage implements InputRichBlock {
  /// An InputRichBlockCollage of its fields.
  const InputRichBlockCollage({required this.blocks, this.caption});

  /// Reads an InputRichBlockCollage from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockCollage.fromJson(Map<String, Object?> json) =>
      InputRichBlockCollage(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            InputRichBlock.fromJson(e! as Map<String, Object?>),
        ],
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// Elements of the collage
  final List<InputRichBlock> blocks;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'collage';

  @override
  Map<String, Object?> toJson() => {
    'type': 'collage',
    'blocks': [for (final e in blocks) e.toJson()],
    'caption': ?caption?.toJson(),
  };
}

/// A slideshow, corresponding to the custom HTML tag &lt;tg-slideshow&gt;.
final class InputRichBlockSlideshow implements InputRichBlock {
  /// An InputRichBlockSlideshow of its fields.
  const InputRichBlockSlideshow({required this.blocks, this.caption});

  /// Reads an InputRichBlockSlideshow from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockSlideshow.fromJson(Map<String, Object?> json) =>
      InputRichBlockSlideshow(
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            InputRichBlock.fromJson(e! as Map<String, Object?>),
        ],
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// Elements of the slideshow
  final List<InputRichBlock> blocks;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'slideshow';

  @override
  Map<String, Object?> toJson() => {
    'type': 'slideshow',
    'blocks': [for (final e in blocks) e.toJson()],
    'caption': ?caption?.toJson(),
  };
}

/// A table, corresponding to the HTML tag &lt;table&gt;.
final class InputRichBlockTable implements InputRichBlock {
  /// An InputRichBlockTable of its fields.
  const InputRichBlockTable({
    required this.cells,
    this.isBordered,
    this.isStriped,
    this.isCompact,
    this.caption,
  });

  /// Reads an InputRichBlockTable from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockTable.fromJson(
    Map<String, Object?> json,
  ) => InputRichBlockTable(
    cells: [
      for (final e in json['cells']! as List<Object?>)
        [
          for (final e in e! as List<Object?>)
            RichBlockTableCell.fromJson(e! as Map<String, Object?>),
        ],
    ],
    isBordered: json['is_bordered'] == null
        ? null
        : json['is_bordered']! as bool,
    isStriped: json['is_striped'] == null ? null : json['is_striped']! as bool,
    isCompact: json['is_compact'] == null ? null : json['is_compact']! as bool,
    caption: json['caption'] == null
        ? null
        : RichText.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// Cells of the table
  final List<List<RichBlockTableCell>> cells;

  /// Optional. Pass True if the table has borders
  final bool? isBordered;

  /// Optional. Pass True if the table is striped
  final bool? isStriped;

  /// Optional. Pass True if table cells must have smaller indents
  final bool? isCompact;

  /// Optional. Caption of the table
  final RichText? caption;

  @override
  String get type => 'table';

  @override
  Map<String, Object?> toJson() => {
    'type': 'table',
    'cells': [
      for (final e in cells) [for (final e in e) e.toJson()],
    ],
    'is_bordered': ?isBordered,
    'is_striped': ?isStriped,
    'is_compact': ?isCompact,
    'caption': ?caption?.toJson(),
  };
}

/// An expandable block for details disclosure, corresponding to the HTML tag
/// &lt;details&gt;.
final class InputRichBlockDetails implements InputRichBlock {
  /// An InputRichBlockDetails of its fields.
  const InputRichBlockDetails({
    required this.summary,
    required this.blocks,
    this.isOpen,
  });

  /// Reads an InputRichBlockDetails from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockDetails.fromJson(Map<String, Object?> json) =>
      InputRichBlockDetails(
        summary: RichText.fromJson(json['summary']! as Map<String, Object?>),
        blocks: [
          for (final e in json['blocks']! as List<Object?>)
            InputRichBlock.fromJson(e! as Map<String, Object?>),
        ],
        isOpen: json['is_open'] == null ? null : json['is_open']! as bool,
      );

  /// Always shown summary of the block
  final RichText summary;

  /// Content of the block
  final List<InputRichBlock> blocks;

  /// Optional. Pass True if the content of the block is visible by default
  final bool? isOpen;

  @override
  String get type => 'details';

  @override
  Map<String, Object?> toJson() => {
    'type': 'details',
    'summary': summary.toJson(),
    'blocks': [for (final e in blocks) e.toJson()],
    'is_open': ?isOpen,
  };
}

/// A block with a map, corresponding to the custom HTML tag &lt;tg-map&gt;. The
/// map's width and height must not exceed 10000 in total. The width and height
/// ratio must be at most 20.
final class InputRichBlockMap implements InputRichBlock {
  /// An InputRichBlockMap of its fields.
  const InputRichBlockMap({
    required this.location,
    this.zoom,
    this.width,
    this.height,
    this.caption,
  });

  /// Reads an InputRichBlockMap from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockMap.fromJson(
    Map<String, Object?> json,
  ) => InputRichBlockMap(
    location: Location.fromJson(json['location']! as Map<String, Object?>),
    zoom: json['zoom'] == null ? null : (json['zoom']! as num).toInt(),
    width: json['width'] == null ? null : (json['width']! as num).toInt(),
    height: json['height'] == null ? null : (json['height']! as num).toInt(),
    caption: json['caption'] == null
        ? null
        : RichBlockCaption.fromJson(json['caption']! as Map<String, Object?>),
  );

  /// Location of the center of the map
  final Location location;

  /// Optional. Map zoom level; 0-24
  final int? zoom;

  /// Optional. Map width; 0-10000
  final int? width;

  /// Optional. Map height; 0-10000
  final int? height;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'map';

  @override
  Map<String, Object?> toJson() => {
    'type': 'map',
    'location': location.toJson(),
    'zoom': ?zoom,
    'width': ?width,
    'height': ?height,
    'caption': ?caption?.toJson(),
  };
}

/// A block containing a list of buttons that are shown in one row,
/// corresponding to the custom HTML tag &lt;tg-button-row&gt;.
final class InputRichBlockButtons implements InputRichBlock {
  /// An InputRichBlockButtons of its fields.
  const InputRichBlockButtons({required this.buttons, this.align});

  /// Reads an InputRichBlockButtons from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockButtons.fromJson(Map<String, Object?> json) =>
      InputRichBlockButtons(
        buttons: [
          for (final e in json['buttons']! as List<Object?>)
            RichMessageButton.fromJson(e! as Map<String, Object?>),
        ],
        align: json['align'] == null ? null : json['align']! as String,
      );

  /// List of 1-8 buttons to send
  final List<RichMessageButton> buttons;

  /// Optional. Horizontal alignment of the buttons. Currently, must be one of
  /// “left”, “center”, or “right”.
  final String? align;

  @override
  String get type => 'buttons';

  @override
  Map<String, Object?> toJson() => {
    'type': 'buttons',
    'buttons': [for (final e in buttons) e.toJson()],
    'align': ?align,
  };
}

/// A block with an animation, corresponding to the HTML tag &lt;video&gt;.
final class InputRichBlockAnimation implements InputRichBlock {
  /// An InputRichBlockAnimation of its fields.
  const InputRichBlockAnimation({required this.animation, this.caption});

  /// Reads an InputRichBlockAnimation from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockAnimation.fromJson(Map<String, Object?> json) =>
      InputRichBlockAnimation(
        animation: InputMediaAnimation.fromJson(
          json['animation']! as Map<String, Object?>,
        ),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The animation. Caption is ignored.
  final InputMediaAnimation animation;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'animation';

  @override
  Map<String, Object?> toJson() => {
    'type': 'animation',
    'animation': animation.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a music file, corresponding to the HTML tag &lt;audio&gt;.
final class InputRichBlockAudio implements InputRichBlock {
  /// An InputRichBlockAudio of its fields.
  const InputRichBlockAudio({required this.audio, this.caption});

  /// Reads an InputRichBlockAudio from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockAudio.fromJson(Map<String, Object?> json) =>
      InputRichBlockAudio(
        audio: InputMediaAudio.fromJson(json['audio']! as Map<String, Object?>),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The audio. Caption is ignored.
  final InputMediaAudio audio;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'audio';

  @override
  Map<String, Object?> toJson() => {
    'type': 'audio',
    'audio': audio.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a general file, corresponding to the custom HTML tag
/// &lt;tg-document&gt;.
final class InputRichBlockDocument implements InputRichBlock {
  /// An InputRichBlockDocument of its fields.
  const InputRichBlockDocument({required this.document, this.caption});

  /// Reads an InputRichBlockDocument from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockDocument.fromJson(Map<String, Object?> json) =>
      InputRichBlockDocument(
        document: InputMediaDocument.fromJson(
          json['document']! as Map<String, Object?>,
        ),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The document. Caption is ignored.
  final InputMediaDocument document;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'document';

  @override
  Map<String, Object?> toJson() => {
    'type': 'document',
    'document': document.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a photo, corresponding to the HTML tag &lt;img&gt;.
final class InputRichBlockPhoto implements InputRichBlock {
  /// An InputRichBlockPhoto of its fields.
  const InputRichBlockPhoto({required this.photo, this.caption});

  /// Reads an InputRichBlockPhoto from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockPhoto.fromJson(Map<String, Object?> json) =>
      InputRichBlockPhoto(
        photo: InputMediaPhoto.fromJson(json['photo']! as Map<String, Object?>),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The photo. Caption is ignored.
  final InputMediaPhoto photo;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'photo',
    'photo': photo.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a video, corresponding to the HTML tag &lt;video&gt;.
final class InputRichBlockVideo implements InputRichBlock {
  /// An InputRichBlockVideo of its fields.
  const InputRichBlockVideo({required this.video, this.caption});

  /// Reads an InputRichBlockVideo from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputRichBlockVideo.fromJson(Map<String, Object?> json) =>
      InputRichBlockVideo(
        video: InputMediaVideo.fromJson(json['video']! as Map<String, Object?>),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The video. Caption is ignored.
  final InputMediaVideo video;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'video': video.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a voice note, corresponding to the HTML tag &lt;audio&gt;.
final class InputRichBlockVoiceNote implements InputRichBlock {
  /// An InputRichBlockVoiceNote of its fields.
  const InputRichBlockVoiceNote({required this.voiceNote, this.caption});

  /// Reads an InputRichBlockVoiceNote from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockVoiceNote.fromJson(Map<String, Object?> json) =>
      InputRichBlockVoiceNote(
        voiceNote: InputMediaVoiceNote.fromJson(
          json['voice_note']! as Map<String, Object?>,
        ),
        caption: json['caption'] == null
            ? null
            : RichBlockCaption.fromJson(
                json['caption']! as Map<String, Object?>,
              ),
      );

  /// The voice note. Caption is ignored.
  final InputMediaVoiceNote voiceNote;

  /// Optional. Caption of the block
  final RichBlockCaption? caption;

  @override
  String get type => 'voice_note';

  @override
  Map<String, Object?> toJson() => {
    'type': 'voice_note',
    'voice_note': voiceNote.toJson(),
    'caption': ?caption?.toJson(),
  };
}

/// A block with a “Thinking…” placeholder, corresponding to the custom HTML tag
/// &lt;tg-thinking&gt;. The block may be used only in sendRichMessageDraft;
/// therefore, it can't be received in messages. See
/// https://t.me/addemoji/AIActions for examples of custom emoji that are
/// recommended for usage in the block.
final class InputRichBlockThinking implements InputRichBlock {
  /// An InputRichBlockThinking of its fields.
  const InputRichBlockThinking({required this.text});

  /// Reads an InputRichBlockThinking from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichBlockThinking.fromJson(Map<String, Object?> json) =>
      InputRichBlockThinking(
        text: RichText.fromJson(json['text']! as Map<String, Object?>),
      );

  /// Text of the block. See https://t.me/addemoji/AIActions for examples of
  /// custom emoji that are recommended for usage in the block.
  final RichText text;

  @override
  String get type => 'thinking';

  @override
  Map<String, Object?> toJson() => {'type': 'thinking', 'text': text.toJson()};
}
