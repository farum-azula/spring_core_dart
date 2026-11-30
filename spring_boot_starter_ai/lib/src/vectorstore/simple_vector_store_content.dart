import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store.dart';

/// The JSON of a `SimpleVectorStore`'s documents, as Spring AI's
/// `SimpleVectorStore.save` writes it: an object of the documents by id,
/// each with its `id`, `text`, `metadata` and `embedding`, indented as
/// Jackson's default pretty printer indents (an array on one line).
///
/// Spring AI (Java): `SimpleVectorStoreContent` and `getVectorDbAsJson()`.
abstract final class SimpleVectorStoreContent {
  /// The JSON of [documents].
  static String encode(Iterable<EmbeddedDocument> documents) {
    final out = StringBuffer();
    _write(out, {
      for (final embedded in documents)
        embedded.document.id: {
          'id': embedded.document.id,
          'text': embedded.document.text,
          'metadata': embedded.document.metadata,
          'embedding': _Floats(embedded.vector),
        },
    }, '');
    return '$out';
  }

  /// The documents of [json], by the JSON's keys: each entry's `text`
  /// (or `content`, Spring AI's older name), `metadata` (none when
  /// absent) and `embedding`; its id the entry's `id`, else its key. An
  /// entry without its text or its embedding, an empty embedding, or JSON
  /// of another shape is a [FormatException].
  static List<EmbeddedDocument> decode(String json) {
    final root = jsonDecode(json);
    if (root is! Map) {
      throw FormatException('A vector store file is a JSON object', json);
    }
    return [
      for (final MapEntry(:key, :value) in root.entries)
        _document('$key', value),
    ];
  }

  static EmbeddedDocument _document(String key, Object? entry) {
    if (entry is! Map) {
      throw FormatException('The document "$key" is not a JSON object');
    }
    final id = switch (entry['id']) {
      null => key,
      final String id when id.trim().isNotEmpty => id,
      final other => throw FormatException(
        'The document "$key" has an id that is not a text: $other',
      ),
    };
    final text = switch (entry['text'] ?? entry['content']) {
      final String text => text,
      _ => throw FormatException('The document "$key" has no text'),
    };
    final metadata = switch (entry['metadata']) {
      null => const <String, Object?>{},
      final Map<Object?, Object?> map => {
        for (final MapEntry(:key, :value) in map.entries) '$key': value,
      },
      _ => throw FormatException(
        'The document "$key" has metadata that is not an object',
      ),
    };
    final values = switch (entry['embedding']) {
      final List<Object?> values when values.isNotEmpty => values,
      _ => throw FormatException(
        'The document "$key" has no embedding vector',
      ),
    };
    final embedding = Float32List(values.length);
    for (final (i, value) in values.indexed) {
      if (value is! num) {
        throw FormatException(
          'The document "$key" has an embedding value that is not a number: '
          '$value',
        );
      }
      embedding[i] = value.toDouble();
    }
    return EmbeddedDocument(
      Document(text, id: id, metadata: metadata),
      embedding,
    );
  }

  // Jackson's DefaultPrettyPrinter: `"name" : value`, objects one field a
  // line indented by two spaces, arrays on one line (`[ 1.0, 2.0 ]`).
  static void _write(StringBuffer out, Object? value, String indent) {
    switch (value) {
      case final Map<Object?, Object?> map when map.isEmpty:
        out.write('{ }');
      case final Map<Object?, Object?> map:
        final inner = '$indent  ';
        out.write('{\n');
        var first = true;
        for (final MapEntry(:key, :value) in map.entries) {
          if (!first) {
            out.write(',\n');
          }
          first = false;
          out
            ..write(inner)
            ..write(jsonEncode('$key'))
            ..write(' : ');
          _write(out, value, inner);
        }
        out
          ..write('\n')
          ..write(indent)
          ..write('}');
      case _Floats(:final values) when values.isEmpty:
        out.write('[ ]');
      case _Floats(:final values):
        out.write('[ ');
        for (var i = 0; i < values.length; i++) {
          if (i > 0) {
            out.write(', ');
          }
          out.write(_float(values[i]));
        }
        out.write(' ]');
      case final List<Object?> list when list.isEmpty:
        out.write('[ ]');
      case final List<Object?> list:
        out.write('[ ');
        for (var i = 0; i < list.length; i++) {
          if (i > 0) {
            out.write(', ');
          }
          _write(out, list[i], indent);
        }
        out.write(' ]');
      case null || String() || num() || bool():
        out.write(jsonEncode(value));
      default:
        out.write(jsonEncode('$value'));
    }
  }

  static final _roundTrip = Float32List(1);

  // The shortest text of [value] that reads back as the same 32-bit
  // float, as Java's `Float.toString` writes it (with `.0` for a whole
  // number).
  static String _float(double value) {
    var low = 1;
    var high = 9;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      _roundTrip[0] = double.parse(value.toStringAsPrecision(middle));
      if (_roundTrip[0] == value) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return double.parse(value.toStringAsPrecision(low)).toString();
  }
}

/// The floats of an embedding, written as numbers on one line.
final class _Floats {
  const _Floats(this.values);

  final Float32List values;
}
