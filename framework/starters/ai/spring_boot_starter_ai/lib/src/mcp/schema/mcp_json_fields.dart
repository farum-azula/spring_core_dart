import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';

/// The fields of an MCP message read with their types checked: a field of
/// another type than the schema's fails with an [McpError]
/// ([McpError.invalidParams]) naming it, instead of a `TypeError` that
/// would escape the code reading the message. A field that is absent
/// (or `null`) is `null`, or an empty list.
abstract final class McpJsonFields {
  /// The string [key] of [json], or `null`.
  static String? string(Map<String, Object?> json, String key) =>
      _field<String>(json, key, 'a string');

  /// The string [key] of [json], which must be there.
  static String requiredString(Map<String, Object?> json, String key) =>
      string(json, key) ??
      (throw McpError(McpError.invalidParams, 'Missing $key'));

  /// The boolean [key] of [json], or `null`.
  static bool? boolean(Map<String, Object?> json, String key) =>
      _field<bool>(json, key, 'a boolean');

  /// The number [key] of [json], or `null`.
  static num? number(Map<String, Object?> json, String key) =>
      _field<num>(json, key, 'a number');

  /// The object [key] of [json], or `null`.
  static Map<String, Object?>? object(Map<String, Object?> json, String key) =>
      _field<Map<String, Object?>>(json, key, 'an object');

  /// The list [key] of [json], or `null`.
  static List<Object?>? list(Map<String, Object?> json, String key) =>
      _field<List<Object?>>(json, key, 'a list');

  /// The objects of the list [key] of [json]; none when it is absent.
  static List<Map<String, Object?>> objects(
    Map<String, Object?> json,
    String key,
  ) => [
    for (final item in list(json, key) ?? const <Object?>[])
      if (item case final Map<String, Object?> object)
        object
      else
        throw _malformed(key, 'a list of objects'),
  ];

  /// The strings of the list [key] of [json]; none when it is absent.
  static List<String> strings(Map<String, Object?> json, String key) => [
    for (final item in list(json, key) ?? const <Object?>[])
      if (item case final String text)
        text
      else
        throw _malformed(key, 'a list of strings'),
  ];

  static T? _field<T extends Object>(
    Map<String, Object?> json,
    String key,
    String kind,
  ) => switch (json[key]) {
    null => null,
    final T value => value,
    _ => throw _malformed(key, kind),
  };

  static McpError _malformed(String key, String kind) =>
      McpError(McpError.invalidParams, 'The field $key is not $kind');
}
