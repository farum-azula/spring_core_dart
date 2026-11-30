import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';

/// One instruction of an image prompt, with its [weight] when the model
/// takes weights.
///
/// Spring AI (Java): `ImageMessage`.
final class ImageMessage {
  /// The message of [text].
  ImageMessage(
    this.text, {
    this.weight,
    List<Media> media = const [],
    Map<String, Object?> metadata = const {},
  }) : media = List.unmodifiable(media),
       metadata = Map.unmodifiable(metadata);

  /// What to draw.
  final String text;

  /// How much it counts, or `null`.
  final double? weight;

  /// Images to start from or to edit.
  final List<Media> media;

  /// Values about it.
  final Map<String, Object?> metadata;
}

/// The options of an image call; a provider's add their own.
///
/// Spring AI (Java): `ImageOptions` (`n`, `model`, `width`, `height`,
/// `responseFormat`, `style`).
class ImageOptions {
  /// The options; `null` leaves a value to the model.
  const ImageOptions({
    this.n,
    this.model,
    this.width,
    this.height,
    this.responseFormat,
    this.style,
  });

  /// How many images.
  final int? n;

  /// The model.
  final String? model;

  /// The width in pixels.
  final int? width;

  /// The height in pixels.
  final int? height;

  /// `url` or `b64_json`.
  final String? responseFormat;

  /// The style, such as `vivid`.
  final String? style;

  /// These options with every value [over] sets.
  ImageOptions mergedWith(ImageOptions? over) => over == null
      ? this
      : ImageOptions(
          n: over.n ?? n,
          model: over.model ?? model,
          width: over.width ?? width,
          height: over.height ?? height,
          responseFormat: over.responseFormat ?? responseFormat,
          style: over.style ?? style,
        );
}

/// What an image model is asked.
///
/// Spring AI (Java): `ImagePrompt`.
final class ImagePrompt {
  /// The prompt of [messages].
  ImagePrompt(List<ImageMessage> messages, {this.options})
    : messages = List.unmodifiable(messages);

  /// The prompt of one instruction.
  ImagePrompt.text(String instructions, {ImageOptions? options})
    : this([ImageMessage(instructions)], options: options);

  /// The instructions.
  final List<ImageMessage> messages;

  /// The options, or `null`.
  final ImageOptions? options;
}

/// An image a model made: where it is ([url]) or its bytes ([b64Json]).
///
/// Spring AI (Java): `Image` (`url`, `b64Json`).
final class Image {
  /// The image.
  const Image({this.url, this.b64Json});

  /// Where it is, or `null`.
  final String? url;

  /// Its bytes in base64, or `null`.
  final String? b64Json;
}

/// One image of a response, with what the provider says of it.
///
/// Spring AI (Java): `ImageGeneration`.
final class ImageGeneration {
  /// The generation of [output].
  const ImageGeneration(this.output, {this.metadata = const {}});

  /// The image.
  final Image output;

  /// The provider's values (a revised prompt).
  final Map<String, Object?> metadata;
}

/// An image model's answer.
///
/// Spring AI (Java): `ImageResponse` (`ImageResponseMetadata`: `created`,
/// `usage`, and the provider's values of the map it is).
final class ImageResponse {
  /// The response of [results].
  ImageResponse(
    List<ImageGeneration> results, {
    DateTime? created,
    this.usage = Usage.empty,
    Map<String, Object?> metadata = const {},
  }) : results = List.unmodifiable(results),
       created = created ?? DateTime.now().toUtc(),
       metadata = Map.unmodifiable(metadata);

  /// The images.
  final List<ImageGeneration> results;

  /// When it was made.
  final DateTime created;

  /// The tokens used.
  final Usage usage;

  /// The provider's values about the whole answer, such as the model that
  /// made it or the text it gave with the images.
  ///
  /// Spring AI (Java): the entries of `ImageResponseMetadata`.
  final Map<String, Object?> metadata;

  /// The first image, or `null`.
  ImageGeneration? get result => results.firstOrNull;
}

/// Makes images from text.
///
/// Spring AI (Java): `ImageModel`.
abstract interface class ImageModel {
  /// The images of [prompt].
  Future<ImageResponse> call(ImagePrompt prompt);
}
