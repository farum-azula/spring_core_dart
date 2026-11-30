// Documents in, as Spring AI 2.1 makes them: the readers (text, JSON,
// Markdown, Spring's own samples), the content formatter, the splitter by
// tokens, and the enrichers on a scripted model.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

/// One token a character: the counts are easy to check.
final class _Characters implements Tokenizer {
  const _Characters();

  @override
  List<int> encode(String text) => text.codeUnits;

  @override
  String decode(List<int> tokens) => String.fromCharCodes(tokens);
}

final class _Year implements JsonMetadataGenerator {
  const _Year();

  @override
  Map<String, Object?> generate(Map<String, Object?> item) => {
    'year': item['year'],
  };
}

ByteArrayResource _text(String text, [String? name]) =>
    ByteArrayResource.fromString(text, description: name);

/// Spring AI's `code.md`.
const _codeMarkdown = '''
This is a Java sample application:

```java
package com.example.demo;

@SpringBootApplication
public class DemoApplication {
    public static void main(String[] args) {
        SpringApplication.run(DemoApplication.class, args);
    }
}
```

Markdown also provides the possibility to `use inline code formatting throughout` the entire sentence.

---

Another possibility is to set block code without specific highlighting:

```
./mvnw spring-javaformat:apply
```
''';

/// Spring AI's `blockquote.md`, shortened.
const _quoteMarkdown = '''
Lorem ipsum dolor sit amet, consectetur
nisi. Phasellus tincidunt pulvinar augue.

> Proin vel laoreet leo, sed luctus augue.
> Maecenas eget sapien odio.
''';

