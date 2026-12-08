import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;
import 'package:spring_boot_starter_ai/src/model/random_uuid.dart';

/// Makes the id of a new document from its contents (its text and its
/// metadata).
///
/// ```dart
/// final page = Document(
///   'Dune',
///   idGenerator: const Sha256DocumentIdGenerator(),
/// );
/// ```
///
/// Spring AI (Java): `org.springframework.ai.document.id.IdGenerator`
/// (a name the core's `IdGenerator`, Spring Framework's, has here).
abstract interface class DocumentIdGenerator {
  /// An id for [contents].
  String generateId(List<Object?> contents);
}

/// A random UUID for every document: two of the same text are two
/// documents. The default.
///
/// Spring AI (Java): `RandomIdGenerator`.
final class RandomDocumentIdGenerator implements DocumentIdGenerator {
  /// The generator.
  const RandomDocumentIdGenerator();

  @override
  String generateId(List<Object?> contents) => randomUuid();
}

/// The same id for the same contents, a UUID made of their SHA-256: a
/// document added again replaces itself.
///
/// The contents are written as JSON, a map's keys in order (a value that
/// is not JSON as its `toString()`).
///
/// Spring AI (Java): `JdkSha256HexIdGenerator` (whose ids differ: it
/// hashes the contents as Java serialises them, then makes a UUID of the
/// hash's text).
final class Sha256DocumentIdGenerator implements DocumentIdGenerator {
  /// The generator.
  const Sha256DocumentIdGenerator();

  @override
  String generateId(List<Object?> contents) {
    final bytes = Sha256.digest(utf8.encode(jsonEncode(_canonical(contents))));
    final uuid = bytes.sublist(0, 16);
    uuid[6] = (uuid[6] & 0x0F) | 0x80;
    uuid[8] = (uuid[8] & 0x3F) | 0x80;
    return uuidText(uuid);
  }

  static Object? _canonical(Object? value) {
    switch (value) {
      case null || String() || num() || bool():
        return value;
      case final Map<Object?, Object?> map:
        final entries = {
          for (final MapEntry(:key, :value) in map.entries) '$key': value,
        };
        return {
          for (final key in entries.keys.toList()..sort())
            key: _canonical(entries[key]),
        };
      case final Iterable<Object?> list:
        return [for (final item in list) _canonical(item)];
      case _:
        return value.toString();
    }
  }
}
