import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Resource;
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/etl/etl.dart';

/// One document of a resource's whole text, its metadata the
/// [customMetadata] with `charset` and `source` (the file name, else the
/// URI, else the description).
///
/// ```dart
/// Future<List<Document>> readNovel(Resource novel) =>
///     TextReader(novel, customMetadata: {'shelf': 'novels'}).read();
/// ```
///
/// Spring AI (Java): `TextReader` (`charset`, `customMetadata`,
/// `CHARSET_METADATA`, `SOURCE_METADATA`).
final class TextReader implements DocumentReader {
  /// The reader of [resource], decoded with [encoding].
  const TextReader(
    this.resource, {
    this.encoding = utf8,
    this.customMetadata = const {},
  });

  /// The metadata key of the encoding's name.
  static const charsetMetadata = 'charset';

  /// The metadata key of where the text is from.
  static const sourceMetadata = 'source';

  /// The text's resource.
  final Resource resource;

  /// How its bytes are decoded.
  final Encoding encoding;

  /// The document's own metadata.
  final Map<String, Object?> customMetadata;

  @override
  Future<List<Document>> read() async => [
    Document(
      await resource.readAsString(encoding: encoding),
      metadata: {
        ...customMetadata,
        charsetMetadata: encoding.name,
        sourceMetadata: sourceOf(resource),
      },
    ),
  ];

  /// What a document of [resource] says it is from: its file name, else
  /// its URI, else its description.
  static String sourceOf(Resource resource) => switch (resource) {
    Resource(filename: final String name) when name.isNotEmpty => name,
    Resource(:final Uri uri) => '$uri',
    _ => resource.description,
  };
}

/// The metadata of a document of one JSON object.
///
/// Spring AI (Java): `JsonMetadataGenerator`.
abstract interface class JsonMetadataGenerator {
  /// The metadata of [item].
  Map<String, Object?> generate(Map<String, Object?> item);
}

/// No metadata.
///
/// Spring AI (Java): `EmptyJsonMetadataGenerator`.
final class EmptyJsonMetadataGenerator implements JsonMetadataGenerator {
  /// The generator.
  const EmptyJsonMetadataGenerator();

  @override
  Map<String, Object?> generate(Map<String, Object?> item) => const {};
}

/// Documents of a JSON resource: one per object of an array, or of the
/// object itself; its text a `key: value` line for each of
/// [jsonKeysToUse] it has, or the whole object as JSON when it has none;
/// its metadata the [metadataGenerator]'s.
///
/// For a resource of `{"shelf": {"books": [{"title": "Dune", "summary":
/// "A desert planet."}]}}`, one document of `title: Dune` and
/// `summary: A desert planet.`:
///
/// ```dart
/// Future<List<Document>> readBooks(Resource catalog) => JsonReader(
///   catalog,
///   jsonKeysToUse: ['title', 'summary'],
/// ).readAt('/shelf/books');
/// ```
///
/// Spring AI (Java): `JsonReader` (`jsonKeysToUse`,
/// `JsonMetadataGenerator`, `get(pointer)`). The text of an object
/// without those keys is its JSON, where Spring writes Java's map text.
final class JsonReader implements DocumentReader {
  /// The reader of [resource].
  const JsonReader(
    this.resource, {
    this.jsonKeysToUse = const [],
    this.metadataGenerator = const EmptyJsonMetadataGenerator(),
  });

  /// The JSON's resource.
  final Resource resource;

  /// The keys whose values make each document's text, in order.
  final List<String> jsonKeysToUse;

  /// What makes each document's metadata.
  final JsonMetadataGenerator metadataGenerator;

  @override
  Future<List<Document>> read() async => _documents(await _root());

  /// The documents of the JSON at [pointer] (RFC 6901, such as
  /// `/shelf/books`). Throws [ArgumentError] when nothing is there.
  Future<List<Document>> readAt(String pointer) async {
    var node = await _root();
    if (pointer.isNotEmpty && !pointer.startsWith('/')) {
      throw ArgumentError.value(pointer, 'pointer', 'Invalid JSON Pointer');
    }
    for (final part in pointer.split('/').skip(1)) {
      final key = part.replaceAll('~1', '/').replaceAll('~0', '~');
      node = switch (node) {
        final Map<String, Object?> map when map.containsKey(key) => map[key],
        final List<Object?> list
            when RegExp(r'^(0|[1-9]\d*)$').hasMatch(key) &&
                int.parse(key) < list.length =>
          list[int.parse(key)],
        _ => throw ArgumentError.value(
          pointer,
          'pointer',
          'Invalid JSON Pointer',
        ),
      };
    }
    return _documents(node);
  }

  Future<Object?> _root() async => jsonDecode(await resource.readAsString());

  List<Document> _documents(Object? node) => [
    for (final item in node is List ? node : [node]) _document(item),
  ];

  Document _document(Object? item) {
    if (item is! Map<String, Object?>) {
      throw FormatException('A JSON document is an object', '$item');
    }
    final text = StringBuffer();
    for (final key in jsonKeysToUse) {
      if (item.containsKey(key)) {
        final value = item[key];
        text.writeln('$key: ${value is String ? value : jsonEncode(value)}');
      }
    }
    return Document(
      text.isEmpty ? jsonEncode(item) : '$text',
      metadata: metadataGenerator.generate(item),
    );
  }
}
