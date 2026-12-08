import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/etl/document_file.dart';
import 'package:spring_boot_starter_ai/src/etl/etl.dart';

/// Writes documents into a text file, one after another: each its
/// formatted content with the metadata of [metadataMode] (none by
/// default), after a `### Doc: <index>, pages:[<first>,<last>]` line with
/// [withDocumentMarkers]. Only where there are files (not on the web: an
/// [UnsupportedError] there).
///
/// ```dart
/// Future<void> dumpPages(DocumentReader reader) async {
///   final pages = await reader.read();
///   await FileDocumentWriter(
///     'pages.txt',
///     withDocumentMarkers: true,
///   ).write(pages);
/// }
/// ```
///
/// Spring AI (Java): `FileDocumentWriter` (`METADATA_START_PAGE_NUMBER`,
/// `METADATA_END_PAGE_NUMBER`, `withDocumentMarkers`, `metadataMode`,
/// `append`; a marker line starts with `\n` here, with the system's line
/// separator there).
final class FileDocumentWriter implements DocumentWriter {
  /// The writer of the file [fileName] (not blank: an [ArgumentError]),
  /// replacing it unless [append].
  FileDocumentWriter(
    this.fileName, {
    this.withDocumentMarkers = false,
    this.metadataMode = MetadataMode.none,
    this.append = false,
  }) {
    if (fileName.trim().isEmpty) {
      throw ArgumentError.value(
        fileName,
        'fileName',
        'File name must have a text.',
      );
    }
  }

  /// The metadata key of a document's first page.
  static const metadataStartPageNumber = 'page_number';

  /// The metadata key of a document's last page.
  static const metadataEndPageNumber = 'end_page_number';

  /// The file written.
  final String fileName;

  /// Whether each document follows a line naming it and its pages.
  final bool withDocumentMarkers;

  /// The metadata written with each document's text.
  final MetadataMode metadataMode;

  /// Whether the documents are added at the end of the file instead of
  /// replacing it.
  final bool append;

  @override
  Future<void> write(List<Document> documents) {
    final text = StringBuffer();
    for (final (index, document) in documents.indexed) {
      if (withDocumentMarkers) {
        text.write(
          '\n### Doc: $index, pages:['
          '${document.metadata[metadataStartPageNumber]},'
          '${document.metadata[metadataEndPageNumber]}]\n',
        );
      }
      text.write(document.formattedContent(metadataMode));
    }
    return writeDocumentFile(fileName, '$text', append: append);
  }
}
