// SimpleVectorStore saved and loaded: Spring AI's JSON (the documents by
// id, each with its id, text, metadata and embedding), written as
// Jackson's pretty printer writes it, read from a file Spring AI saved.
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

/// Vectors of the first letters, so the closest text is predictable.
final class _Letters extends BatchingEmbeddingModel {
  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts) Float32List.fromList(_vectorOf(text)),
  ];

  static List<double> _vectorOf(String text) => switch (text[0]) {
    'D' => [1, 0.1, 0.5],
    'E' => [0.1, 1, 0.5],
    _ => [0.1, 0.1, 0.5],
  };
}

// A file written by Spring AI 2.1 (Jackson 3 sorts the keys; Java writes
// a float's shortest text, and an older file names the text `content`).
const _springFile = '''
{
  "dune" : {
    "embedding" : [ 1.0, 0.1, 0.5 ],
    "id" : "dune",
    "metadata" : {
      "year" : 1965,
      "tags" : [ "sand", "spice" ]
    },
    "text" : "Dune"
  },
  "emma" : {
    "content" : "Emma",
    "embedding" : [ 0.1, 1.0, 5.0E-1 ],
    "id" : "emma",
    "metadata" : { }
  }
}''';

void main() {
  test("the JSON: Spring AI's shape, indented as Jackson does", () async {
    final store = SimpleVectorStore(_Letters());
    await store.add([
      Document(
        'Dune',
        id: 'dune',
        metadata: {
          'year': 1965,
          'tags': ['sand'],
        },
      ),
      Document('Emma', id: 'emma'),
    ]);
    expect(
      store.contentAsJson(),
      '''
{
  "dune" : {
    "id" : "dune",
    "text" : "Dune",
    "metadata" : {
      "year" : 1965,
      "tags" : [ "sand" ]
    },
    "embedding" : [ 1.0, 0.1, 0.5 ]
  },
  "emma" : {
    "id" : "emma",
    "text" : "Emma",
    "metadata" : { },
    "embedding" : [ 0.1, 1.0, 0.5 ]
  }
}'''
          .trim(),
    );
  });

  test('a file Spring AI saved loads, and is searched', () async {
    final store = SimpleVectorStore(_Letters())..loadJson(_springFile);
    expect(store.length, 2);
    final found = await store.similaritySearch(
      const SearchRequest(query: 'Dune?', topK: 1),
    );
    expect(found.single.id, 'dune');
    expect(found.single.text, 'Dune');
    expect(found.single.metadata['year'], 1965);
    expect(found.single.metadata['tags'], ['sand', 'spice']);
    final emma = await store.similaritySearchByVector(
      Float32List.fromList([0.1, 1, 0.5]),
      const SearchRequest(topK: 1),
    );
    expect(emma.single.text, 'Emma');
    expect(emma.single.score, closeTo(1, 1e-6));
  });

  test('saved to a file and loaded again, the same documents', () async {
    final directory = await Directory.systemTemp.createTemp('vector_store');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/store.json';
    final store = SimpleVectorStore(_Letters());
    await store.add([
      Document('Dune', id: 'dune', metadata: {'year': 1965}),
    ]);
    await store.save(FileSystemResource(path));
    expect(File(path).readAsStringSync(), store.contentAsJson());
    await store.add([Document('Emma', id: 'emma')]);
    await store.save(FileSystemResource(path));

    final loaded = SimpleVectorStore(_Letters());
    await loaded.load(FileSystemResource(path));
    expect(loaded.length, 2);
    expect(loaded.contentAsJson(), store.contentAsJson());
  });

  test('float32 values keep their bits through the text', () {
    final values = Float32List.fromList([1 / 3, 1e-7, -2.5, 123456.789, 0]);
    final store = SimpleVectorStore(_Letters())
      ..loadJson(
        '{"x": {"id": "x", "text": "x", "embedding": [${values.join(', ')}]}}',
      );
    final again = SimpleVectorStore(_Letters())
      ..loadJson(store.contentAsJson());
    expect(
      again.contentAsJson(),
      contains('"embedding" : [ 0.33333334, 1e-7, -2.5, 123456.79, 0.0 ]'),
    );
  });

  test('JSON of another shape is refused; the documents stay', () async {
    final store = SimpleVectorStore(_Letters());
    await store.add([Document('Dune', id: 'dune')]);
    for (final json in [
      '[]',
      '{"a": 1}',
      '{"a": {"id": "a", "embedding": [1.0]}}',
      '{"a": {"id": "a", "text": "A", "embedding": []}}',
      '{"a": {"id": "a", "text": "A", "embedding": ["x"]}}',
      '{"a": {"id": " ", "text": "A", "embedding": [1.0]}}',
    ]) {
      expect(() => store.loadJson(json), throwsFormatException, reason: json);
    }
    expect(store.length, 1);
    store.loadJson('{"b": {"text": "B", "embedding": [1.0, 2.0, 3.0]}}');
    expect(store.contentAsJson(), contains('"id" : "b"'));
  });
}
