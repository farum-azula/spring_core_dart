import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Resource;
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/etl/etl.dart';

/// Documents of Markdown resources, as Spring AI makes them.
///
/// A heading starts a document, titled by it (metadata `title` and
/// `category` `header_1` to `header_6`); a horizontal rule starts one
/// when [horizontalRuleCreateDocument]. A fenced code block is a document
/// of its own (`category` `code_block`, `lang`), or ends the text before
/// it when [includeCodeBlock]; a quote starts a document of its own
/// (`category` `blockquote`), or goes on in the text before it when
/// [includeBlockquote]. Inline code is kept (`category` `code_inline`);
/// emphasis and links are left as their text. Lines and paragraphs are
/// joined with a space. Every document has [additionalMetadata].
///
/// ```dart
/// Future<List<Document>> readGuide(Resource guide) => MarkdownDocumentReader(
///   guide,
///   horizontalRuleCreateDocument: true,
///   additionalMetadata: {'shelf': 'guides'},
/// ).read();
/// ```
///
/// Spring AI (Java): `MarkdownDocumentReader` with
/// `MarkdownDocumentReaderConfig` (`horizontalRuleCreateDocument`,
/// `includeCodeBlock`, `includeBlockquote`, `additionalMetadata`).
/// Spring glues paragraphs together without a space.
final class MarkdownDocumentReader implements DocumentReader {
  /// The reader of [resource].
  MarkdownDocumentReader(
    Resource resource, {
    bool horizontalRuleCreateDocument = false,
    bool includeCodeBlock = false,
    bool includeBlockquote = false,
    Map<String, Object?> additionalMetadata = const {},
  }) : this.all(
         [resource],
         horizontalRuleCreateDocument: horizontalRuleCreateDocument,
         includeCodeBlock: includeCodeBlock,
         includeBlockquote: includeBlockquote,
         additionalMetadata: additionalMetadata,
       );

  /// The reader of every one of [resources], in order.
  const MarkdownDocumentReader.all(
    this.resources, {
    this.horizontalRuleCreateDocument = false,
    this.includeCodeBlock = false,
    this.includeBlockquote = false,
    this.additionalMetadata = const {},
  });

  /// The Markdown resources.
  final List<Resource> resources;

  /// Whether a horizontal rule starts a new document.
  final bool horizontalRuleCreateDocument;

  /// Whether a code block ends the text before it instead of being a
  /// document of its own.
  final bool includeCodeBlock;

  /// Whether a quote goes on in the text before it instead of starting a
  /// document of its own.
  final bool includeBlockquote;

  /// The metadata of every document.
  final Map<String, Object?> additionalMetadata;

