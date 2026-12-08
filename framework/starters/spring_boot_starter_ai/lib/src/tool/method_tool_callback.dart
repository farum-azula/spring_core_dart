import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/tool/tool_call_result_converter.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// The tool of a `@Tool` method of a bean: the generator writes one per
/// method, with the method's [definition] (its schema from the parameters)
/// and [invoke], which reads each argument as its parameter's type with
/// the `ObjectMapper` and calls the method. No reflection.
///
/// Spring AI (Java): `MethodToolCallback`, which calls the method by
/// reflection.
final class MethodToolCallback implements ToolCallback {
  /// The tool [definition] whose calls run [invoke]; the result written by
  /// [resultConverter] with [mapper].
  MethodToolCallback({
    required this.definition,
    required this.invoke,
    required this.mapper,
    this.metadata = const ToolMetadata(),
    this.resultConverter = const DefaultToolCallResultConverter(),
    this.returnsVoid = false,
  });

  /// Whether the method returns nothing (`void`): its result is `"Done"`.
  final bool returnsVoid;

  @override
  final ToolDefinition definition;

  @override
  final ToolMetadata metadata;

  /// Calls the method with the arguments the model wrote (by parameter
  /// name) and the application's context.
  final FutureOr<Object?> Function(
    Map<String, Object?> arguments,
    ToolContext? context,
  )
  invoke;

  /// What reads the arguments and writes the result.
  final ObjectMapper mapper;

  /// What turns the result into text.
  final ToolCallResultConverter resultConverter;

  @override
  Future<String> call(String arguments, [ToolContext? context]) async {
    final decoded = arguments.trim().isEmpty
        ? const <String, Object?>{}
        : jsonDecode(arguments);
    if (decoded is! Map) {
      throw FormatException(
        'The arguments of tool "${definition.name}" are not a JSON object',
        arguments,
      );
    }
    final result = await invoke(decoded.cast<String, Object?>(), context);
    return resultConverter.convert(result, mapper, returnsVoid: returnsVoid);
  }

  @override
  String toString() => 'MethodToolCallback(${definition.name})';
}
