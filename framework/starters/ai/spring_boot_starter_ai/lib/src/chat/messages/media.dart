import 'dart:typed_data';

import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show MediaType;

/// A file sent to a model inside a message: an image, a PDF, audio.
///
/// It is the bytes themselves ([bytes]) or the address of the file
/// ([uri]), which only some providers fetch themselves.
///
/// ```dart
/// Future<String?> describeCover(ChatClient chat, List<int> cover) => chat
///     .prompt()
///     .user('What is on this cover?', media: [Media.png(cover)])
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `Media`, with a `MimeType` and a `Resource` or a URI.
final class Media {
  /// [bytes] of the media type [mimeType] (`image/png`), named [name],
  /// with the provider's [id].
  Media.bytes(this.mimeType, List<int> bytes, {this.name, this.id})
    : bytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      uri = null;

  /// The file at [uri], of the media type [mimeType], named [name], with
  /// the provider's [id].
  const Media.uri(this.mimeType, Uri this.uri, {this.name, this.id})
    : bytes = null;

  /// A PNG image.
  Media.png(List<int> bytes, {String? name})
    : this.bytes(MediaType.imagePng, bytes, name: name);

  /// A JPEG image.
  Media.jpeg(List<int> bytes, {String? name})
    : this.bytes(MediaType.imageJpeg, bytes, name: name);

  /// A PDF document.
  Media.pdf(List<int> bytes, {String? name})
    : this.bytes(MediaType.applicationPdf, bytes, name: name);

  /// The media type, such as `image/png`.
  final String mimeType;

  /// The content, or `null` for a file at [uri].
  final Uint8List? bytes;

  /// The address of the file, or `null` when [bytes] are given.
  final Uri? uri;

  /// A name for the file, such as `cover.png`; `null` for none.
  final String? name;

  /// The provider's id of media the model made (the id of OpenAI's audio
  /// answer); `null` for none.
  final String? id;

  /// Whether it is an image (`image/*`).
  bool get isImage => mimeType.startsWith('image/');

  @override
  String toString() => 'Media($mimeType, ${bytes?.length ?? uri})';
}
