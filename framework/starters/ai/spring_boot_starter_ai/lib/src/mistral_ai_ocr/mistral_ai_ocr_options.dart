/// The options of an OCR request: the model, an id, the pages read, and
/// the images taken out of the document.
///
/// ```dart
/// MistralOcrRequest firstTwoPages(String pdfUrl) => MistralOcrRequest.of(
///   MistralOcrDocument.documentUrl(pdfUrl),
///   const MistralAiOcrOptions(pages: [0, 1], includeImageBase64: true),
/// );
/// ```
///
/// Spring AI (Java): `MistralAiOcrOptions`.
class MistralAiOcrOptions {
  /// Options with these values; `null` leaves a value to Mistral AI.
  const MistralAiOcrOptions({
    this.model = defaultModel,
    this.id,
    this.pages,
    this.includeImageBase64,
    this.imageLimit,
    this.imageMinSize,
  });

  /// Mistral AI's latest OCR model, Spring AI's default.
  ///
  /// Spring AI (Java): `MistralOcrApi.OCRModel.MISTRAL_OCR_LATEST`.
  static const defaultModel = 'mistral-ocr-latest';

  /// The model. Default: [defaultModel].
  ///
  /// Spring AI (Java): `getModel()`.
  final String model;

  /// An id of the request, of the caller's choice.
  ///
  /// Spring AI (Java): `getId()`.
  final String? id;

  /// The pages read, counted from 0; all of them when `null`.
  ///
  /// Spring AI (Java): `getPages()`.
  final List<int>? pages;

  /// Whether the answer holds the images found, in base64.
  ///
  /// Spring AI (Java): `getIncludeImageBase64()`.
  final bool? includeImageBase64;

  /// The most images taken out of the document.
  ///
  /// Spring AI (Java): `getImageLimit()`.
  final int? imageLimit;

  /// The least height and width, in pixels, of an image taken out.
  ///
  /// Spring AI (Java): `getImageMinSize()`.
  final int? imageMinSize;
}
