import 'package:spring_boot_starter_ai/src/document/document.dart';

/// Reads documents from a source: a text, a JSON, a Markdown file, a PDF
/// (an application's own reader over a PDF package), a web page.
///
/// Spring AI (Java): `DocumentReader` (a `Supplier<List<Document>>`,
/// `read()`).
abstract interface class DocumentReader {
  /// The documents of the source.
  Future<List<Document>> read();
}

/// Changes documents: splits them, formats them, adds metadata.
///
/// Spring AI (Java): `DocumentTransformer` (a `Function`, `transform`).
abstract interface class DocumentTransformer {
  /// [documents] changed.
  Future<List<Document>> transform(List<Document> documents);
}

/// Stores documents: a vector store, a file.
///
/// Spring AI (Java): `DocumentWriter` (a `Consumer`, `write`).
abstract interface class DocumentWriter {
  /// Stores [documents].
  Future<void> write(List<Document> documents);
}
