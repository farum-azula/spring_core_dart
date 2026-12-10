import 'package:spring_boot_starter_web/src/ip_range.dart';

/// The bytes of [entry], an address as a socket or a header gives it:
/// without its port or brackets (`203.0.113.5:443`, `[2001:db8::1]:443`),
/// an IPv4 address mapped into IPv6 (`::ffff:a.b.c.d`) as that IPv4
/// address; `null` when it is no address.
List<int>? clientAddressBytes(String entry) {
  var text = entry.trim();
  if (text.startsWith('[')) {
    final end = text.indexOf(']');
    text = end < 0 ? text : text.substring(1, end);
  } else if (text.indexOf(':') case final i
      when i > 0 && text.lastIndexOf(':') == i) {
    text = text.substring(0, i);
  }
  final bytes = parseIpAddress(text);
  if (bytes != null &&
      bytes.length == 16 &&
      bytes.sublist(0, 10).every((b) => b == 0) &&
      bytes[10] == 0xff &&
      bytes[11] == 0xff) {
    return bytes.sublist(12);
  }
  return bytes;
}

/// [bytes] in one spelling, so `2001:DB8::1` and `2001:db8:0:0:0:0:0:1`
/// are one text: an IPv4 address as `a.b.c.d`, an IPv6 address as its
/// eight groups in lowercase hexadecimal with the bits past
/// [ipv6PrefixLength] zeroed (128 keeps them all).
String clientAddressText(List<int> bytes, {int ipv6PrefixLength = 128}) {
  if (bytes.length == 4) {
    return bytes.join('.');
  }
  final network = [
    for (var i = 0; i < 16; i++)
      switch (ipv6PrefixLength - i * 8) {
        >= 8 => bytes[i],
        <= 0 => 0,
        final bits => bytes[i] & (0xff << (8 - bits)) & 0xff,
      },
  ];
  return [
    for (var i = 0; i < 16; i += 2)
      ((network[i] << 8) | network[i + 1]).toRadixString(16),
  ].join(':');
}

/// Who [value], an address a `ClientAddressResolver` gave, is counted as:
/// the address in one spelling ([clientAddressText]), an IPv6 address by
/// its first [ipv6PrefixLength] bits; a value that is no address as it
/// is.
String countedClientAddress(String value, int ipv6PrefixLength) {
  final bytes = clientAddressBytes(value);
  return bytes == null
      ? value
      : clientAddressText(bytes, ipv6PrefixLength: ipv6PrefixLength);
}
