import 'dart:math';

final _random = Random.secure();

/// A random UUID (version 4), as Java's `UUID.randomUUID()` writes it.
String randomUuid() {
  final bytes = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
  bytes[6] = (bytes[6] & 0x0F) | 0x40;
  bytes[8] = (bytes[8] & 0x3F) | 0x80;
  return uuidText(bytes);
}

/// The 16 [bytes] of a UUID as its text, `8-4-4-4-12` hexadecimal digits.
String uuidText(List<int> bytes) {
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10, 16).join()}';
}
