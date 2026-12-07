import 'dart:convert';

import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';

/// The kind of a document a citation document is.
///
/// Spring AI (Java): `AnthropicCitationDocument.DocumentType`.
enum AnthropicCitationDocumentType {
  /// Plain text, cited by characters.
  plainText,

  /// A PDF, cited by pages.
  pdf,

  /// Text blocks of the application's, cited by blocks.
  customContent,
}

/// A document the model reads and cites: sent before the first user
/// message of every request, with citations enabled ([citationsEnabled])
/// or not. The citations of the answer come back in the response metadata
/// `citations` (a list of [AnthropicCitation]) and `citationCount`.
///
/// The documents of one request all enable citations or all do not.
///
/// ```dart
/// final options = AnthropicChatOptions(
///   citationDocuments: [
///     AnthropicCitationDocument.plainText(
///       'The grass is green. The sky is blue.',
///       title: 'Colors',
///       citationsEnabled: true,
///     ),
///   ],
/// );
/// ```
///
/// Spring AI (Java): `AnthropicCitationDocument`.
final class AnthropicCitationDocument {
  const AnthropicCitationDocument._(
    this.type,
    this._source, {
    this.title,
    this.context,
    this.citationsEnabled = false,
  });

  /// A plain [text] document, cited by its characters.
  ///
  /// Spring AI (Java): `AnthropicCitationDocument.Builder.plainText`.
  factory AnthropicCitationDocument.plainText(
    String text, {
    String? title,
    String? context,
    bool citationsEnabled = false,
  }) {
    if (text.trim().isEmpty) {
      throw ArgumentError.value(text, 'text', 'cannot be empty');
    }
    return AnthropicCitationDocument._(
      AnthropicCitationDocumentType.plainText,
      text,
      title: title,
      context: context,
      citationsEnabled: citationsEnabled,
    );
  }

  /// A PDF document of [bytes], cited by its pages.
  ///
  /// Spring AI (Java): `AnthropicCitationDocument.Builder.pdf`.
  factory AnthropicCitationDocument.pdf(
    List<int> bytes, {
    String? title,
    String? context,
    bool citationsEnabled = false,
  }) {
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'cannot be empty');
    }
    return AnthropicCitationDocument._(
      AnthropicCitationDocumentType.pdf,
      List<int>.unmodifiable(bytes),
      title: title,
      context: context,
      citationsEnabled: citationsEnabled,
    );
  }

  /// A document of the application's text [blocks], cited by blocks.
  ///
  /// Spring AI (Java): `AnthropicCitationDocument.Builder.customContent`.
  factory AnthropicCitationDocument.customContent(
    List<String> blocks, {
    String? title,
    String? context,
    bool citationsEnabled = false,
  }) {
    if (blocks.isEmpty) {
      throw ArgumentError.value(blocks, 'blocks', 'cannot be empty');
    }
    return AnthropicCitationDocument._(
      AnthropicCitationDocumentType.customContent,
      List<String>.unmodifiable(blocks),
      title: title,
      context: context,
      citationsEnabled: citationsEnabled,
    );
  }

  /// The kind of document.
  final AnthropicCitationDocumentType type;

  // The text, the PDF's bytes or the text blocks, by [type].
  final Object _source;

  /// The title, which a citation names.
  final String? title;

  /// About the document, for the model, never cited.
  final String? context;

  /// Whether the model cites the document.
  final bool citationsEnabled;

  /// The `document` block of the request.
  ///
  /// Spring AI (Java): `AnthropicCitationDocument.toDocumentBlockParam`.
  AnthropicContentBlock toContentBlock({AnthropicCacheControl? cacheControl}) =>
      AnthropicContentBlock(
        type: 'document',
        source: switch (type) {
          AnthropicCitationDocumentType.plainText => AnthropicSource(
            type: 'text',
            mediaType: 'text/plain',
            data: _source as String,
          ),
          AnthropicCitationDocumentType.pdf => AnthropicSource(
            type: 'base64',
            mediaType: 'application/pdf',
            data: base64Encode(_source as List<int>),
          ),
          AnthropicCitationDocumentType.customContent => AnthropicSource(
            type: 'content',
            content: [
              for (final text in _source as List<String>)
                AnthropicContentBlock(type: 'text', text: text),
            ],
          ),
        },
        title: title,
        context: context,
        citations: {'enabled': citationsEnabled},
        cacheControl: cacheControl,
      );

  @override
  String toString() =>
      'AnthropicCitationDocument(${type.name}'
      '${title == null ? '' : ', title: $title'}'
      '${citationsEnabled ? ', citations' : ''})';
}

