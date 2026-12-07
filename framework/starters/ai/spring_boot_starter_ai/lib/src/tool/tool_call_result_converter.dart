import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;

/// Turns what a tool returned into the text sent back to the model.
///
/// Spring AI (Java): `ToolCallResultConverter`
/// (`convert(Object result, Type returnType)`).
abstract interface class ToolCallResultConverter {
  /// [result] as text, written with [mapper] where it writes JSON;
  /// [returnsVoid] for a tool that returns nothing (`void`).
  String convert(Object? result, ObjectMapper mapper, {bool returnsVoid});
}

/// The default: the result as JSON through the application's
/// `ObjectMapper` (`null` as `null`); a tool that returns nothing
/// (`void`) as `"Done"`.
///
/// Spring AI (Java): `DefaultToolCallResultConverter`.
final class DefaultToolCallResultConverter implements ToolCallResultConverter {
  /// The converter.
  const DefaultToolCallResultConverter();

  @override
  String convert(
    Object? result,
    ObjectMapper mapper, {
    bool returnsVoid = false,
  }) => mapper.writeValueAsString(returnsVoid ? 'Done' : result);
}

/// Whether [type] is no value: `void`, `Future<void>` or
/// `FutureOr<void>`.
bool isVoidType(Type? type) =>
    type == _typeOf<void>() ||
    type == _typeOf<Future<void>>() ||
    type == _typeOf<FutureOr<void>>();

Type _typeOf<T>() => T;