void main() {
  group('readers', () {
    test('TextReader: the whole text, its charset and source', () async {
      final documents = await TextReader(
        _text('Call me Ishmael.', 'moby.txt'),
        customMetadata: {'shelf': 'classics'},
      ).read();
      expect(documents.single.text, 'Call me Ishmael.');
      expect(documents.single.metadata, {
        'shelf': 'classics',
        TextReader.charsetMetadata: 'utf-8',
        TextReader.sourceMetadata: 'moby.txt',
      });
    });

    test('JsonReader: chosen keys in order, else the object', () async {
      final json = _text('''
{"shelf": {"books": [
  {"title": "Dune", "year": 1965, "tags": ["sf"]},
  {"title": "Emma", "year": 1815}
]}}''');
      final titled = await JsonReader(
        json,
        jsonKeysToUse: ['year', 'title', 'tags'],
        metadataGenerator: const _Year(),
      ).readAt('/shelf/books');
      expect(titled.map((d) => d.text), [
        'year: 1965\ntitle: Dune\ntags: ["sf"]\n',
        'year: 1815\ntitle: Emma\n',
      ]);
      expect(titled.map((d) => d.metadata['year']), [1965, 1815]);
      final whole = await JsonReader(json).readAt('/shelf/books/1');
      expect(whole.single.text, '{"title":"Emma","year":1815}');
      expect(whole.single.metadata, isEmpty);
      expect(
        (await JsonReader(json).read()).single.text,
        startsWith('{"shelf"'),
      );
      for (final pointer in ['/shelf/none', '/shelf/books/2', 'shelf']) {
        await expectLater(
          JsonReader(json).readAt(pointer),
          throwsArgumentError,
          reason: pointer,
        );
      }
    });

    test('Markdown: code blocks are documents of their own', () async {
      final documents = await MarkdownDocumentReader(
        _text(_codeMarkdown),
        horizontalRuleCreateDocument: true,
      ).read();
      expect(documents, hasLength(5));
      expect(documents[0].text, 'This is a Java sample application:');
      expect(documents[0].metadata, isEmpty);
      expect(documents[1].metadata, {'category': 'code_block', 'lang': 'java'});
      expect(documents[1].text, startsWith('package com.example.demo;'));
      expect(
        documents[1].text,
        contains('SpringApplication.run(DemoApplication.class, args);'),
      );
      expect(documents[2].metadata, {'category': 'code_inline'});
      expect(
        documents[2].text,
        'Markdown also provides the possibility to use inline code '
        'formatting throughout the entire sentence.',
      );
      expect(
        documents[3].text,
        'Another possibility is to set block code without specific '
        'highlighting:',
      );
      expect(documents[4].metadata, {'category': 'code_block', 'lang': ''});
      expect(documents[4].text, './mvnw spring-javaformat:apply\n');
    });

    test('Markdown: code blocks included end the text before', () async {
      final documents = await MarkdownDocumentReader(
        _text(_codeMarkdown),
        horizontalRuleCreateDocument: true,
        includeCodeBlock: true,
      ).read();
      expect(documents, hasLength(3));
      expect(
        documents[0].text,
        startsWith('This is a Java sample application: package com.example'),
      );
      expect(documents[0].metadata, {'category': 'code_block', 'lang': 'java'});
      expect(documents[1].metadata, {'category': 'code_inline'});
      expect(
        documents[2].text,
        'Another possibility is to set block code without specific '
        'highlighting: ./mvnw spring-javaformat:apply\n',
      );
    });

    test('Markdown: quotes, apart or included', () async {
      const lorem =
          'Lorem ipsum dolor sit amet, consectetur nisi. '
          'Phasellus tincidunt pulvinar augue.';
      final apart = await MarkdownDocumentReader(_text(_quoteMarkdown)).read();
      expect(apart.map((d) => d.text), [
        lorem,
        'Proin vel laoreet leo, sed luctus augue. Maecenas eget sapien odio.',
      ]);
      expect(apart.map((d) => d.metadata), [
        isEmpty,
        {'category': 'blockquote'},
      ]);
      final included = await MarkdownDocumentReader(
        _text(_quoteMarkdown),
        includeBlockquote: true,
      ).read();
      expect(included.single.metadata, {'category': 'blockquote'});
      expect(included.single.text, contains('augue. Proin vel'));
    });

    test('Markdown: headings title the documents after them', () async {
      final documents = await MarkdownDocumentReader.all(
        [
          _text('# Dune\n\nSand and **spice**.\n\n- one\n- two'),
          _text('Moby-Dick\n=========\n\nThe [whale](https://x).'),
        ],
        additionalMetadata: {'shelf': 'novels'},
      ).read();
      expect(documents.map((d) => d.text), [
        'Sand and spice. one two',
        'The whale.',
      ]);
      expect(documents.map((d) => d.metadata), [
        {'category': 'header_1', 'title': 'Dune', 'shelf': 'novels'},
        {'category': 'header_1', 'title': 'Moby-Dick', 'shelf': 'novels'},
      ]);
    });
  });

  group('content', () {
    final document = Document(
      'Sand.',
      metadata: {'title': 'Dune', 'source': 'dune.md'},
    );

    test('the default formatter, by metadata mode', () {
      expect(
        document.formattedContent(),
        'title: Dune\nsource: dune.md\n\nSand.',
      );
      expect(document.formattedContent(MetadataMode.none), '\n\nSand.');
      const formatter = DefaultContentFormatter(
        excludedEmbedMetadataKeys: ['source'],
        excludedInferenceMetadataKeys: ['title'],
      );
      expect(
        document.formattedContentWith(formatter, MetadataMode.embed),
        'title: Dune\n\nSand.',
      );
      expect(
        document.formattedContentWith(formatter, MetadataMode.inference),
        'source: dune.md\n\nSand.',
      );
    });

    test('ContentFormatTransformer joins the excluded keys', () async {
      final once = await const ContentFormatTransformer(
        DefaultContentFormatter(excludedEmbedMetadataKeys: ['source']),
      ).transform([document]);
      final twice = await const ContentFormatTransformer(
        DefaultContentFormatter(excludedEmbedMetadataKeys: ['title']),
      ).transform(once);
      expect(twice.single.formattedContent(MetadataMode.embed), '\n\nSand.');
      expect(twice.single.text, 'Sand.');
    });
  });

  group('TokenTextSplitter', () {
    test('pieces cut after a sentence, with their metadata', () async {
      final dune = Document(
        'The spice must flow. Fear is the mind-killer. I must not fear.',
        metadata: {'book': 'Dune', 'none': null},
        score: 0.5,
      );
      final pieces = await const TokenTextSplitter(
        tokenizer: _Characters(),
        chunkSize: 30,
        minChunkSizeChars: 10,
        minChunkLengthToEmbed: 2,
      ).transform([dune]);
      expect(pieces.map((d) => d.text), [
        'The spice must flow.',
        'Fear is the mind-killer.',
        'I must not fear.',
      ]);
      expect(pieces.last.metadata, {
        'book': 'Dune',
        TextSplitter.parentDocumentId: dune.id,
        TextSplitter.chunkIndex: 2,
        TextSplitter.totalChunks: 3,
      });
      expect(pieces.every((d) => d.score == 0.5), isTrue);
    });

    test('overlap, the rest after the most pieces, short ones out', () {
      const splitter = TokenTextSplitter(
        tokenizer: _Characters(),
        chunkSize: 4,
        minChunkSizeChars: 100,
        minChunkLengthToEmbed: 1,
      );
      expect(
        const TokenTextSplitter(
          tokenizer: _Characters(),
          chunkSize: 4,
          chunkOverlap: 2,
          minChunkSizeChars: 100,
          minChunkLengthToEmbed: 0,
        ).splitText('abcdefghij'),
        ['abcd', 'cdef', 'efgh', 'ghij'],
      );
      expect(
        const TokenTextSplitter(
          tokenizer: _Characters(),
          chunkSize: 4,
          minChunkSizeChars: 100,
          maxNumChunks: 2,
        ).splitText('abcdefghijklmnop'),
        ['ijklmnop'],
      );
      expect(splitter.splitText('a'), isEmpty);
      expect(splitter.splitText('  \n '), isEmpty);
      expect(
        const TokenTextSplitter(
          tokenizer: _Characters(),
          keepSeparator: false,
        ).splitText('one\ntwo'),
        ['one two'],
      );
      expect(
        () => const TokenTextSplitter(
          tokenizer: _Characters(),
          chunkSize: 4,
          chunkOverlap: 4,
        ).splitText('abcdefgh'),
        throwsArgumentError,
      );
    });
  });

  group('enrichers', () {
    test('keywords, by Spring AI template', () async {
      final model = MockChatModel()..respond('sand, spice');
      final enriched = await KeywordMetadataEnricher(model, 2).transform([
        Document('Dune: sand and spice.', metadata: {'a': 1}),
      ]);
      expect(enriched.single.metadata, {
        'a': 1,
        KeywordMetadataEnricher.excerptKeywordsMetadataKey: 'sand, spice',
      });
      expect(
        model.lastPrompt.userMessage!.text,
        'Dune: sand and spice.. Give 2 unique keywords for this\n'
        'document. Format as comma separated. Keywords: ',
      );
      expect(() => KeywordMetadataEnricher(model, 0), throwsArgumentError);
    });

    test('summaries of the kinds asked for', () async {
      final model = MockChatModel()
        ..respond('first')
        ..respond('second')
        ..respond('third');
      final enriched =
          await SummaryMetadataEnricher(model, const [
            SummaryType.previous,
            SummaryType.current,
            SummaryType.next,
          ]).transform([
            Document('one', metadata: {'n': 1}),
            Document('two'),
            Document('three'),
          ]);
      expect(enriched[0].metadata, {
        'n': 1,
        'next_section_summary': 'second',
        'section_summary': 'first',
      });
      expect(enriched[1].metadata, {
        'prev_section_summary': 'first',
        'next_section_summary': 'third',
        'section_summary': 'second',
      });
      expect(
        model.prompts.first.userMessage!.text,
        'Here is the content of the section:\nn: 1\n\none\n\n'
        'Summarize the key topics and entities of the section.\n\nSummary:',
      );
      model
        ..reset()
        ..respond('only');
      final own = await SummaryMetadataEnricher(
        model,
        const [],
      ).transform([Document('one'), Document('two')]);
      expect(own.map((d) => d.metadata), [
        {'section_summary': 'only'},
        {'section_summary': 'only'},
      ]);
    });
  });
}
