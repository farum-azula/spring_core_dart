import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_ocr/mistral_ai_ocr_options.dart';

/// A request of `POST /v1/ocr`: the [document] to read, with the model
/// and what of it to read.
///
/// Spring AI (Java): `MistralOcrApi.OCRRequest`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class MistralOcrRequest {
  /// The request of [document] for [model].
  const MistralOcrRequest({
    required this.model,
    required this.document,
    this.id,
    this.pages,
    this.includeImageBase64,
    this.imageLimit,
    this.imageMinSize,
  });

  /// The request of [document] with the values of [options] (Mistral AI's
  /// latest OCR model unless they name another). Not in Spring AI, where
  /// the request is built from the options' getters.
  factory MistralOcrRequest.of(
    MistralOcrDocument document, [
    MistralAiOcrOptions options = const MistralAiOcrOptions(),
  ]) => MistralOcrRequest(
    model: options.model,
    document: document,
    id: options.id,
    pages: options.pages,
    includeImageBase64: options.includeImageBase64,
    imageLimit: options.imageLimit,
    imageMinSize: options.imageMinSize,
  );

  /// The model, such as `mistral-ocr-latest`.
  final String model;

  /// An id of the request, of the caller's choice.
  final String? id;

  /// The document or the image.
  final MistralOcrDocument document;

  /// The pages read, counted from 0; all of them when `null`.
  final List<int>? pages;

  /// Whether the answer holds the images found, in base64.
  final bool? includeImageBase64;

  /// The most images taken out of the document.
  final int? imageLimit;

  /// The least height and width, in pixels, of an image taken out.
  final int? imageMinSize;
}

/// The document of an OCR request: a document at an address
/// (`document_url`, a PDF, a slide deck, ...) or an image at an address
/// (`image_url`); an address may be a `data:` URL holding the bytes.
///
/// Spring AI (Java): `MistralOcrApi.OCRRequest.Document`
/// (`DocumentURLChunk`, `ImageURLChunk`).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class MistralOcrDocument {
  /// The document of [type] with these values.
  const MistralOcrDocument({
    required this.type,
    this.documentUrl,
    this.documentName,
    this.imageUrl,
    this.imageName,
  });

  /// The document at [url], named [name].
  ///
  /// Spring AI (Java): `MistralOcrApi.OCRRequest.DocumentURLChunk`.
  const MistralOcrDocument.documentUrl(String url, {String? name})
    : type = 'document_url',
      documentUrl = url,
      documentName = name,
      imageUrl = null,
      imageName = null;

  /// The image at [url], named [name].
  ///
  /// Spring AI (Java): `MistralOcrApi.OCRRequest.ImageURLChunk`.
  const MistralOcrDocument.imageUrl(String url, {String? name})
    : type = 'image_url',
      imageUrl = url,
      imageName = name,
      documentUrl = null,
      documentName = null;

  /// `document_url` or `image_url`.
  final String type;

  /// The document's address.
  final String? documentUrl;

  /// The document's name.
  final String? documentName;

  /// The image's address.
  final String? imageUrl;

  /// The image's name.
  final String? imageName;
}

/// The answer of `POST /v1/ocr`: the text of each page read, and what the
/// reading used.
///
/// Spring AI (Java): `MistralOcrApi.OCRResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralOcrResponse {
  /// The answer of [pages].
  const MistralOcrResponse({
    this.pages = const [],
    this.model,
    this.usageInfo,
  });

  /// The pages read, in order.
  final List<MistralOcrPage> pages;

  /// The model that read them.
  final String? model;

  /// What the reading used.
  final MistralOcrUsageInfo? usageInfo;
}

/// One page read: its text as Markdown, the images found in it and the
/// size of its picture.
///
/// Spring AI (Java): `MistralOcrApi.OCRPage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralOcrPage {
  /// The page [index].
  const MistralOcrPage({
    this.index,
    this.markdown = '',
    this.images = const [],
    this.dimensions,
  });

  /// The page's position in the document, from 0.
  final int? index;

  /// The page's text, as Markdown; an image found is a link to its id.
  final String markdown;

  /// The images found in the page.
  final List<MistralOcrImage> images;

  /// The size of the page's picture.
  final MistralOcrPageDimensions? dimensions;
}

/// An image found in a page: its id, where it is, and its bytes in base64
/// when the request asked for them.
///
/// Spring AI (Java): `MistralOcrApi.ExtractedImage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralOcrImage {
  /// The image [id].
  const MistralOcrImage({
    this.id,
    this.topLeftX,
    this.topLeftY,
    this.bottomRightX,
    this.bottomRightY,
    this.imageBase64,
  });

  /// The image's id in the page, which the Markdown links to.
  final String? id;

  /// The left edge, in pixels of the page's picture.
  final int? topLeftX;

  /// The top edge.
  final int? topLeftY;

  /// The right edge.
  final int? bottomRightX;

  /// The bottom edge.
  final int? bottomRightY;

  /// The image as a `data:` URL in base64, with `include_image_base64`.
  final String? imageBase64;
}

/// The size of a page's picture.
///
/// Spring AI (Java): `MistralOcrApi.OCRPageDimensions`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralOcrPageDimensions {
  /// The size [width] by [height] at [dpi].
  const MistralOcrPageDimensions({this.dpi, this.height, this.width});

  /// The dots per inch of the picture.
  final int? dpi;

  /// The height, in pixels.
  final int? height;

  /// The width, in pixels.
  final int? width;
}

/// What a reading used: the pages and the size of the document.
///
/// Spring AI (Java): `MistralOcrApi.OCRUsageInfo`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralOcrUsageInfo {
  /// The usage of [pagesProcessed].
  const MistralOcrUsageInfo({this.pagesProcessed, this.docSizeBytes});

  /// The pages read (what is billed).
  final int? pagesProcessed;

  /// The size of the document, in bytes.
  final int? docSizeBytes;
}
