import 'dart:math' as math;

/// Makes unique ids, as the text of a UUID (`8-4-4-4-12` hexadecimal
/// digits, lower case): random ones ([RandomIdGenerator]), or ones that
/// count up, for tests ([SimpleIdGenerator]).
///
/// An application gives one to what needs ids of its own, such as a
/// `BeforeConvertCallback` that sets the id of a new entity:
///
/// ```dart
/// @Configuration()
/// class Ids {
///   @Bean()
///   IdGenerator idGenerator() => RandomIdGenerator();
///
///   @Bean()
///   BeforeConvertCallback<Note> noteIds(IdGenerator ids) =>
///       BeforeConvertCallback((note) => note..id ??= ids.generateId());
/// }
/// ```
///
/// Spring (Java): `org.springframework.util.IdGenerator`, whose
/// `generateId()` returns a `java.util.UUID`. Dart has no UUID type, and a
/// database takes the text (a PostgreSQL `uuid` column too), so the id is
/// the text.
abstract interface class IdGenerator {
  /// A new id.
  String generateId();
}

/// Random version 4 UUIDs: 122 random bits from a secure random number
/// generator (`Random.secure()`), the version and variant bits set as RFC
/// 9562 says. Nothing in one tells when or where it was made.
///
/// Spring (Java): `JdkIdGenerator` (`UUID.randomUUID()`), named here after
/// what it does. Spring's `AlternativeJdkIdGenerator` (a faster random
/// generator seeded by `SecureRandom`, for a JVM whose `SecureRandom`
/// blocks) has no counterpart: `Random.secure()` does not block.
final class RandomIdGenerator implements IdGenerator {
  /// A generator drawing from [random], or from a secure random number
  /// generator made on first use. Give a seeded `Random` only in tests.
  RandomIdGenerator([math.Random? random]) : _given = random;

  final math.Random? _given;
  late final math.Random _random = _given ?? math.Random.secure();

  @override
  String generateId() {
    final bytes = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // Version 4.
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // The variant of RFC 9562.
    return _format(bytes);
  }
}

/// Ids that count up from 1: `00000000-0000-0000-0000-000000000001`,
/// `...0002`, and so on. Predictable, for tests; never for ids an
/// attacker could guess and use.
///
/// Spring (Java): `SimpleIdGenerator`.
final class SimpleIdGenerator implements IdGenerator {
  var _count = 0;

  @override
  String generateId() {
    _count++;
    // 2^48 ids fit the last group; the counter never gets near it.
    final bytes = List.filled(16, 0);
    var value = _count;
    for (var i = 15; i >= 10 && value > 0; i--) {
      bytes[i] = value % 256;
      value ~/= 256;
    }
    return _format(bytes);
  }
}

String _format(List<int> bytes) {
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10).join()}';
}
