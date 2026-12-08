// Written by tool/telegram_bot_api.dart: do not edit.
// ignore_for_file: lines_longer_than_80_chars

part of 'telegram_bot_api.dart';

/// This object represents an incoming inline query. When the user sends an
/// empty query, your bot could return some default or trending results.
final class InlineQuery {
  /// An InlineQuery of its fields.
  const InlineQuery({
    required this.id,
    required this.from,
    required this.query,
    required this.offset,
    this.chatType,
    this.location,
  });

  /// Reads an InlineQuery from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InlineQuery.fromJson(Map<String, Object?> json) => InlineQuery(
    id: json['id']! as String,
    from: User.fromJson(json['from']! as Map<String, Object?>),
    query: json['query']! as String,
    offset: json['offset']! as String,
    chatType: json['chat_type'] == null ? null : json['chat_type']! as String,
    location: json['location'] == null
        ? null
        : Location.fromJson(json['location']! as Map<String, Object?>),
  );

  /// Unique identifier for this query
  final String id;

  /// Sender
  final User from;

  /// Text of the query (up to 256 characters)
  final String query;

  /// Offset of the results to be returned, can be controlled by the bot
  final String offset;

  /// Optional. Type of the chat from which the inline query was sent. Can be
  /// either “sender” for a private chat with the inline query sender,
  /// “private”, “group”, “supergroup”, or “channel”. The chat type should
  /// always be known for requests sent from official clients and most
  /// third-party clients, unless the request was sent from a secret chat.
  final String? chatType;

  /// Optional. Sender location, only for bots that enabled user location
  /// requests via @BotFather or using the parameter needs_inline_query_location
  /// of the method setMySettings
  final Location? location;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from.toJson(),
    'query': query,
    'offset': offset,
    'chat_type': ?chatType,
    'location': ?location?.toJson(),
  };
}

/// This object represents a button to be shown above inline query results. You
/// must use exactly one of the optional fields.
final class InlineQueryResultsButton {
  /// An InlineQueryResultsButton of its fields.
  const InlineQueryResultsButton({
    required this.text,
    this.webApp,
    this.startParameter,
  });

  /// Reads an InlineQueryResultsButton from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultsButton.fromJson(Map<String, Object?> json) =>
      InlineQueryResultsButton(
        text: json['text']! as String,
        webApp: json['web_app'] == null
            ? null
            : WebAppInfo.fromJson(json['web_app']! as Map<String, Object?>),
        startParameter: json['start_parameter'] == null
            ? null
            : json['start_parameter']! as String,
      );

  /// Label text on the button
  final String text;

  /// Optional. Description of the Web App that will be launched when the user
  /// presses the button. The Web App will be able to switch back to the inline
  /// mode using the method switchInlineQuery inside the Web App.
  final WebAppInfo? webApp;

  /// Optional. Deep-linking parameter for the /start message sent to the bot
  /// when a user presses the button. 1-64 characters, only A-Z, a-z, 0-9, _ and
  /// - are allowed.Example: An inline bot that sends YouTube videos can ask the
  /// user to connect the bot to their YouTube account to adapt search results
  /// accordingly. To do this, it displays a 'Connect your YouTube account'
  /// button above the results, or even before showing any. The user presses the
  /// button, switches to a private chat with the bot and, in doing so, passes a
  /// start parameter that instructs the bot to return an OAuth link. Once done,
  /// the bot can offer a switch_inline button so that the user can easily
  /// return to the chat where they wanted to use the bot's inline capabilities.
  final String? startParameter;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text,
    'web_app': ?webApp?.toJson(),
    'start_parameter': ?startParameter,
  };
}

/// This object represents one result of an inline query. Telegram clients
/// currently support results of the following 20 types:
///
/// Note: All URLs passed in inline query results will be available to end users
/// and therefore must be assumed to be public.
sealed class InlineQueryResult {
  const InlineQueryResult();

