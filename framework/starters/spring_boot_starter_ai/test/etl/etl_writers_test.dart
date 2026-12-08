// The ETL types around the readers: ExtractedTextFormatter (Spring AI's
// cases), FileDocumentWriter, DocumentEmbeddingModel.
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

/// A multimodal model: a vector of each document's text length and its
/// file's size.
final class _Multimodal implements DocumentEmbeddingModel {
  @override
  Future<EmbeddingResponse> call(DocumentEmbeddingRequest request) async =>
      EmbeddingResponse([
        for (final (index, document) in request.inputs.indexed)
          Embedding(
            Float32List.fromList([
              document.text.length.toDouble(),
              (document.media?.bytes?.length ?? 0).toDouble(),
            ]),
            index: index,
          ),
      ], model: request.options?.model);

  @override
  Future<int> dimensions() async => 2;
}

void main() {
  group('ExtractedTextFormatter', () {
    // Spring AI's cases: the input, trimmed, aligned to the left.
    const cases = [
      ('a\n\n\nb', 'a\n\nb', 'a\nb'),
      ('a\n\nb', 'a\n\nb', 'a\nb'),
      ('a\nb', 'a\nb', 'a\nb'),
      ('a\n \n\nb', 'a\n\nb', 'a\nb'),
      ('\n\na', '\na', 'a'),
      ('a\n\n', 'a\n\n', 'a\n\n'),
      ('a\n\n\r\n\nb', 'a\n\nb', 'a\nb'),
      ('a\r\n\r\n\r\nb', 'a\r\n\r\nb', 'a\r\nb'),
      ('a\n\nb\n\nc', 'a\n\nb\n\nc', 'a\nb\nc'),
      ('', '', ''),
      ('a', 'a', 'a'),
      ('a\n', 'a\n', 'a\n'),
    ];

    test(
      "blank lines collapsed, or removed aligned left: Spring AI's cases",
      () {
        for (final (input, trimmed, aligned) in cases) {
          expect(
            ExtractedTextFormatter.trimAdjacentBlankLines(input),
            trimmed,
            reason: input,
          );
          expect(
            ExtractedTextFormatter.alignToLeft(input),
            aligned,
            reason: input,
          );
          expect(ExtractedTextFormatter.defaults.format(input), trimmed);
          expect(
            const ExtractedTextFormatter(leftAlignment: true).format(input),
            ExtractedTextFormatter.alignToLeft(
              ExtractedTextFormatter.trimAdjacentBlankLines(input),
            ),
          );
        }
      },
    );

    test('long runs of blank lines, in one scan', () {
      for (final count in [50000, 200000]) {
        final text = 'a\n${'\n' * count}b';
        expect(ExtractedTextFormatter.trimAdjacentBlankLines(text), 'a\n\nb');
        expect(ExtractedTextFormatter.alignToLeft(text), 'a\nb');
      }
    });

    test('aligned left: leading, trailing and repeated spaces', () {
      expect(
        ExtractedTextFormatter.alignToLeft('   Chapter   One  \n  text'),
        'Chapter One\ntext',
      );
    });

    test('the top and bottom lines, after the pages skipped', () {
      const page = 'Header\nBody one\nBody two\nPage 3';
      expect(
        ExtractedTextFormatter.deleteTopTextLines(page, 1, '\n'),
        '\nBody one\nBody two\nPage 3',
      );
      expect(
        ExtractedTextFormatter.deleteBottomTextLines(page, 1, '\n'),
        'Header\nBody one\nBody two',
      );
      expect(ExtractedTextFormatter.deleteTopTextLines('  ', 3, '\n'), '  ');
      expect(ExtractedTextFormatter.deleteBottomTextLines('x', 5, '\n'), 'x');
      const formatter = ExtractedTextFormatter(
        numberOfTopTextLinesToDelete: 1,
        numberOfBottomTextLinesToDelete: 1,
        numberOfTopPagesToSkipBeforeDelete: 1,
      );
      expect(formatter.format(page), page);
      expect(formatter.format(page, 1), '\nBody one\nBody two');
    });
  });

  group('FileDocumentWriter', () {
    late Directory directory;
    setUp(() async {
      directory = await Directory.systemTemp.createTemp('documents');
    });
    tearDown(() => directory.delete(recursive: true));

    test('the documents, with their markers and metadata', () async {
      final path = '${directory.path}/pages.txt';
      final pages = [
        Document(
          'First page',
          metadata: {
            FileDocumentWriter.metadataStartPageNumber: 1,
            FileDocumentWriter.metadataEndPageNumber: 1,
          },
        ),
        Document('Second page', metadata: {'source': 'book.pdf'}),
      ];
      await FileDocumentWriter(path, withDocumentMarkers: true).write(pages);
      // The formatted content of no metadata starts with the template's
      // empty line, as Spring AI writes it.
      expect(
        File(path).readAsStringSync(),
        '\n### Doc: 0, pages:[1,1]\n\n\nFirst page'
        '\n### Doc: 1, pages:[null,null]\n\n\nSecond page',
      );
      await FileDocumentWriter(path).write(pages);
      expect(File(path).readAsStringSync(), '\n\nFirst page\n\nSecond page');
      await FileDocumentWriter(
        path,
        metadataMode: MetadataMode.all,
        append: true,
      ).write([pages.last]);
      expect(
        File(path).readAsStringSync(),
        '\n\nFirst page\n\nSecond pagesource: book.pdf\n\nSecond page',
      );
    });

    test('a blank file name is refused', () {
      expect(() => FileDocumentWriter('  '), throwsArgumentError);
    });
  });

  test('DocumentEmbeddingModel: a vector per document, text or file', () async {
    final model = _Multimodal();
    final request = DocumentEmbeddingRequest(
      [
        Document('Dune'),
        Document('', media: Media.png([1, 2, 3])),
      ],
      options: const EmbeddingOptions(model: 'multimodal-1'),
    );
    final response = await model.call(request);
    expect(response.results.map((e) => e.output.toList()), [
      [4, 0],
      [0, 3],
    ]);
    expect(response.model, 'multimodal-1');
    expect(await model.dimensions(), 2);
    expect(() => request.inputs.add(Document('x')), throwsUnsupportedError);
  });
}
