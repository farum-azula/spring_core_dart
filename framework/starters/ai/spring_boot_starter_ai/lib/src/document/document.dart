import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/document/document_id_generator.dart';

/// A piece of content to search or to give a model: text (or a file), its
/// metadata (where it is from, a page, a tag) and, once found, its score.
///
/// ```dart
/// final page = Document('Dune is a novel by Frank Herbert.',
///     metadata: {'source': 'catalog', 'year': 1965});
/// ```
///
/// How it is written as one text with its metadata (for a model, for
/// embeddings) is its [contentFormatter]'s: [formattedContent].
///
/// Spring AI (Java): `Document` (`getId()`, `getText()`, `getMedia()`,
/// `getMetadata()`, `getScore()`, `getFormattedContent(MetadataMode)`,
/// `getContentFormatter()`, the builder's `idGenerator`).
final class Document {
  /// The document of [text], with [id] (when not given, made of its text
  /// and [metadata] by [idGenerator]: a random UUID by default), the
  /// [score] a search gave it and its [contentFormatter].
  Document(
    this.text, {
    String? id,
    Map<String, Object?> metadata = const {},
    this.media,
    this.score,
    this.contentFormatter = defaultContentFormatter,
    DocumentIdGenerator idGenerator = const RandomDocumentIdGenerator(),
  }) : id = id ?? idGenerator.generateId([text, metadata]),
       metadata = Map.unmodifiable(metadata);

  /// The formatter of a document unless another is given.
  static const ContentFormatter defaultContentFormatter =
      DefaultContentFormatter();

  /// Its id, unique in a store.
  final String id;

  /// Its text; empty for a document of only [media].
  final String text;

  /// A file instead of text, or `null`.
  final Media? media;

  /// Where it is from and what it is about, filterable in a search.
  final Map<String, Object?> metadata;

  /// How similar it is to a search's query (higher is more), or `null`
  /// before a search.
  final double? score;

  /// What writes it as one text with its metadata.
  final ContentFormatter contentFormatter;

  /// Its text with the metadata of [mode], by its [contentFormatter].
  String formattedContent([MetadataMode mode = MetadataMode.all]) =>
      contentFormatter.format(this, mode);

  /// Its text with the metadata of [mode], by [formatter].
  String formattedContentWith(ContentFormatter formatter, MetadataMode mode) =>
      formatter.format(this, mode);

  /// This document with [score], [text], [metadata] or
  /// [contentFormatter] instead.
  Document copyWith({
    double? score,
    String? text,
    Map<String, Object?>? metadata,
    ContentFormatter? contentFormatter,
  }) => Document(
    text ?? this.text,
    id: id,
    metadata: metadata ?? this.metadata,
    media: media,
    score: score ?? this.score,
    contentFormatter: contentFormatter ?? this.contentFormatter,
  );

  @override
  String toString() => 'Document($id: $text)';
}

/// The keys of the metadata stores write in a document they found.
///
/// Spring AI (Java): `DocumentMetadata`.
abstract final class DocumentMetadata {
  /// How far the document is from the query (lower is closer): the
  /// store's own distance, or 1 - the score.
  static const distance = 'distance';

  /// Where the content of a document of no text of its own is (a URL, a
  /// path, a key): a pointer the application writes and resolves itself.
  /// Such a document is upserted with its vector, there being no text to
  /// embed.
  static const contentRef = 'content_ref';
}
