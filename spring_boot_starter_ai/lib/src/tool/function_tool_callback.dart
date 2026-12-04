import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show JsonSchemaGenerator, ObjectMapper, TypeInfo;
import 'package:spring_boot_starter_ai/src/tool/tool_call_result_converter.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// A function as a tool: its input an `@Introspected` class [I], read from
/// the model's arguments, its result written as JSON.
///
/// ```dart
/// @Introspected()
/// class WeatherQuery {
///   WeatherQuery(this.city);
///   final String city;
/// }
///
/// @Introspected()
/// class Weather {
///   Weather(this.city, {required this.rain});
///   final String city;
///   final bool rain;
/// }
///
/// final currentWeather = FunctionToolCallback<WeatherQuery, Weather>(
///   name: 'currentWeather',
///   description: 'The weather now in a city',
///   function: (query, context) => Weather(query.city, rain: true),
/// );
///
/// Future<String?> needUmbrella(ChatClient chat) => chat
///     .prompt('Do I need an umbrella in Lyon?')
///     .tools([currentWeather])
///     .call()
///     .content();
/// ```
///
/// The schema is `JsonSchemaGenerator`'s of the input type unless an
/// input schema is given.
///
/// Spring AI (Java): `FunctionToolCallback.builder(name, function)`, with
/// `description(String)` and `inputType(Type)`.
final class FunctionToolCallback<I, O> implements ToolCallback {
  /// The tool [name] that runs [function].
  FunctionToolCallback({
    required String name,
    required String description,
    required this.function,
    ObjectMapper? mapper,
    Map<String, Object?>? inputSchema,
    this.inputType,
    this.metadata = const ToolMetadata(),
    this.resultConverter = const DefaultToolCallResultConverter(),
  }) : mapper = mapper ?? ObjectMapper(),
       definition = ToolDefinition(
         name: name,
         description: description,
         inputSchema:
             inputSchema ??
             JsonSchemaGenerator(
               introspector: (mapper ?? ObjectMapper()).introspector,
             ).schemaOf(I),
       );

  @override
  final ToolDefinition definition;

  @override
  final ToolMetadata metadata;

  /// The function.
  final FutureOr<O> Function(I input, ToolContext? context) function;

  /// What reads the input and writes the result.
  final ObjectMapper mapper;

  /// The input's full type, for a generic one.
  final TypeInfo<I>? inputType;

  /// What turns the result into text.
  final ToolCallResultConverter resultConverter;

  @override
  Future<String> call(String arguments, [ToolContext? context]) async {
    final input = mapper.readValue<I>(
      arguments.trim().isEmpty ? '{}' : arguments,
      inputType,
    );
    return resultConverter.convert(
      await function(input, context),
      mapper,
      returnsVoid: isVoidType(O),
    );
  }
}