  static final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})\s*(.*)$');
  static final _heading = RegExp(r'^ {0,3}(#{1,6})(?:[ \t]+(.*?))?[ \t]*$');
  static final _closingHashes = RegExp(r'[ \t]+#+$');
  static final _setext = RegExp(r'^ {0,3}(=+|-+)[ \t]*$');
  static final _rule = RegExp(r'^ {0,3}([-*_])([ \t]*\1){2,}[ \t]*$');
  static final _quote = RegExp(r'^ {0,3}>[ ]?(.*)$');
  static final _listItem = RegExp(r'^ {0,3}([-*+]|\d{1,9}[.)])[ \t]+(.*)$');

  @override
  Future<List<Document>> read() async => [
    for (final resource in resources) ..._read(await resource.readAsString()),
  ];

  List<Document> _read(String markdown) {
    final out = _MarkdownDocuments(this);
    final lines = const LineSplitter().convert(markdown);
    List<String>? paragraph;

    void endParagraph() {
      if (paragraph case final lines?) {
        out.paragraph(lines.join(' '));
        paragraph = null;
      }
    }

    var i = 0;
    while (i < lines.length) {
      final line = lines[i++];
      if (line.trim().isEmpty) {
        endParagraph();
        continue;
      }
      if (_fence.firstMatch(line) case final fence?) {
        endParagraph();
        final marker = fence[1]!;
        final code = <String>[];
        while (i < lines.length &&
            !(lines[i].trimLeft().startsWith(marker) &&
                lines[i].trim().replaceAll(marker[0], '').isEmpty)) {
          code.add(lines[i++]);
        }
        i++;
        out.codeBlock(code.isEmpty ? '' : '${code.join('\n')}\n', fence[2]!);
        continue;
      }
      if (_heading.firstMatch(line) case final heading?) {
        endParagraph();
        out.heading(
          heading[1]!.length,
          (heading[2] ?? '').replaceFirst(_closingHashes, ''),
        );
        continue;
      }
      if (paragraph != null) {
        if (_setext.firstMatch(line) case final underline?) {
          out.heading(
            underline[1]!.startsWith('=') ? 1 : 2,
            paragraph!.join(' '),
          );
          paragraph = null;
          continue;
        }
      }
      if (_rule.hasMatch(line)) {
        endParagraph();
        out.rule();
        continue;
      }
      if (_quote.firstMatch(line) case final quote?) {
        endParagraph();
        final text = [quote[1]!.trim()];
        while (i < lines.length) {
          final next = _quote.firstMatch(lines[i]);
          if (next == null) {
            break;
          }
          text.add(next[1]!.trim());
          i++;
        }
        out.quote(text.where((t) => t.isNotEmpty).join(' '));
        continue;
      }
      if (_listItem.firstMatch(line) case final item?) {
        endParagraph();
        final text = [item[2]!.trim()];
        while (i < lines.length &&
            lines[i].trim().isNotEmpty &&
            lines[i].startsWith(RegExp(r'[ \t]')) &&
            !_listItem.hasMatch(lines[i])) {
          text.add(lines[i++].trim());
        }
        out.listItem(text.join(' '));
        continue;
      }
      (paragraph ??= []).add(line.trim());
    }
    endParagraph();
    return out.documents();
  }
}

/// The documents of one Markdown text, made as Spring AI's visitor makes
/// them: the text so far, the metadata of the document being made.
final class _MarkdownDocuments {
  _MarkdownDocuments(this.reader);

  final MarkdownDocumentReader reader;
  final _documents = <Document>[];
  final _parts = <String>[];
  var _metadata = <String, Object?>{};

  static final _code = RegExp('`([^`]+)`');
  static final _link = RegExp(r'!?\[([^\]]*)\]\([^)]*\)');
  static final _emphasis = RegExp(r'(\*\*|__|~~|\*|_)(?=\S)(.+?)(?<=\S)\1');

  void heading(int level, String text) {
    _flush();
    _metadata['category'] = 'header_$level';
    _metadata['title'] = _plain(text);
  }

  void rule() {
    if (reader.horizontalRuleCreateDocument) {
      _flush();
    }
  }

  void paragraph(String text) {
    _space();
    _inline(text);
  }

  void listItem(String text) {
    _space();
    _inline(text);
  }

  void quote(String text) {
    if (!reader.includeBlockquote) {
      _flush();
    }
    _space();
    _metadata['category'] = 'blockquote';
    _inline(text);
  }

  void codeBlock(String code, String info) {
    if (!reader.includeCodeBlock) {
      _flush();
    }
    _space();
    _parts.add(code);
    _metadata['category'] = 'code_block';
    _metadata['lang'] = info;
    _flush();
  }

  List<Document> documents() {
    _flush();
    return _documents;
  }

  void _inline(String text) {
    var start = 0;
    for (final code in _code.allMatches(text)) {
      _parts
        ..add(_plain(text.substring(start, code.start)))
        ..add(code[1]!);
      _metadata['category'] = 'code_inline';
      start = code.end;
    }
    _parts.add(_plain(text.substring(start)));
  }

  static String _plain(String text) {
    var plain = text.replaceAllMapped(_link, (m) => m[1]!);
    for (var before = ''; before != plain;) {
      before = plain;
      plain = plain.replaceAllMapped(_emphasis, (m) => m[2]!);
    }
    return plain;
  }

  void _space() {
    if (_parts.isNotEmpty) {
      _parts.add(' ');
    }
  }

  void _flush() {
    if (_parts.isNotEmpty) {
      _documents.add(
        Document(
          _parts.join(),
          metadata: {..._metadata, ...reader.additionalMetadata},
        ),
      );
      _parts.clear();
    }
    _metadata = {};
  }
}
