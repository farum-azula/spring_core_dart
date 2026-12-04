import 'dart:convert';

/// The values of the headers of the 2026-07-28 revision that repeat what
/// the body says (`Mcp-Name`, `Mcp-Param-<name>`): printable ASCII
/// without a space at either end as it is, any other text (or text that
/// reads as an encoded value) as `=?base64?<UTF-8 in base64>?=`, a number
/// or a boolean as JSON writes it.
///
/// MCP: the header encoding of Streamable HTTP (2026-07-28). Spring AI
/// (Java): the MCP Java SDK's `McpHeaderEncoder` and `McpHeaderDecoder`.
abstract final class McpHeaderValues {
  static final _encoded = RegExp(r'^=\?base64\?(.*)\?=$');
  static final _plain = RegExp(r'^[\x21-\x7e]([\x20-\x7e]*[\x21-\x7e])?$');

  /// The header of [value], a string, a number or a boolean.
  static String encode(Object value) {
    final text = switch (value) {
      final double number when number == number.truncateToDouble() =>
        '${number.toInt()}',
      final String text => text,
      _ => '$value',
    };
    if (_plain.hasMatch(text) && !_encoded.hasMatch(text)) {
      return text;
    }
    return '=?base64?${base64.encode(utf8.encode(text))}?=';
  }

  /// The value [header] stands for, or `null` when its base64 is broken.
  static String? decode(String header) {
    final match = _encoded.firstMatch(header.trim());
    if (match == null) {
      return header.trim();
    }
    try {
      return utf8.decode(base64.decode(match[1]!));
    } on FormatException {
      return null;
    }
  }

  /// [value] as its header would stand for it, to compare an argument
  /// with its header.
  static String text(Object value) => switch (value) {
    final double number when number == number.truncateToDouble() =>
      '${number.toInt()}',
    _ => '$value',
  };
}