  /// Reads the member the JSON describes; an unknown one is [UnknownInlineQueryResult].
  factory InlineQueryResult.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'audio':
        if (json.containsKey('id') &&
            json.containsKey('audio_url') &&
            json.containsKey('title')) {
          return InlineQueryResultAudio.fromJson(json);
        }
        if (json.containsKey('id') && json.containsKey('audio_file_id')) {
          return InlineQueryResultCachedAudio.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'document':
        if (json.containsKey('id') &&
            json.containsKey('title') &&
            json.containsKey('document_url') &&
            json.containsKey('mime_type')) {
          return InlineQueryResultDocument.fromJson(json);
        }
        if (json.containsKey('id') &&
            json.containsKey('title') &&
            json.containsKey('document_file_id')) {
          return InlineQueryResultCachedDocument.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'gif':
        if (json.containsKey('id') &&
            json.containsKey('gif_url') &&
            json.containsKey('thumbnail_url')) {
          return InlineQueryResultGif.fromJson(json);
        }
        if (json.containsKey('id') && json.containsKey('gif_file_id')) {
          return InlineQueryResultCachedGif.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'mpeg4_gif':
        if (json.containsKey('id') &&
            json.containsKey('mpeg4_url') &&
            json.containsKey('thumbnail_url')) {
          return InlineQueryResultMpeg4Gif.fromJson(json);
        }
        if (json.containsKey('id') && json.containsKey('mpeg4_file_id')) {
          return InlineQueryResultCachedMpeg4Gif.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'photo':
        if (json.containsKey('id') &&
            json.containsKey('photo_url') &&
            json.containsKey('thumbnail_url')) {
          return InlineQueryResultPhoto.fromJson(json);
        }
        if (json.containsKey('id') && json.containsKey('photo_file_id')) {
          return InlineQueryResultCachedPhoto.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'sticker':
        return InlineQueryResultCachedSticker.fromJson(json);
      case 'video':
        if (json.containsKey('id') &&
            json.containsKey('video_url') &&
            json.containsKey('mime_type') &&
            json.containsKey('thumbnail_url') &&
            json.containsKey('title')) {
          return InlineQueryResultVideo.fromJson(json);
        }
        if (json.containsKey('id') &&
            json.containsKey('video_file_id') &&
            json.containsKey('title')) {
          return InlineQueryResultCachedVideo.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'voice':
        if (json.containsKey('id') &&
            json.containsKey('voice_file_id') &&
            json.containsKey('title')) {
          return InlineQueryResultCachedVoice.fromJson(json);
        }
        if (json.containsKey('id') &&
            json.containsKey('voice_url') &&
            json.containsKey('title')) {
          return InlineQueryResultVoice.fromJson(json);
        }
        return UnknownInlineQueryResult(json);
      case 'article':
        return InlineQueryResultArticle.fromJson(json);
      case 'contact':
        return InlineQueryResultContact.fromJson(json);
      case 'game':
        return InlineQueryResultGame.fromJson(json);
      case 'location':
        return InlineQueryResultLocation.fromJson(json);
      case 'venue':
        return InlineQueryResultVenue.fromJson(json);
      default:
        return UnknownInlineQueryResult(json);
    }
  }

  /// The kind of InlineQueryResult.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InlineQueryResult of a kind newer than the model, kept as Telegram sent it.
final class UnknownInlineQueryResult extends InlineQueryResult {
  /// The member [json].
  const UnknownInlineQueryResult(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents a link to an article or web page.
final class InlineQueryResultArticle implements InlineQueryResult {
  /// An InlineQueryResultArticle of its fields.
  const InlineQueryResultArticle({
    required this.id,
    required this.title,
    required this.inputMessageContent,
    this.replyMarkup,
    this.url,
    this.description,
    this.thumbnailUrl,
    this.thumbnailWidth,
    this.thumbnailHeight,
  });

  /// Reads an InlineQueryResultArticle from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultArticle.fromJson(Map<String, Object?> json) =>
      InlineQueryResultArticle(
        id: json['id']! as String,
        title: json['title']! as String,
        inputMessageContent: InputMessageContent.fromJson(
          json['input_message_content']! as Map<String, Object?>,
        ),
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        url: json['url'] == null ? null : json['url']! as String,
        description: json['description'] == null
            ? null
            : json['description']! as String,
        thumbnailUrl: json['thumbnail_url'] == null
            ? null
            : json['thumbnail_url']! as String,
        thumbnailWidth: json['thumbnail_width'] == null
            ? null
            : (json['thumbnail_width']! as num).toInt(),
        thumbnailHeight: json['thumbnail_height'] == null
            ? null
            : (json['thumbnail_height']! as num).toInt(),
      );

  /// Unique identifier for this result, 1-64 Bytes
  final String id;

  /// Title of the result
  final String title;

  /// Content of the message to be sent
  final InputMessageContent inputMessageContent;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. URL of the result
  final String? url;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Url of the thumbnail for the result
  final String? thumbnailUrl;

  /// Optional. Thumbnail width
  final int? thumbnailWidth;

  /// Optional. Thumbnail height
  final int? thumbnailHeight;

  @override
  String get type => 'article';

  @override
  Map<String, Object?> toJson() => {
    'type': 'article',
    'id': id,
    'title': title,
    'input_message_content': inputMessageContent.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
    'url': ?url,
    'description': ?description,
    'thumbnail_url': ?thumbnailUrl,
    'thumbnail_width': ?thumbnailWidth,
    'thumbnail_height': ?thumbnailHeight,
  };
}

/// Represents a link to a photo. By default, this photo will be sent by the
/// user with an optional caption. Alternatively, you can use
/// input_message_content to send a message with the specified content instead
/// of the photo.
final class InlineQueryResultPhoto implements InlineQueryResult {
  /// An InlineQueryResultPhoto of its fields.
  const InlineQueryResultPhoto({
    required this.id,
    required this.photoUrl,
    required this.thumbnailUrl,
    this.photoWidth,
    this.photoHeight,
    this.title,
    this.description,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultPhoto from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultPhoto.fromJson(Map<String, Object?> json) =>
      InlineQueryResultPhoto(
        id: json['id']! as String,
        photoUrl: json['photo_url']! as String,
        thumbnailUrl: json['thumbnail_url']! as String,
        photoWidth: json['photo_width'] == null
            ? null
            : (json['photo_width']! as num).toInt(),
        photoHeight: json['photo_height'] == null
            ? null
            : (json['photo_height']! as num).toInt(),
        title: json['title'] == null ? null : json['title']! as String,
        description: json['description'] == null
            ? null
            : json['description']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid URL of the photo. Photo must be in JPEG format. Photo size must
  /// not exceed 5MB.
  final String photoUrl;

  /// URL of the thumbnail for the photo
  final String thumbnailUrl;

  /// Optional. Width of the photo
  final int? photoWidth;

  /// Optional. Height of the photo
  final int? photoHeight;

  /// Optional. Title for the result
  final String? title;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Caption of the photo to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the photo caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the photo
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'photo',
    'id': id,
    'photo_url': photoUrl,
    'thumbnail_url': thumbnailUrl,
    'photo_width': ?photoWidth,
    'photo_height': ?photoHeight,
    'title': ?title,
    'description': ?description,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to an animated GIF file. By default, this animated GIF
/// file will be sent by the user with an optional caption. Alternatively, you
/// can use input_message_content to send a message with the specified content
/// instead of the animation.
final class InlineQueryResultGif implements InlineQueryResult {
  /// An InlineQueryResultGif of its fields.
  const InlineQueryResultGif({
    required this.id,
    required this.gifUrl,
    required this.thumbnailUrl,
    this.gifWidth,
    this.gifHeight,
    this.gifDuration,
    this.thumbnailMimeType,
    this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultGif from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InlineQueryResultGif.fromJson(Map<String, Object?> json) =>
      InlineQueryResultGif(
        id: json['id']! as String,
        gifUrl: json['gif_url']! as String,
        gifWidth: json['gif_width'] == null
            ? null
            : (json['gif_width']! as num).toInt(),
        gifHeight: json['gif_height'] == null
            ? null
            : (json['gif_height']! as num).toInt(),
        gifDuration: json['gif_duration'] == null
            ? null
            : (json['gif_duration']! as num).toInt(),
        thumbnailUrl: json['thumbnail_url']! as String,
        thumbnailMimeType: json['thumbnail_mime_type'] == null
            ? null
            : json['thumbnail_mime_type']! as String,
        title: json['title'] == null ? null : json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid URL for the GIF file
  final String gifUrl;

  /// Optional. Width of the GIF
  final int? gifWidth;

  /// Optional. Height of the GIF
  final int? gifHeight;

  /// Optional. Duration of the GIF in seconds
  final int? gifDuration;

  /// URL of the static (JPEG or GIF) or animated (MPEG4) thumbnail for the
  /// result
  final String thumbnailUrl;

  /// Optional. MIME type of the thumbnail, must be one of “image/jpeg”,
  /// “image/gif”, or “video/mp4”. Defaults to “image/jpeg”.
  final String? thumbnailMimeType;

  /// Optional. Title for the result
  final String? title;

  /// Optional. Caption of the GIF file to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the GIF animation
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'gif';

  @override
  Map<String, Object?> toJson() => {
    'type': 'gif',
    'id': id,
    'gif_url': gifUrl,
    'gif_width': ?gifWidth,
    'gif_height': ?gifHeight,
    'gif_duration': ?gifDuration,
    'thumbnail_url': thumbnailUrl,
    'thumbnail_mime_type': ?thumbnailMimeType,
    'title': ?title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a video animation (H.264/MPEG-4 AVC video without
/// sound). By default, this animated MPEG-4 file will be sent by the user with
/// an optional caption. Alternatively, you can use input_message_content to
/// send a message with the specified content instead of the animation.
final class InlineQueryResultMpeg4Gif implements InlineQueryResult {
  /// An InlineQueryResultMpeg4Gif of its fields.
  const InlineQueryResultMpeg4Gif({
    required this.id,
    required this.mpeg4Url,
    required this.thumbnailUrl,
    this.mpeg4Width,
    this.mpeg4Height,
    this.mpeg4Duration,
    this.thumbnailMimeType,
    this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultMpeg4Gif from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultMpeg4Gif.fromJson(Map<String, Object?> json) =>
      InlineQueryResultMpeg4Gif(
        id: json['id']! as String,
        mpeg4Url: json['mpeg4_url']! as String,
        mpeg4Width: json['mpeg4_width'] == null
            ? null
            : (json['mpeg4_width']! as num).toInt(),
        mpeg4Height: json['mpeg4_height'] == null
            ? null
            : (json['mpeg4_height']! as num).toInt(),
        mpeg4Duration: json['mpeg4_duration'] == null
            ? null
            : (json['mpeg4_duration']! as num).toInt(),
        thumbnailUrl: json['thumbnail_url']! as String,
        thumbnailMimeType: json['thumbnail_mime_type'] == null
            ? null
            : json['thumbnail_mime_type']! as String,
        title: json['title'] == null ? null : json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid URL for the MPEG4 file
  final String mpeg4Url;

  /// Optional. Video width
  final int? mpeg4Width;

  /// Optional. Video height
  final int? mpeg4Height;

  /// Optional. Video duration in seconds
  final int? mpeg4Duration;

  /// URL of the static (JPEG or GIF) or animated (MPEG4) thumbnail for the
  /// result
  final String thumbnailUrl;

  /// Optional. MIME type of the thumbnail, must be one of “image/jpeg”,
  /// “image/gif”, or “video/mp4”. Defaults to “image/jpeg”.
  final String? thumbnailMimeType;

  /// Optional. Title for the result
  final String? title;

  /// Optional. Caption of the MPEG-4 file to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the video animation
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'mpeg4_gif';

  @override
  Map<String, Object?> toJson() => {
    'type': 'mpeg4_gif',
    'id': id,
    'mpeg4_url': mpeg4Url,
    'mpeg4_width': ?mpeg4Width,
    'mpeg4_height': ?mpeg4Height,
    'mpeg4_duration': ?mpeg4Duration,
    'thumbnail_url': thumbnailUrl,
    'thumbnail_mime_type': ?thumbnailMimeType,
    'title': ?title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a page containing an embedded video player or a video
/// file. By default, this video file will be sent by the user with an optional
/// caption. Alternatively, you can use input_message_content to send a message
/// with the specified content instead of the video.
///
/// If an InlineQueryResultVideo message contains an embedded video (e.g.,
/// YouTube), you must replace its content using input_message_content.
final class InlineQueryResultVideo implements InlineQueryResult {
  /// An InlineQueryResultVideo of its fields.
  const InlineQueryResultVideo({
    required this.id,
    required this.videoUrl,
    required this.mimeType,
    required this.thumbnailUrl,
    required this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.videoWidth,
    this.videoHeight,
    this.videoDuration,
    this.description,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultVideo from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultVideo.fromJson(Map<String, Object?> json) =>
      InlineQueryResultVideo(
        id: json['id']! as String,
        videoUrl: json['video_url']! as String,
        mimeType: json['mime_type']! as String,
        thumbnailUrl: json['thumbnail_url']! as String,
        title: json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        videoWidth: json['video_width'] == null
            ? null
            : (json['video_width']! as num).toInt(),
        videoHeight: json['video_height'] == null
            ? null
            : (json['video_height']! as num).toInt(),
        videoDuration: json['video_duration'] == null
            ? null
            : (json['video_duration']! as num).toInt(),
        description: json['description'] == null
            ? null
            : json['description']! as String,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid URL for the embedded video player or video file
  final String videoUrl;

  /// MIME type of the content of the video URL, “text/html” or “video/mp4”
  final String mimeType;

  /// URL of the thumbnail (JPEG only) for the video
  final String thumbnailUrl;

  /// Title for the result
  final String title;

  /// Optional. Caption of the video to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the video caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Video width
  final int? videoWidth;

  /// Optional. Video height
  final int? videoHeight;

  /// Optional. Video duration in seconds
  final int? videoDuration;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the video. This
  /// field is required if InlineQueryResultVideo is used to send an HTML page
  /// as a result (e.g., a YouTube video).
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'id': id,
    'video_url': videoUrl,
    'mime_type': mimeType,
    'thumbnail_url': thumbnailUrl,
    'title': title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'video_width': ?videoWidth,
    'video_height': ?videoHeight,
    'video_duration': ?videoDuration,
    'description': ?description,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to an MP3 audio file. By default, this audio file will be
/// sent by the user. Alternatively, you can use input_message_content to send a
/// message with the specified content instead of the audio.
final class InlineQueryResultAudio implements InlineQueryResult {
  /// An InlineQueryResultAudio of its fields.
  const InlineQueryResultAudio({
    required this.id,
    required this.audioUrl,
    required this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.performer,
    this.audioDuration,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultAudio from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultAudio.fromJson(Map<String, Object?> json) =>
      InlineQueryResultAudio(
        id: json['id']! as String,
        audioUrl: json['audio_url']! as String,
        title: json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        performer: json['performer'] == null
            ? null
            : json['performer']! as String,
        audioDuration: json['audio_duration'] == null
            ? null
            : (json['audio_duration']! as num).toInt(),
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid URL for the audio file
  final String audioUrl;

  /// Title
  final String title;

  /// Optional. Caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the audio caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Performer
  final String? performer;

  /// Optional. Audio duration in seconds
  final int? audioDuration;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the audio
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'audio';

  @override
  Map<String, Object?> toJson() => {
    'type': 'audio',
    'id': id,
    'audio_url': audioUrl,
    'title': title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'performer': ?performer,
    'audio_duration': ?audioDuration,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a voice recording in an .OGG container encoded with
/// OPUS. By default, this voice recording will be sent by the user.
/// Alternatively, you can use input_message_content to send a message with the
/// specified content instead of the voice message.
final class InlineQueryResultVoice implements InlineQueryResult {
  /// An InlineQueryResultVoice of its fields.
  const InlineQueryResultVoice({
    required this.id,
    required this.voiceUrl,
    required this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.voiceDuration,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultVoice from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultVoice.fromJson(Map<String, Object?> json) =>
      InlineQueryResultVoice(
        id: json['id']! as String,
        voiceUrl: json['voice_url']! as String,
        title: json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        voiceDuration: json['voice_duration'] == null
            ? null
            : (json['voice_duration']! as num).toInt(),
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid URL for the voice recording
  final String voiceUrl;

  /// Recording title
  final String title;

  /// Optional. Caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the voice message caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Recording duration in seconds
  final int? voiceDuration;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the voice recording
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'voice';

  @override
  Map<String, Object?> toJson() => {
    'type': 'voice',
    'id': id,
    'voice_url': voiceUrl,
    'title': title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'voice_duration': ?voiceDuration,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a file. By default, this file will be sent by the user
/// with an optional caption. Alternatively, you can use input_message_content
/// to send a message with the specified content instead of the file. Currently,
/// only .PDF and .ZIP files can be sent using this method.
final class InlineQueryResultDocument implements InlineQueryResult {
  /// An InlineQueryResultDocument of its fields.
  const InlineQueryResultDocument({
    required this.id,
    required this.title,
    required this.documentUrl,
    required this.mimeType,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.description,
    this.replyMarkup,
    this.inputMessageContent,
    this.thumbnailUrl,
    this.thumbnailWidth,
    this.thumbnailHeight,
  });

  /// Reads an InlineQueryResultDocument from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultDocument.fromJson(Map<String, Object?> json) =>
      InlineQueryResultDocument(
        id: json['id']! as String,
        title: json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        documentUrl: json['document_url']! as String,
        mimeType: json['mime_type']! as String,
        description: json['description'] == null
            ? null
            : json['description']! as String,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
        thumbnailUrl: json['thumbnail_url'] == null
            ? null
            : json['thumbnail_url']! as String,
        thumbnailWidth: json['thumbnail_width'] == null
            ? null
            : (json['thumbnail_width']! as num).toInt(),
        thumbnailHeight: json['thumbnail_height'] == null
            ? null
            : (json['thumbnail_height']! as num).toInt(),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// Title for the result
  final String title;

  /// Optional. Caption of the document to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the document caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// A valid URL for the file
  final String documentUrl;

  /// MIME type of the content of the file, either “application/pdf” or
  /// “application/zip”
  final String mimeType;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the file
  final InputMessageContent? inputMessageContent;

  /// Optional. URL of the thumbnail (JPEG only) for the file
  final String? thumbnailUrl;

  /// Optional. Thumbnail width
  final int? thumbnailWidth;

  /// Optional. Thumbnail height
  final int? thumbnailHeight;

  @override
  String get type => 'document';

  @override
  Map<String, Object?> toJson() => {
    'type': 'document',
    'id': id,
    'title': title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'document_url': documentUrl,
    'mime_type': mimeType,
    'description': ?description,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
    'thumbnail_url': ?thumbnailUrl,
    'thumbnail_width': ?thumbnailWidth,
    'thumbnail_height': ?thumbnailHeight,
  };
}

/// Represents a location on a map. By default, the location will be sent by the
/// user. Alternatively, you can use input_message_content to send a message
/// with the specified content instead of the location.
final class InlineQueryResultLocation implements InlineQueryResult {
  /// An InlineQueryResultLocation of its fields.
  const InlineQueryResultLocation({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.title,
    this.horizontalAccuracy,
    this.livePeriod,
    this.heading,
    this.proximityAlertRadius,
    this.replyMarkup,
    this.inputMessageContent,
    this.thumbnailUrl,
    this.thumbnailWidth,
    this.thumbnailHeight,
  });

  /// Reads an InlineQueryResultLocation from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultLocation.fromJson(Map<String, Object?> json) =>
      InlineQueryResultLocation(
        id: json['id']! as String,
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        title: json['title']! as String,
        horizontalAccuracy: json['horizontal_accuracy'] == null
            ? null
            : (json['horizontal_accuracy']! as num).toDouble(),
        livePeriod: json['live_period'] == null
            ? null
            : (json['live_period']! as num).toInt(),
        heading: json['heading'] == null
            ? null
            : (json['heading']! as num).toInt(),
        proximityAlertRadius: json['proximity_alert_radius'] == null
            ? null
            : (json['proximity_alert_radius']! as num).toInt(),
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
        thumbnailUrl: json['thumbnail_url'] == null
            ? null
            : json['thumbnail_url']! as String,
        thumbnailWidth: json['thumbnail_width'] == null
            ? null
            : (json['thumbnail_width']! as num).toInt(),
        thumbnailHeight: json['thumbnail_height'] == null
            ? null
            : (json['thumbnail_height']! as num).toInt(),
      );

  /// Unique identifier for this result, 1-64 Bytes
  final String id;

  /// Location latitude in degrees
  final double latitude;

  /// Location longitude in degrees
  final double longitude;

  /// Location title
  final String title;

  /// Optional. The radius of uncertainty for the location, measured in meters;
  /// 0-1500
  final double? horizontalAccuracy;

  /// Optional. Period in seconds during which the location can be updated, must
  /// be between 60 and 86400, or 0x7FFFFFFF for live locations that can be
  /// edited indefinitely
  final int? livePeriod;

  /// Optional. For live locations, a direction in which the user is moving, in
  /// degrees. Must be between 1 and 360 if specified.
  final int? heading;

  /// Optional. For live locations, a maximum distance for proximity alerts
  /// about approaching another chat member, in meters. Must be between 1 and
  /// 100000 if specified.
  final int? proximityAlertRadius;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the location
  final InputMessageContent? inputMessageContent;

  /// Optional. Url of the thumbnail for the result
  final String? thumbnailUrl;

  /// Optional. Thumbnail width
  final int? thumbnailWidth;

  /// Optional. Thumbnail height
  final int? thumbnailHeight;

  @override
  String get type => 'location';

  @override
  Map<String, Object?> toJson() => {
    'type': 'location',
    'id': id,
    'latitude': latitude,
    'longitude': longitude,
    'title': title,
    'horizontal_accuracy': ?horizontalAccuracy,
    'live_period': ?livePeriod,
    'heading': ?heading,
    'proximity_alert_radius': ?proximityAlertRadius,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
    'thumbnail_url': ?thumbnailUrl,
    'thumbnail_width': ?thumbnailWidth,
    'thumbnail_height': ?thumbnailHeight,
  };
}

/// Represents a venue. By default, the venue will be sent by the user.
/// Alternatively, you can use input_message_content to send a message with the
/// specified content instead of the venue.
final class InlineQueryResultVenue implements InlineQueryResult {
  /// An InlineQueryResultVenue of its fields.
  const InlineQueryResultVenue({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.title,
    required this.address,
    this.foursquareId,
    this.foursquareType,
    this.googlePlaceId,
    this.googlePlaceType,
    this.replyMarkup,
    this.inputMessageContent,
    this.thumbnailUrl,
    this.thumbnailWidth,
    this.thumbnailHeight,
  });

  /// Reads an InlineQueryResultVenue from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultVenue.fromJson(Map<String, Object?> json) =>
      InlineQueryResultVenue(
        id: json['id']! as String,
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        title: json['title']! as String,
        address: json['address']! as String,
        foursquareId: json['foursquare_id'] == null
            ? null
            : json['foursquare_id']! as String,
        foursquareType: json['foursquare_type'] == null
            ? null
            : json['foursquare_type']! as String,
        googlePlaceId: json['google_place_id'] == null
            ? null
            : json['google_place_id']! as String,
        googlePlaceType: json['google_place_type'] == null
            ? null
            : json['google_place_type']! as String,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
        thumbnailUrl: json['thumbnail_url'] == null
            ? null
            : json['thumbnail_url']! as String,
        thumbnailWidth: json['thumbnail_width'] == null
            ? null
            : (json['thumbnail_width']! as num).toInt(),
        thumbnailHeight: json['thumbnail_height'] == null
            ? null
            : (json['thumbnail_height']! as num).toInt(),
      );

  /// Unique identifier for this result, 1-64 Bytes
  final String id;

  /// Latitude of the venue location in degrees
  final double latitude;

  /// Longitude of the venue location in degrees
  final double longitude;

  /// Title of the venue
  final String title;

  /// Address of the venue
  final String address;

  /// Optional. Foursquare identifier of the venue if known
  final String? foursquareId;

  /// Optional. Foursquare type of the venue, if known. (For example,
  /// “arts_entertainment/default”, “arts_entertainment/aquarium” or
  /// “food/icecream”.)
  final String? foursquareType;

  /// Optional. Google Places identifier of the venue
  final String? googlePlaceId;

  /// Optional. Google Places type of the venue. (See supported types.)
  final String? googlePlaceType;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the venue
  final InputMessageContent? inputMessageContent;

  /// Optional. Url of the thumbnail for the result
  final String? thumbnailUrl;

  /// Optional. Thumbnail width
  final int? thumbnailWidth;

  /// Optional. Thumbnail height
  final int? thumbnailHeight;

  @override
  String get type => 'venue';

  @override
  Map<String, Object?> toJson() => {
    'type': 'venue',
    'id': id,
    'latitude': latitude,
    'longitude': longitude,
    'title': title,
    'address': address,
    'foursquare_id': ?foursquareId,
    'foursquare_type': ?foursquareType,
    'google_place_id': ?googlePlaceId,
    'google_place_type': ?googlePlaceType,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
    'thumbnail_url': ?thumbnailUrl,
    'thumbnail_width': ?thumbnailWidth,
    'thumbnail_height': ?thumbnailHeight,
  };
}

/// Represents a contact with a phone number. By default, this contact will be
/// sent by the user. Alternatively, you can use input_message_content to send a
/// message with the specified content instead of the contact.
final class InlineQueryResultContact implements InlineQueryResult {
  /// An InlineQueryResultContact of its fields.
  const InlineQueryResultContact({
    required this.id,
    required this.phoneNumber,
    required this.firstName,
    this.lastName,
    this.vcard,
    this.replyMarkup,
    this.inputMessageContent,
    this.thumbnailUrl,
    this.thumbnailWidth,
    this.thumbnailHeight,
  });

  /// Reads an InlineQueryResultContact from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultContact.fromJson(Map<String, Object?> json) =>
      InlineQueryResultContact(
        id: json['id']! as String,
        phoneNumber: json['phone_number']! as String,
        firstName: json['first_name']! as String,
        lastName: json['last_name'] == null
            ? null
            : json['last_name']! as String,
        vcard: json['vcard'] == null ? null : json['vcard']! as String,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
        thumbnailUrl: json['thumbnail_url'] == null
            ? null
            : json['thumbnail_url']! as String,
        thumbnailWidth: json['thumbnail_width'] == null
            ? null
            : (json['thumbnail_width']! as num).toInt(),
        thumbnailHeight: json['thumbnail_height'] == null
            ? null
            : (json['thumbnail_height']! as num).toInt(),
      );

  /// Unique identifier for this result, 1-64 Bytes
  final String id;

  /// Contact's phone number
  final String phoneNumber;

  /// Contact's first name
  final String firstName;

  /// Optional. Contact's last name
  final String? lastName;

  /// Optional. Additional data about the contact in the form of a vCard, 0-2048
  /// bytes
  final String? vcard;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the contact
  final InputMessageContent? inputMessageContent;

  /// Optional. Url of the thumbnail for the result
  final String? thumbnailUrl;

  /// Optional. Thumbnail width
  final int? thumbnailWidth;

  /// Optional. Thumbnail height
  final int? thumbnailHeight;

  @override
  String get type => 'contact';

  @override
  Map<String, Object?> toJson() => {
    'type': 'contact',
    'id': id,
    'phone_number': phoneNumber,
    'first_name': firstName,
    'last_name': ?lastName,
    'vcard': ?vcard,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
    'thumbnail_url': ?thumbnailUrl,
    'thumbnail_width': ?thumbnailWidth,
    'thumbnail_height': ?thumbnailHeight,
  };
}

/// Represents a Game.
final class InlineQueryResultGame implements InlineQueryResult {
  /// An InlineQueryResultGame of its fields.
  const InlineQueryResultGame({
    required this.id,
    required this.gameShortName,
    this.replyMarkup,
  });

  /// Reads an InlineQueryResultGame from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultGame.fromJson(Map<String, Object?> json) =>
      InlineQueryResultGame(
        id: json['id']! as String,
        gameShortName: json['game_short_name']! as String,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// Short name of the game
  final String gameShortName;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get type => 'game';

  @override
  Map<String, Object?> toJson() => {
    'type': 'game',
    'id': id,
    'game_short_name': gameShortName,
    'reply_markup': ?replyMarkup?.toJson(),
  };
}

/// Represents a link to a photo stored on the Telegram servers. By default,
/// this photo will be sent by the user with an optional caption. Alternatively,
/// you can use input_message_content to send a message with the specified
/// content instead of the photo.
final class InlineQueryResultCachedPhoto implements InlineQueryResult {
  /// An InlineQueryResultCachedPhoto of its fields.
  const InlineQueryResultCachedPhoto({
    required this.id,
    required this.photoFileId,
    this.title,
    this.description,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedPhoto from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedPhoto.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedPhoto(
        id: json['id']! as String,
        photoFileId: json['photo_file_id']! as String,
        title: json['title'] == null ? null : json['title']! as String,
        description: json['description'] == null
            ? null
            : json['description']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier of the photo
  final String photoFileId;

  /// Optional. Title for the result
  final String? title;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Caption of the photo to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the photo caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the photo
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'photo',
    'id': id,
    'photo_file_id': photoFileId,
    'title': ?title,
    'description': ?description,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to an animated GIF file stored on the Telegram servers. By
/// default, this animated GIF file will be sent by the user with an optional
/// caption. Alternatively, you can use input_message_content to send a message
/// with the specified content instead of the animation.
final class InlineQueryResultCachedGif implements InlineQueryResult {
  /// An InlineQueryResultCachedGif of its fields.
  const InlineQueryResultCachedGif({
    required this.id,
    required this.gifFileId,
    this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedGif from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InlineQueryResultCachedGif.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedGif(
        id: json['id']! as String,
        gifFileId: json['gif_file_id']! as String,
        title: json['title'] == null ? null : json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier for the GIF file
  final String gifFileId;

  /// Optional. Title for the result
  final String? title;

  /// Optional. Caption of the GIF file to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the GIF animation
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'gif';

  @override
  Map<String, Object?> toJson() => {
    'type': 'gif',
    'id': id,
    'gif_file_id': gifFileId,
    'title': ?title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a video animation (H.264/MPEG-4 AVC video without
/// sound) stored on the Telegram servers. By default, this animated MPEG-4 file
/// will be sent by the user with an optional caption. Alternatively, you can
/// use input_message_content to send a message with the specified content
/// instead of the animation.
final class InlineQueryResultCachedMpeg4Gif implements InlineQueryResult {
  /// An InlineQueryResultCachedMpeg4Gif of its fields.
  const InlineQueryResultCachedMpeg4Gif({
    required this.id,
    required this.mpeg4FileId,
    this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedMpeg4Gif from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedMpeg4Gif.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedMpeg4Gif(
        id: json['id']! as String,
        mpeg4FileId: json['mpeg4_file_id']! as String,
        title: json['title'] == null ? null : json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier for the MPEG4 file
  final String mpeg4FileId;

  /// Optional. Title for the result
  final String? title;

  /// Optional. Caption of the MPEG-4 file to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the video animation
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'mpeg4_gif';

  @override
  Map<String, Object?> toJson() => {
    'type': 'mpeg4_gif',
    'id': id,
    'mpeg4_file_id': mpeg4FileId,
    'title': ?title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a sticker stored on the Telegram servers. By default,
/// this sticker will be sent by the user. Alternatively, you can use
/// input_message_content to send a message with the specified content instead
/// of the sticker.
final class InlineQueryResultCachedSticker implements InlineQueryResult {
  /// An InlineQueryResultCachedSticker of its fields.
  const InlineQueryResultCachedSticker({
    required this.id,
    required this.stickerFileId,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedSticker from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedSticker.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedSticker(
        id: json['id']! as String,
        stickerFileId: json['sticker_file_id']! as String,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier of the sticker
  final String stickerFileId;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the sticker
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'sticker';

  @override
  Map<String, Object?> toJson() => {
    'type': 'sticker',
    'id': id,
    'sticker_file_id': stickerFileId,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a file stored on the Telegram servers. By default, this
/// file will be sent by the user with an optional caption. Alternatively, you
/// can use input_message_content to send a message with the specified content
/// instead of the file.
final class InlineQueryResultCachedDocument implements InlineQueryResult {
  /// An InlineQueryResultCachedDocument of its fields.
  const InlineQueryResultCachedDocument({
    required this.id,
    required this.title,
    required this.documentFileId,
    this.description,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedDocument from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedDocument.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedDocument(
        id: json['id']! as String,
        title: json['title']! as String,
        documentFileId: json['document_file_id']! as String,
        description: json['description'] == null
            ? null
            : json['description']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// Title for the result
  final String title;

  /// A valid file identifier for the file
  final String documentFileId;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Caption of the document to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the document caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the file
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'document';

  @override
  Map<String, Object?> toJson() => {
    'type': 'document',
    'id': id,
    'title': title,
    'document_file_id': documentFileId,
    'description': ?description,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a video file stored on the Telegram servers. By
/// default, this video file will be sent by the user with an optional caption.
/// Alternatively, you can use input_message_content to send a message with the
/// specified content instead of the video.
final class InlineQueryResultCachedVideo implements InlineQueryResult {
  /// An InlineQueryResultCachedVideo of its fields.
  const InlineQueryResultCachedVideo({
    required this.id,
    required this.videoFileId,
    required this.title,
    this.description,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedVideo from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedVideo.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedVideo(
        id: json['id']! as String,
        videoFileId: json['video_file_id']! as String,
        title: json['title']! as String,
        description: json['description'] == null
            ? null
            : json['description']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier for the video file
  final String videoFileId;

  /// Title for the result
  final String title;

  /// Optional. Short description of the result
  final String? description;

  /// Optional. Caption of the video to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the video caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the video
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'id': id,
    'video_file_id': videoFileId,
    'title': title,
    'description': ?description,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to a voice message stored on the Telegram servers. By
/// default, this voice message will be sent by the user. Alternatively, you can
/// use input_message_content to send a message with the specified content
/// instead of the voice message.
final class InlineQueryResultCachedVoice implements InlineQueryResult {
  /// An InlineQueryResultCachedVoice of its fields.
  const InlineQueryResultCachedVoice({
    required this.id,
    required this.voiceFileId,
    required this.title,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedVoice from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedVoice.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedVoice(
        id: json['id']! as String,
        voiceFileId: json['voice_file_id']! as String,
        title: json['title']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier for the voice message
  final String voiceFileId;

  /// Voice message title
  final String title;

  /// Optional. Caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the voice message caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the voice message
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'voice';

  @override
  Map<String, Object?> toJson() => {
    'type': 'voice',
    'id': id,
    'voice_file_id': voiceFileId,
    'title': title,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// Represents a link to an MP3 audio file stored on the Telegram servers. By
/// default, this audio file will be sent by the user. Alternatively, you can
/// use input_message_content to send a message with the specified content
/// instead of the audio.
final class InlineQueryResultCachedAudio implements InlineQueryResult {
  /// An InlineQueryResultCachedAudio of its fields.
  const InlineQueryResultCachedAudio({
    required this.id,
    required this.audioFileId,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.replyMarkup,
    this.inputMessageContent,
  });

  /// Reads an InlineQueryResultCachedAudio from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InlineQueryResultCachedAudio.fromJson(Map<String, Object?> json) =>
      InlineQueryResultCachedAudio(
        id: json['id']! as String,
        audioFileId: json['audio_file_id']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        replyMarkup: json['reply_markup'] == null
            ? null
            : InlineKeyboardMarkup.fromJson(
                json['reply_markup']! as Map<String, Object?>,
              ),
        inputMessageContent: json['input_message_content'] == null
            ? null
            : InputMessageContent.fromJson(
                json['input_message_content']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier for this result, 1-64 bytes
  final String id;

  /// A valid file identifier for the audio file
  final String audioFileId;

  /// Optional. Caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the audio caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Inline keyboard attached to the message
  final InlineKeyboardMarkup? replyMarkup;

  /// Optional. Content of the message to be sent instead of the audio
  final InputMessageContent? inputMessageContent;

  @override
  String get type => 'audio';

  @override
  Map<String, Object?> toJson() => {
    'type': 'audio',
    'id': id,
    'audio_file_id': audioFileId,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'reply_markup': ?replyMarkup?.toJson(),
    'input_message_content': ?inputMessageContent?.toJson(),
  };
}

/// This object represents the content of a message to be sent as a result of an
/// inline query. Telegram clients currently support the following types:
sealed class InputMessageContent {
  const InputMessageContent();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputMessageContent].
  factory InputMessageContent.fromJson(Map<String, Object?> json) {
    if (json.containsKey('title') &&
        json.containsKey('description') &&
        json.containsKey('payload') &&
        json.containsKey('currency') &&
        json.containsKey('prices')) {
      return InputInvoiceMessageContent.fromJson(json);
    }
    if (json.containsKey('latitude') &&
        json.containsKey('longitude') &&
        json.containsKey('title') &&
        json.containsKey('address')) {
      return InputVenueMessageContent.fromJson(json);
    }
    if (json.containsKey('latitude') && json.containsKey('longitude')) {
      return InputLocationMessageContent.fromJson(json);
    }
    if (json.containsKey('phone_number') && json.containsKey('first_name')) {
      return InputContactMessageContent.fromJson(json);
    }
    if (json.containsKey('message_text')) {
      return InputTextMessageContent.fromJson(json);
    }
    if (json.containsKey('rich_message')) {
      return InputRichMessageContent.fromJson(json);
    }
    if (json.containsKey('html')) {
      return InputWidgetMessageContent.fromJson(json);
    }
    if (json.containsKey('widget_id')) {
      return InputSharedWidgetMessageContent.fromJson(json);
    }
    return UnknownInputMessageContent(json);
  }

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputMessageContent of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputMessageContent extends InputMessageContent {
  /// The member [json].
  const UnknownInputMessageContent(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents the content of a text message to be sent as the result of an
/// inline query.
final class InputTextMessageContent implements InputMessageContent {
  /// An InputTextMessageContent of its fields.
  const InputTextMessageContent({
    required this.messageText,
    this.parseMode,
    this.entities,
    this.linkPreviewOptions,
  });

  /// Reads an InputTextMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputTextMessageContent.fromJson(Map<String, Object?> json) =>
      InputTextMessageContent(
        messageText: json['message_text']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        entities: json['entities'] == null
            ? null
            : [
                for (final e in json['entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        linkPreviewOptions: json['link_preview_options'] == null
            ? null
            : LinkPreviewOptions.fromJson(
                json['link_preview_options']! as Map<String, Object?>,
              ),
      );

  /// Text of the message to be sent, 1-4096 characters
  final String messageText;

  /// Optional. Mode for parsing entities in the message text. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in message text, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? entities;

  /// Optional. Link preview generation options for the message
  final LinkPreviewOptions? linkPreviewOptions;

  @override
  Map<String, Object?> toJson() => {
    'message_text': messageText,
    'parse_mode': ?parseMode,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'link_preview_options': ?linkPreviewOptions?.toJson(),
  };
}

/// Represents the content of a rich message to be sent as the result of an
/// inline query.
final class InputRichMessageContent implements InputMessageContent {
  /// An InputRichMessageContent of its fields.
  const InputRichMessageContent({required this.richMessage});

  /// Reads an InputRichMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputRichMessageContent.fromJson(Map<String, Object?> json) =>
      InputRichMessageContent(
        richMessage: InputRichMessage.fromJson(
          json['rich_message']! as Map<String, Object?>,
        ),
      );

  /// The message to be sent. Only previously uploaded files may be used in the
  /// message.
  final InputRichMessage richMessage;

  @override
  Map<String, Object?> toJson() => {'rich_message': richMessage.toJson()};
}

/// Represents the content of a location message to be sent as the result of an
/// inline query.
final class InputLocationMessageContent implements InputMessageContent {
  /// An InputLocationMessageContent of its fields.
  const InputLocationMessageContent({
    required this.latitude,
    required this.longitude,
    this.horizontalAccuracy,
    this.livePeriod,
    this.heading,
    this.proximityAlertRadius,
  });

  /// Reads an InputLocationMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputLocationMessageContent.fromJson(Map<String, Object?> json) =>
      InputLocationMessageContent(
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        horizontalAccuracy: json['horizontal_accuracy'] == null
            ? null
            : (json['horizontal_accuracy']! as num).toDouble(),
        livePeriod: json['live_period'] == null
            ? null
            : (json['live_period']! as num).toInt(),
        heading: json['heading'] == null
            ? null
            : (json['heading']! as num).toInt(),
        proximityAlertRadius: json['proximity_alert_radius'] == null
            ? null
            : (json['proximity_alert_radius']! as num).toInt(),
      );

  /// Latitude of the location in degrees
  final double latitude;

  /// Longitude of the location in degrees
  final double longitude;

  /// Optional. The radius of uncertainty for the location, measured in meters;
  /// 0-1500
  final double? horizontalAccuracy;

  /// Optional. Period in seconds during which the location can be updated, must
  /// be between 60 and 86400, or 0x7FFFFFFF for live locations that can be
  /// edited indefinitely
  final int? livePeriod;

  /// Optional. For live locations, a direction in which the user is moving, in
  /// degrees. Must be between 1 and 360 if specified.
  final int? heading;

  /// Optional. For live locations, a maximum distance for proximity alerts
  /// about approaching another chat member, in meters. Must be between 1 and
  /// 100000 if specified.
  final int? proximityAlertRadius;

  @override
  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'horizontal_accuracy': ?horizontalAccuracy,
    'live_period': ?livePeriod,
    'heading': ?heading,
    'proximity_alert_radius': ?proximityAlertRadius,
  };
}

/// Represents the content of a venue message to be sent as the result of an
/// inline query.
final class InputVenueMessageContent implements InputMessageContent {
  /// An InputVenueMessageContent of its fields.
  const InputVenueMessageContent({
    required this.latitude,
    required this.longitude,
    required this.title,
    required this.address,
    this.foursquareId,
    this.foursquareType,
    this.googlePlaceId,
    this.googlePlaceType,
  });

  /// Reads an InputVenueMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputVenueMessageContent.fromJson(Map<String, Object?> json) =>
      InputVenueMessageContent(
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        title: json['title']! as String,
        address: json['address']! as String,
        foursquareId: json['foursquare_id'] == null
            ? null
            : json['foursquare_id']! as String,
        foursquareType: json['foursquare_type'] == null
            ? null
            : json['foursquare_type']! as String,
        googlePlaceId: json['google_place_id'] == null
            ? null
            : json['google_place_id']! as String,
        googlePlaceType: json['google_place_type'] == null
            ? null
            : json['google_place_type']! as String,
      );

  /// Latitude of the venue in degrees
  final double latitude;

  /// Longitude of the venue in degrees
  final double longitude;

  /// Name of the venue
  final String title;

  /// Address of the venue
  final String address;

  /// Optional. Foursquare identifier of the venue, if known
  final String? foursquareId;

  /// Optional. Foursquare type of the venue, if known. (For example,
  /// “arts_entertainment/default”, “arts_entertainment/aquarium” or
  /// “food/icecream”.)
  final String? foursquareType;

  /// Optional. Google Places identifier of the venue
  final String? googlePlaceId;

  /// Optional. Google Places type of the venue. (See supported types.)
  final String? googlePlaceType;

  @override
  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'title': title,
    'address': address,
    'foursquare_id': ?foursquareId,
    'foursquare_type': ?foursquareType,
    'google_place_id': ?googlePlaceId,
    'google_place_type': ?googlePlaceType,
  };
}

/// Represents the content of a contact message to be sent as the result of an
/// inline query.
final class InputContactMessageContent implements InputMessageContent {
  /// An InputContactMessageContent of its fields.
  const InputContactMessageContent({
    required this.phoneNumber,
    required this.firstName,
    this.lastName,
    this.vcard,
  });

  /// Reads an InputContactMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputContactMessageContent.fromJson(Map<String, Object?> json) =>
      InputContactMessageContent(
        phoneNumber: json['phone_number']! as String,
        firstName: json['first_name']! as String,
        lastName: json['last_name'] == null
            ? null
            : json['last_name']! as String,
        vcard: json['vcard'] == null ? null : json['vcard']! as String,
      );

  /// Contact's phone number
  final String phoneNumber;

  /// Contact's first name
  final String firstName;

  /// Optional. Contact's last name
  final String? lastName;

  /// Optional. Additional data about the contact in the form of a vCard, 0-2048
  /// bytes
  final String? vcard;

  @override
  Map<String, Object?> toJson() => {
    'phone_number': phoneNumber,
    'first_name': firstName,
    'last_name': ?lastName,
    'vcard': ?vcard,
  };
}

/// Represents the content of an invoice message to be sent as the result of an
/// inline query.
final class InputInvoiceMessageContent implements InputMessageContent {
  /// An InputInvoiceMessageContent of its fields.
  const InputInvoiceMessageContent({
    required this.title,
    required this.description,
    required this.payload,
    required this.currency,
    required this.prices,
    this.providerToken,
    this.maxTipAmount,
    this.suggestedTipAmounts,
    this.providerData,
    this.photoUrl,
    this.photoSize,
    this.photoWidth,
    this.photoHeight,
    this.needName,
    this.needPhoneNumber,
    this.needEmail,
    this.needShippingAddress,
    this.sendPhoneNumberToProvider,
    this.sendEmailToProvider,
    this.isFlexible,
  });

  /// Reads an InputInvoiceMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputInvoiceMessageContent.fromJson(
    Map<String, Object?> json,
  ) => InputInvoiceMessageContent(
    title: json['title']! as String,
    description: json['description']! as String,
    payload: json['payload']! as String,
    providerToken: json['provider_token'] == null
        ? null
        : json['provider_token']! as String,
    currency: json['currency']! as String,
    prices: [
      for (final e in json['prices']! as List<Object?>)
        LabeledPrice.fromJson(e! as Map<String, Object?>),
    ],
    maxTipAmount: json['max_tip_amount'] == null
        ? null
        : (json['max_tip_amount']! as num).toInt(),
    suggestedTipAmounts: json['suggested_tip_amounts'] == null
        ? null
        : [
            for (final e in json['suggested_tip_amounts']! as List<Object?>)
              (e! as num).toInt(),
          ],
    providerData: json['provider_data'] == null
        ? null
        : json['provider_data']! as String,
    photoUrl: json['photo_url'] == null ? null : json['photo_url']! as String,
    photoSize: json['photo_size'] == null
        ? null
        : (json['photo_size']! as num).toInt(),
    photoWidth: json['photo_width'] == null
        ? null
        : (json['photo_width']! as num).toInt(),
    photoHeight: json['photo_height'] == null
        ? null
        : (json['photo_height']! as num).toInt(),
    needName: json['need_name'] == null ? null : json['need_name']! as bool,
    needPhoneNumber: json['need_phone_number'] == null
        ? null
        : json['need_phone_number']! as bool,
    needEmail: json['need_email'] == null ? null : json['need_email']! as bool,
    needShippingAddress: json['need_shipping_address'] == null
        ? null
        : json['need_shipping_address']! as bool,
    sendPhoneNumberToProvider: json['send_phone_number_to_provider'] == null
        ? null
        : json['send_phone_number_to_provider']! as bool,
    sendEmailToProvider: json['send_email_to_provider'] == null
        ? null
        : json['send_email_to_provider']! as bool,
    isFlexible: json['is_flexible'] == null
        ? null
        : json['is_flexible']! as bool,
  );

  /// Product name, 1-32 characters
  final String title;

  /// Product description, 1-255 characters
  final String description;

  /// Bot-defined invoice payload, 1-128 bytes. This will not be displayed to
  /// the user; use it for your internal processes.
  final String payload;

  /// Optional. Payment provider token, obtained via @BotFather. Pass an empty
  /// string for payments in Telegram Stars.
  final String? providerToken;

  /// Three-letter ISO 4217 currency code, see more on currencies. Pass “XTR”
  /// for payments in Telegram Stars.
  final String currency;

  /// Price breakdown, a JSON-serialized list of components (e.g. product price,
  /// tax, discount, delivery cost, delivery tax, bonus, etc.). Must contain
  /// exactly one item for payments in Telegram Stars.
  final List<LabeledPrice> prices;

  /// Optional. The maximum accepted amount for tips in the smallest units of
  /// the currency (integer, not float/double). For example, for a maximum tip
  /// of US$ 1.45 pass max_tip_amount = 145. See the exp parameter in
  /// currencies.json; it shows the number of digits past the decimal point for
  /// each currency (2 for the majority of currencies). Defaults to 0. Not
  /// supported for payments in Telegram Stars.
  final int? maxTipAmount;

  /// Optional. A JSON-serialized Array of suggested amounts of tips in the
  /// smallest units of the currency (integer, not float/double). At most 4
  /// suggested tip amounts can be specified. The suggested tip amounts must be
  /// positive, passed in a strictly increasing order and must not exceed
  /// max_tip_amount.
  final List<int>? suggestedTipAmounts;

  /// Optional. A JSON-serialized object for data about the invoice, which will
  /// be shared with the payment provider. A detailed description of the
  /// required fields should be provided by the payment provider.
  final String? providerData;

  /// Optional. URL of the product photo for the invoice. Can be a photo of the
  /// goods or a marketing image for a service.
  final String? photoUrl;

  /// Optional. Photo size in bytes
  final int? photoSize;

  /// Optional. Photo width
  final int? photoWidth;

  /// Optional. Photo height
  final int? photoHeight;

  /// Optional. Pass True if you require the user's full name to complete the
  /// order. Ignored for payments in Telegram Stars.
  final bool? needName;

  /// Optional. Pass True if you require the user's phone number to complete the
  /// order. Ignored for payments in Telegram Stars.
  final bool? needPhoneNumber;

  /// Optional. Pass True if you require the user's email address to complete
  /// the order. Ignored for payments in Telegram Stars.
  final bool? needEmail;

  /// Optional. Pass True if you require the user's shipping address to complete
  /// the order. Ignored for payments in Telegram Stars.
  final bool? needShippingAddress;

  /// Optional. Pass True if the user's phone number should be sent to the
  /// provider. Ignored for payments in Telegram Stars.
  final bool? sendPhoneNumberToProvider;

  /// Optional. Pass True if the user's email address should be sent to the
  /// provider. Ignored for payments in Telegram Stars.
  final bool? sendEmailToProvider;

  /// Optional. Pass True if the final price depends on the shipping method.
  /// Ignored for payments in Telegram Stars.
  final bool? isFlexible;

  @override
  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'payload': payload,
    'provider_token': ?providerToken,
    'currency': currency,
    'prices': [for (final e in prices) e.toJson()],
    'max_tip_amount': ?maxTipAmount,
    'suggested_tip_amounts': ?suggestedTipAmounts,
    'provider_data': ?providerData,
    'photo_url': ?photoUrl,
    'photo_size': ?photoSize,
    'photo_width': ?photoWidth,
    'photo_height': ?photoHeight,
    'need_name': ?needName,
    'need_phone_number': ?needPhoneNumber,
    'need_email': ?needEmail,
    'need_shipping_address': ?needShippingAddress,
    'send_phone_number_to_provider': ?sendPhoneNumberToProvider,
    'send_email_to_provider': ?sendEmailToProvider,
    'is_flexible': ?isFlexible,
  };
}

/// Represents the content of a message with an HTML widget to be sent as the
/// result of an inline query. Currently, widgets can't be sent in response to
/// inline queries in the production environment.
final class InputWidgetMessageContent implements InputMessageContent {
  /// An InputWidgetMessageContent of its fields.
  const InputWidgetMessageContent({
    required this.html,
    this.width,
    this.height,
    this.publicData,
    this.chatData,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.allowQueries,
    this.isShared,
  });

  /// Reads an InputWidgetMessageContent from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputWidgetMessageContent.fromJson(
    Map<String, Object?> json,
  ) => InputWidgetMessageContent(
    html: json['html']! as String,
    width: json['width'] == null ? null : (json['width']! as num).toInt(),
    height: json['height'] == null ? null : (json['height']! as num).toInt(),
    publicData: json['public_data'] == null
        ? null
        : json['public_data']! as String,
    chatData: json['chat_data'] == null ? null : json['chat_data']! as String,
    caption: json['caption'] == null ? null : json['caption']! as String,
    parseMode: json['parse_mode'] == null
        ? null
        : json['parse_mode']! as String,
    captionEntities: json['caption_entities'] == null
        ? null
        : [
            for (final e in json['caption_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    showCaptionAboveMedia: json['show_caption_above_media'] == null
        ? null
        : json['show_caption_above_media']! as bool,
    allowQueries: json['allow_queries'] == null
        ? null
        : json['allow_queries']! as bool,
    isShared: json['is_shared'] == null ? null : json['is_shared']! as bool,
  );

  /// HTML code of the widget, 1-32768 bytes. The code must not exceed 4096
  /// bytes when compressed by zlib with the maximum compression level.
  final String html;

  /// Optional. Width of the widget in logical pixels; omit if the widget must
  /// occupy the whole width of the message bubble. The width is clamped by the
  /// app to the range from 200 to the maximum width of the message bubble.
  final int? width;

  /// Optional. Height of the widget in logical pixels; omit if the height of
  /// the widget isn't fixed. The height is clamped by the app to the range
  /// 50-600.
  final int? height;

  /// Optional. Public data of the widget, 0-1024 bytes, which will be available
  /// wherever the widget is shown. If the widget is shared, then all messages
  /// with it will have the same public data.
  final String? publicData;

  /// Optional. Data of the widget, which is specific to the message, 0-1024
  /// bytes
  final String? chatData;

  /// Optional. Widget caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the widget caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the widget
  final bool? showCaptionAboveMedia;

  /// Optional. Pass True to allow the widget to send queries to the bot
  final bool? allowQueries;

  /// Optional. Pass True to create a shared widget. Each message sent from the
  /// result creates a separate shared widget, whose identifier is received by
  /// the bot only in the field widget_id of queries from the widget. To send an
  /// existing shared widget in response to an inline query, use
  /// InputSharedWidgetMessageContent instead.
  final bool? isShared;

  @override
  Map<String, Object?> toJson() => {
    'html': html,
    'width': ?width,
    'height': ?height,
    'public_data': ?publicData,
    'chat_data': ?chatData,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'allow_queries': ?allowQueries,
    'is_shared': ?isShared,
  };
}

/// Represents the content of a message with a shared widget to be sent as the
/// result of an inline query. Currently, widgets can't be sent in response to
/// inline queries in the production environment.
final class InputSharedWidgetMessageContent implements InputMessageContent {
  /// An InputSharedWidgetMessageContent of its fields.
  const InputSharedWidgetMessageContent({
    required this.widgetId,
    this.chatData,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
  });

  /// Reads an InputSharedWidgetMessageContent from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory InputSharedWidgetMessageContent.fromJson(Map<String, Object?> json) =>
      InputSharedWidgetMessageContent(
        widgetId: json['widget_id']! as String,
        chatData: json['chat_data'] == null
            ? null
            : json['chat_data']! as String,
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
      );

  /// Unique identifier of the shared widget created by the bot
  final String widgetId;

  /// Optional. Data of the widget, which is specific to the message, 0-1024
  /// bytes
  final String? chatData;

  /// Optional. Widget caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the widget caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the widget
  final bool? showCaptionAboveMedia;

  @override
  Map<String, Object?> toJson() => {
    'widget_id': widgetId,
    'chat_data': ?chatData,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
  };
}

/// Represents a result of an inline query that was chosen by the user and sent
/// to their chat partner.
///
/// Note: It is necessary to enable inline feedback via @BotFather or using the
/// parameter inline_feedback_share_denominator of the method setMySettings in
/// order to receive these objects in updates.
final class ChosenInlineResult {
  /// A ChosenInlineResult of its fields.
  const ChosenInlineResult({
    required this.resultId,
    required this.from,
    required this.query,
    this.location,
    this.inlineMessageId,
  });

  /// Reads a ChosenInlineResult from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ChosenInlineResult.fromJson(Map<String, Object?> json) =>
      ChosenInlineResult(
        resultId: json['result_id']! as String,
        from: User.fromJson(json['from']! as Map<String, Object?>),
        location: json['location'] == null
            ? null
            : Location.fromJson(json['location']! as Map<String, Object?>),
        inlineMessageId: json['inline_message_id'] == null
            ? null
            : json['inline_message_id']! as String,
        query: json['query']! as String,
      );

  /// The unique identifier for the result that was chosen
  final String resultId;

  /// The user that chose the result
  final User from;

  /// Optional. Sender location, only for bots that enabled user location
  /// requests via @BotFather or using the parameter needs_inline_query_location
  /// of the method setMySettings
  final Location? location;

  /// Optional. Identifier of the sent inline message. Available only if there
  /// is an inline keyboard attached to the message. Will also be received in
  /// callback queries and can be used to edit the message.
  final String? inlineMessageId;

  /// The query that was used to obtain the result
  final String query;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'result_id': resultId,
    'from': from.toJson(),
    'location': ?location?.toJson(),
    'inline_message_id': ?inlineMessageId,
    'query': query,
  };
}
