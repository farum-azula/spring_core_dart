// Written by tool/telegram_bot_api.dart: do not edit.

part of 'telegram_bot_api.dart';

/// This object represents a sticker.
final class Sticker {
  /// A Sticker of its fields.
  const Sticker({
    required this.fileId,
    required this.fileUniqueId,
    required this.type,
    required this.width,
    required this.height,
    required this.isAnimated,
    required this.isVideo,
    this.thumbnail,
    this.emoji,
    this.setName,
    this.premiumAnimation,
    this.maskPosition,
    this.customEmojiId,
    this.needsRepainting,
    this.fileSize,
  });

  /// Reads a Sticker from the JSON of the Bot API; unknown fields are ignored.
  factory Sticker.fromJson(Map<String, Object?> json) => Sticker(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    type: json['type']! as String,
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    isAnimated: json['is_animated']! as bool,
    isVideo: json['is_video']! as bool,
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
    emoji: json['emoji'] == null ? null : json['emoji']! as String,
    setName: json['set_name'] == null ? null : json['set_name']! as String,
    premiumAnimation: json['premium_animation'] == null
        ? null
        : File.fromJson(json['premium_animation']! as Map<String, Object?>),
    maskPosition: json['mask_position'] == null
        ? null
        : MaskPosition.fromJson(json['mask_position']! as Map<String, Object?>),
    customEmojiId: json['custom_emoji_id'] == null
        ? null
        : json['custom_emoji_id']! as String,
    needsRepainting: json['needs_repainting'] == null
        ? null
        : json['needs_repainting']! as bool,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Type of the sticker, currently one of “regular”, “mask”, “custom_emoji”.
  /// The type of the sticker is independent from its format, which is
  /// determined by the fields is_animated and is_video.
  final String type;

  /// Sticker width
  final int width;

  /// Sticker height
  final int height;

  /// True, if the sticker is animated
  final bool isAnimated;

  /// True, if the sticker is a video sticker
  final bool isVideo;

  /// Optional. Sticker thumbnail in the .WEBP or .JPG format
  final PhotoSize? thumbnail;

  /// Optional. Emoji associated with the sticker
  final String? emoji;

  /// Optional. Name of the sticker set to which the sticker belongs
  final String? setName;

  /// Optional. For premium regular stickers, premium animation for the sticker
  final File? premiumAnimation;

  /// Optional. For mask stickers, the position where the mask should be placed
  final MaskPosition? maskPosition;

  /// Optional. For custom emoji stickers, unique identifier of the custom emoji
  final String? customEmojiId;

  /// Optional. True, if the sticker must be repainted to a text color in
  /// messages, the color of the Telegram Premium badge in emoji status, white
  /// color on chat photos, or another appropriate color in other places
  final bool? needsRepainting;

  /// Optional. File size in bytes
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'type': type,
    'width': width,
    'height': height,
    'is_animated': isAnimated,
    'is_video': isVideo,
    'thumbnail': ?thumbnail?.toJson(),
    'emoji': ?emoji,
    'set_name': ?setName,
    'premium_animation': ?premiumAnimation?.toJson(),
    'mask_position': ?maskPosition?.toJson(),
    'custom_emoji_id': ?customEmojiId,
    'needs_repainting': ?needsRepainting,
    'file_size': ?fileSize,
  };
}

/// This object represents a sticker set.
final class StickerSet {
  /// A StickerSet of its fields.
  const StickerSet({
    required this.name,
    required this.title,
    required this.stickerType,
    required this.stickers,
    this.thumbnail,
  });

