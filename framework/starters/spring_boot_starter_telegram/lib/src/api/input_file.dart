import 'dart:typed_data';

/// A file sent with a call: one Telegram has ([InputFile.id]), one it
/// downloads ([InputFile.url]), or one uploaded with the call
/// ([InputFile.bytes], as `multipart/form-data` with `attach://`).
///
/// ```dart
/// SendPhoto(chatId: chat.id, photo: InputFile.bytes(png, 'cover.png'));
/// SendPhoto(chatId: chat.id, photo: InputFile.id(photo.fileId));
/// ```
sealed class InputFile {
  const InputFile();

  /// A file Telegram has, by its `file_id`.
  const factory InputFile.id(String fileId) = InputFileId;

  /// A file Telegram downloads from [url] (HTTP or HTTPS).
  const factory InputFile.url(Uri url) = InputFileUrl;

  /// A file uploaded with the call: its [data] and the [filename] Telegram
  /// shows.
  const factory InputFile.bytes(Uint8List data, String filename) =
      InputFileBytes;
}

/// A file Telegram has, by its `file_id`.
final class InputFileId extends InputFile {
  /// The file [fileId].
  const InputFileId(this.fileId);

  /// The `file_id`.
  final String fileId;
}

/// A file Telegram downloads.
final class InputFileUrl extends InputFile {
  /// The file at [url].
  const InputFileUrl(this.url);

  /// Where Telegram downloads it.
  final Uri url;
}

/// A file uploaded with the call.
final class InputFileBytes extends InputFile {
  /// [data], named [filename].
  const InputFileBytes(this.data, this.filename);

  /// The file's contents.
  final Uint8List data;

  /// The name Telegram shows.
  final String filename;
}