/// Where a citation is: in a document's characters, its pages, its
/// blocks, or a web search result.
///
/// Spring AI (Java): `Citation.LocationType`.
enum AnthropicCitationLocationType {
  /// Characters of a plain text document (`char_location`).
  charLocation,

  /// Pages of a PDF (`page_location`).
  pageLocation,

  /// Blocks of a custom content document (`content_block_location`).
  contentBlockLocation,

  /// A web search result (`web_search_result_location`).
  webSearchResultLocation,
}

/// A citation of the answer: the [citedText], the document it is from
/// ([documentIndex], [documentTitle]) and where in it, by [type]: the
/// characters (start inclusive, end exclusive), the pages or the blocks
/// (1-based pages and 0-based blocks, the end exclusive), or the URL of a
/// web search result.
///
/// Spring AI (Java): `Citation`.
final class AnthropicCitation {
  const AnthropicCitation._(
    this.type,
    this.citedText, {
    this.documentIndex = 0,
    this.documentTitle,
    this.startCharIndex,
    this.endCharIndex,
    this.startPageNumber,
    this.endPageNumber,
    this.startBlockIndex,
    this.endBlockIndex,
    this.url,
  });

  /// A citation of the characters [startCharIndex] to [endCharIndex].
  ///
  /// Spring AI (Java): `Citation.ofCharLocation`.
  const AnthropicCitation.charLocation(
    String citedText, {
    required int documentIndex,
    required int startCharIndex,
    required int endCharIndex,
    String? documentTitle,
  }) : this._(
         AnthropicCitationLocationType.charLocation,
         citedText,
         documentIndex: documentIndex,
         documentTitle: documentTitle,
         startCharIndex: startCharIndex,
         endCharIndex: endCharIndex,
       );

  /// A citation of the pages [startPageNumber] to [endPageNumber].
  ///
  /// Spring AI (Java): `Citation.ofPageLocation`.
  const AnthropicCitation.pageLocation(
    String citedText, {
    required int documentIndex,
    required int startPageNumber,
    required int endPageNumber,
    String? documentTitle,
  }) : this._(
         AnthropicCitationLocationType.pageLocation,
         citedText,
         documentIndex: documentIndex,
         documentTitle: documentTitle,
         startPageNumber: startPageNumber,
         endPageNumber: endPageNumber,
       );

  /// A citation of the blocks [startBlockIndex] to [endBlockIndex].
  ///
  /// Spring AI (Java): `Citation.ofContentBlockLocation`.
  const AnthropicCitation.contentBlockLocation(
    String citedText, {
    required int documentIndex,
    required int startBlockIndex,
    required int endBlockIndex,
    String? documentTitle,
  }) : this._(
         AnthropicCitationLocationType.contentBlockLocation,
         citedText,
         documentIndex: documentIndex,
         documentTitle: documentTitle,
         startBlockIndex: startBlockIndex,
         endBlockIndex: endBlockIndex,
       );

  /// A citation of the web search result at [url], titled [documentTitle].
  ///
  /// Spring AI (Java): `Citation.ofWebSearchResultLocation`.
  const AnthropicCitation.webSearchResultLocation(
    String citedText, {
    required String url,
    String? documentTitle,
  }) : this._(
         AnthropicCitationLocationType.webSearchResultLocation,
         citedText,
         documentTitle: documentTitle,
         url: url,
       );