  /// Reads a StickerSet from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory StickerSet.fromJson(Map<String, Object?> json) => StickerSet(
    name: json['name']! as String,
    title: json['title']! as String,
    stickerType: json['sticker_type']! as String,
    stickers: [
      for (final e in json['stickers']! as List<Object?>)
        Sticker.fromJson(e! as Map<String, Object?>),
    ],
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
  );

  /// Sticker set name
  final String name;

  /// Sticker set title
  final String title;

  /// Type of stickers in the set, currently one of “regular”, “mask”,
  /// “custom_emoji”
  final String stickerType;

  /// List of all set stickers
  final List<Sticker> stickers;

  /// Optional. Sticker set thumbnail in the .WEBP, .TGS, or .WEBM format
  final PhotoSize? thumbnail;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': title,
    'sticker_type': stickerType,
    'stickers': [for (final e in stickers) e.toJson()],
    'thumbnail': ?thumbnail?.toJson(),
  };
}

/// This object describes the position on faces where a mask should be placed by
/// default.
final class MaskPosition {
  /// A MaskPosition of its fields.
  const MaskPosition({
    required this.point,
    required this.xShift,
    required this.yShift,
    required this.scale,
  });

  /// Reads a MaskPosition from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MaskPosition.fromJson(Map<String, Object?> json) => MaskPosition(
    point: json['point']! as String,
    xShift: (json['x_shift']! as num).toDouble(),
    yShift: (json['y_shift']! as num).toDouble(),
    scale: (json['scale']! as num).toDouble(),
  );

  /// The part of the face relative to which the mask should be placed. One of
  /// “forehead”, “eyes”, “mouth”, or “chin”.
  final String point;

  /// Shift by X-axis measured in widths of the mask scaled to the face size,
  /// from left to right. For example, choosing -1.0 will place the mask just to
  /// the left of the default mask position.
  final double xShift;

  /// Shift by Y-axis measured in heights of the mask scaled to the face size,
  /// from top to bottom. For example, 1.0 will place the mask just below the
  /// default mask position.
  final double yShift;

  /// Mask scaling coefficient. For example, 2.0 means double size.
  final double scale;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'point': point,
    'x_shift': xShift,
    'y_shift': yShift,
    'scale': scale,
  };
}

/// This object describes a sticker to be added to a sticker set.
final class InputSticker {
  /// An InputSticker of its fields.
  const InputSticker({
    required this.sticker,
    required this.format,
    required this.emojiList,
    this.maskPosition,
    this.keywords,
  });

  /// Reads an InputSticker from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputSticker.fromJson(Map<String, Object?> json) => InputSticker(
    sticker: InputFile.id(json['sticker']! as String),
    format: json['format']! as String,
    emojiList: [
      for (final e in json['emoji_list']! as List<Object?>) e! as String,
    ],
    maskPosition: json['mask_position'] == null
        ? null
        : MaskPosition.fromJson(json['mask_position']! as Map<String, Object?>),
    keywords: json['keywords'] == null
        ? null
        : [for (final e in json['keywords']! as List<Object?>) e! as String],
  );

  /// The added sticker. Pass a file_id as a String to send a file that already
  /// exists on the Telegram servers, pass an HTTP URL as a String for Telegram
  /// to get a file from the Internet, or pass
  /// “attach://&lt;file_attach_name&gt;” to upload a new file using
  /// multipart/form-data under &lt;file_attach_name&gt; name. Animated and
  /// video stickers can't be uploaded via HTTP URL. More information on Sending
  /// Files »
  final InputFile sticker;

  /// Format of the added sticker, must be one of “static” for a .WEBP or .PNG
  /// image, “animated” for a .TGS animation, “video” for a .WEBM video
  final String format;

  /// List of 1-20 emoji associated with the sticker
  final List<String> emojiList;

  /// Optional. Position where the mask should be placed on faces. For “mask”
  /// stickers only.
  final MaskPosition? maskPosition;

  /// Optional. List of 0-20 search keywords for the sticker with a total length
  /// of up to 64 characters. For “regular” and “custom_emoji” stickers only.
  final List<String>? keywords;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'sticker': sticker,
    'format': format,
    'emoji_list': emojiList,
    'mask_position': ?maskPosition?.toJson(),
    'keywords': ?keywords,
  };
}
