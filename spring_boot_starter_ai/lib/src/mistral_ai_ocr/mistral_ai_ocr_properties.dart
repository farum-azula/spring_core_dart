import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_ocr/mistral_ai_ocr_options.dart';

/// The `spring.ai.mistralai.ocr.*` properties: the connection of the OCR
/// API (the chat model's `spring.ai.mistralai.base-url` and `api-key`
/// when not set) and the options of its requests, which `toOptions()`
/// gives.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       ocr: mistral
///     mistralai:
///       api-key: ${MISTRAL_API_KEY}
///       ocr:
///         include-image-base64: true
///         image-limit: 5
/// ```
///
/// Spring AI (Java): `MistralAiOcrProperties` (`spring.ai.mistralai.ocr.*`,
/// without the `.options` segment of 1.x; its `toOptions()` leaves out
/// `id`, `pages`, `image-limit` and `image-min-size`, here they are in).
@ConfigurationProperties('spring.ai.mistralai.ocr')
class MistralAiOcrProperties {
  /// Where the API is: the path `/v1/ocr` is added to it. Default:
  /// `spring.ai.mistralai.base-url`, else `https://api.mistral.ai`.
  String? baseUrl;

  /// The API key, sent as `Authorization: Bearer`. Default:
  /// `spring.ai.mistralai.api-key`, else none.
  String? apiKey;

  /// The model. Default: `mistral-ocr-latest`, Spring AI's and Mistral
  /// AI's OCR model.
  String model = MistralAiOcrOptions.defaultModel;

  /// An id of the requests, of the application's choice. Default: none.
  String? id;

  /// The pages read, counted from 0. Default: none (all of them).
  List<int>? pages;

  /// Whether the answers hold the images found, in base64. Default: none
  /// (Mistral AI's: no).
  bool? includeImageBase64;

  /// The most images taken out of a document. Default: none.
  int? imageLimit;

  /// The least height and width, in pixels, of an image taken out.
  /// Default: none.
  int? imageMinSize;

  /// The options of the OCR requests of these properties.
  MistralAiOcrOptions toOptions() => MistralAiOcrOptions(
    model: model,
    id: id,
    pages: pages,
    includeImageBase64: includeImageBase64,
    imageLimit: imageLimit,
    imageMinSize: imageMinSize,
  );
}