  /// The citation of a text block's [json], or `null` for a kind of
  /// location this version does not read.
  ///
  /// Spring AI (Java): `AnthropicChatModel.convertTextCitation`.
  static AnthropicCitation? fromJson(Map<String, Object?> json) {
    final text = json['cited_text'] as String? ?? '';
    final index = (json['document_index'] as num?)?.toInt() ?? 0;
    final title = json['document_title'] as String?;
    int at(String key) => (json[key] as num?)?.toInt() ?? 0;
    return switch (json['type']) {
      'char_location' => AnthropicCitation.charLocation(
        text,
        documentIndex: index,
        documentTitle: title,
        startCharIndex: at('start_char_index'),
        endCharIndex: at('end_char_index'),
      ),
      'page_location' => AnthropicCitation.pageLocation(
        text,
        documentIndex: index,
        documentTitle: title,
        startPageNumber: at('start_page_number'),
        endPageNumber: at('end_page_number'),
      ),
      'content_block_location' => AnthropicCitation.contentBlockLocation(
        text,
        documentIndex: index,
        documentTitle: title,
        startBlockIndex: at('start_block_index'),
        endBlockIndex: at('end_block_index'),
      ),
      'web_search_result_location' => AnthropicCitation.webSearchResultLocation(
        text,
        url: json['url'] as String? ?? '',
        documentTitle: json['title'] as String?,
      ),
      _ => null,
    };
  }

  /// Where the citation is.
  final AnthropicCitationLocationType type;

  /// The text cited.
  final String citedText;

  /// The index of the document among the request's (`0` for a web
  /// search result).
  final int documentIndex;

  /// The document's title, or the web page's.
  final String? documentTitle;

  /// The first character cited, of a plain text document.
  final int? startCharIndex;

  /// The character after the last one cited.
  final int? endCharIndex;

  /// The first page cited, of a PDF (from 1).
  final int? startPageNumber;

  /// The page after the last one cited.
  final int? endPageNumber;

  /// The first block cited, of a custom content document (from 0).
  final int? startBlockIndex;

  /// The block after the last one cited.
  final int? endBlockIndex;

  /// The address of a web search result.
  final String? url;

  /// Where the citation is, for people: `Characters 0-20`, `Page 2`,
  /// `Pages 1-3`, `Block 0`, `Blocks 0-2`, or the URL.
  ///
  /// Spring AI (Java): `Citation.getLocationDescription`.
  String get locationDescription => switch (type) {
    AnthropicCitationLocationType.charLocation =>
      'Characters $startCharIndex-$endCharIndex',
    AnthropicCitationLocationType.pageLocation =>
      startPageNumber == endPageNumber! - 1
          ? 'Page $startPageNumber'
          : 'Pages $startPageNumber-${endPageNumber! - 1}',
    AnthropicCitationLocationType.contentBlockLocation =>
      startBlockIndex == endBlockIndex! - 1
          ? 'Block $startBlockIndex'
          : 'Blocks $startBlockIndex-${endBlockIndex! - 1}',
    AnthropicCitationLocationType.webSearchResultLocation => url!,
  };

  @override
  bool operator ==(Object other) =>
      other is AnthropicCitation &&
      other.type == type &&
      other.citedText == citedText &&
      other.documentIndex == documentIndex &&
      other.documentTitle == documentTitle &&
      other.startCharIndex == startCharIndex &&
      other.endCharIndex == endCharIndex &&
      other.startPageNumber == startPageNumber &&
      other.endPageNumber == endPageNumber &&
      other.startBlockIndex == startBlockIndex &&
      other.endBlockIndex == endBlockIndex &&
      other.url == url;

  @override
  int get hashCode => Object.hash(
    type,
    citedText,
    documentIndex,
    documentTitle,
    startCharIndex,
    endCharIndex,
    startPageNumber,
    endPageNumber,
    startBlockIndex,
    endBlockIndex,
    url,
  );

  @override
  String toString() {
    final cited = citedText.length > 50
        ? '${citedText.substring(0, 50)}...'
        : citedText;
    return 'AnthropicCitation(${type.name}, documentIndex: $documentIndex, '
        'documentTitle: $documentTitle, location: $locationDescription, '
        'citedText: $cited)';
  }
}
