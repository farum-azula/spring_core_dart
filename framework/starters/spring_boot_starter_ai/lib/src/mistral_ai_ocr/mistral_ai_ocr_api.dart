import 'package:spring_boot_starter_ai/src/mistral_ai_ocr/mistral_ai_ocr_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's OCR API, an HTTP service client of the group
/// `mistral-ai-ocr`: the generator writes its calls. It reads a document
/// (a PDF, a slide deck, ...) or an image at an address and answers with
/// the text of each page as Markdown and the images found in it.
///
/// The bean `mistralOcrApi` (Spring AI's name); an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('mistralOcrApi')`) when the API changes.
///
/// ```dart
/// @Service()
/// class ScannedBooks {
///   ScannedBooks(this.ocr, this.properties);
///
///   final MistralOcrApi ocr;
///   final MistralAiOcrProperties properties;
///
///   /// The text of each page of the PDF at [url], as Markdown.
///   Future<List<String>> pages(String url) async {
///     final response = await ocr.ocr(
///       MistralOcrRequest.of(
///         MistralOcrDocument.documentUrl(url),
///         properties.toOptions(),
///       ),
///     );
///     return [
///       for (final page in response.body?.pages ?? const <MistralOcrPage>[])
///         page.markdown,
///     ];
///   }
/// }
/// ```
///
/// Spring AI (Java): `MistralOcrApi`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class MistralOcrApi {
  /// `POST /v1/ocr`: the text and the images of [request]'s document,
  /// with the answer's headers.
  ///
  /// Spring AI (Java): `MistralOcrApi.ocr(OCRRequest)`.
  @PostExchange('/v1/ocr')
  Future<ResponseEntity<MistralOcrResponse>> ocr(
    @RequestBody() MistralOcrRequest request,
  );
}
