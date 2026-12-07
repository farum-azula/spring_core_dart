import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ClassType, JsonSchemaGenerator, ObjectMapper, TypeInfo;
import 'package:spring_boot_starter_ai/src/converter/response_text_cleaner.dart';

/// Turns a model's text into a value, and tells the model the format to
/// answer in.
///
/// Spring AI (Java): `StructuredOutputConverter<T>` (`getFormat()`,
/// `getJsonSchema()`, `convert(String)`).
abstract interface class StructuredOutputConverter<T> {
  /// The instructions added to the prompt: the format and, for JSON, the
  /// schema.
  String get format;

  /// The JSON Schema the answer must follow, or `null` for a format that
  /// is not JSON.
  Map<String, Object?>? get jsonSchema;

  /// The value of the model's [text].
  T convert(String text);
}

/// [text] without the markdown code fence a model may put around JSON
/// (with any language name, such as ` ```json `). The converters clean an
/// answer with a [ResponseTextCleaner] instead, which removes a model's
/// reasoning tags too.
String stripCodeFence(String text) {
  final trimmed = text.trim();
  final fence = RegExp(r'^```[A-Za-z0-9_-]*\s*\n?([\s\S]*?)\n?```$');
  return fence.firstMatch(trimmed)?.group(1)?.trim() ?? trimmed;
}

/// The answer as a value of [T], read with the application's
/// `ObjectMapper` once [textCleaner] has cleaned it; the schema is
/// `JsonSchemaGenerator`'s of [T] (an `@Introspected` class, or a list or
/// map of them with [type]).
///
/// Spring AI (Java): `BeanOutputConverter<T>` (draft 2020-12, from the
/// class or a `ParameterizedTypeReference`; its default text cleaner).
final class BeanOutputConverter<T> implements StructuredOutputConverter<T> {
  /// The converter of [T] ([type] for a generic one) with [mapper], the
  /// answer cleaned by [textCleaner] first.
  BeanOutputConverter(
    this.mapper, {
    this.type,
    this.textCleaner = defaultTextCleaner,
  }) : jsonSchema = _schemaOf<T>(mapper, type);

  /// The cleaner of every converter unless another is given: the spaces
  /// trimmed, a model's reasoning tags removed, a markdown code fence
  /// removed, the spaces trimmed again. A text without tags or fences
  /// is only trimmed.
  ///
  /// Spring AI (Java): `BeanOutputConverter.createDefaultTextCleaner()`.
  static const ResponseTextCleaner defaultTextCleaner =
      CompositeResponseTextCleaner([
        WhitespaceCleaner(),
        ThinkingTagCleaner.defaults(),
        MarkdownCodeBlockCleaner(),
        WhitespaceCleaner(),
      ]);

  /// What reads the answer.
  final ObjectMapper mapper;

  /// The full type, for a generic [T] (`List<Book>`).
  final TypeInfo<T>? type;

  /// What cleans the answer before it is read.
  final ResponseTextCleaner textCleaner;

  @override
  final Map<String, Object?> jsonSchema;

  static Map<String, Object?> _schemaOf<T>(
    ObjectMapper mapper,
    TypeInfo<T>? type,
  ) {
    final generator = JsonSchemaGenerator(introspector: mapper.introspector);
    if (type == null && mapper.introspector.forType(T) != null) {
      return generator.schemaOf(T);
    }
    return generator.schemaOfType(type ?? ClassType<T>());
  }

  @override
  String get format =>
      'Your response should be in JSON format.\n'
      'Do not include any explanations, only provide a RFC8259 compliant '
      'JSON response following this format without deviation.\n'
      'Do not include markdown code blocks in your response.\n'
      'Remove the ```json markdown from the output.\n'
      'Here is the JSON Schema instance your output must adhere to:\n'
      '```${jsonEncode(jsonSchema)}```';

  @override
  T convert(String text) => mapper.readValue<T>(textCleaner.clean(text), type);
}

/// The answer as a JSON object, `Map<String, Object?>`, once
/// [textCleaner] has cleaned it.
///
/// Spring AI (Java): `MapOutputConverter`, which removes only a
/// ` ```json ` fence; here the cleaner is `BeanOutputConverter`'s.
final class MapOutputConverter
    implements StructuredOutputConverter<Map<String, Object?>> {
  /// The converter, the answer cleaned by [textCleaner] first.
  const MapOutputConverter({
    this.textCleaner = BeanOutputConverter.defaultTextCleaner,
  });

  /// What cleans the answer before it is read.
  final ResponseTextCleaner textCleaner;

  @override
  String get format =>
      'Your response should be in JSON format.\n'
      'The JSON should be an object of named values.\n'
      'Do not include any explanations, only provide a RFC8259 compliant '
      'JSON response following this format without deviation.\n'
      'Remove the ```json markdown surrounding the output including the '
      'trailing "```".';

  @override
  Map<String, Object?>? get jsonSchema => null;

  @override
  Map<String, Object?> convert(String text) =>
      (jsonDecode(textCleaner.clean(text)) as Map).cast<String, Object?>();
}

/// The answer as a list of texts, written comma-separated, once
/// [textCleaner] has cleaned it.
///
/// Spring AI (Java): `ListOutputConverter`, which cleans nothing; here
/// the cleaner is `BeanOutputConverter`'s.
final class ListOutputConverter
    implements StructuredOutputConverter<List<String>> {
  /// The converter, the answer cleaned by [textCleaner] first.
  const ListOutputConverter({
    this.textCleaner = BeanOutputConverter.defaultTextCleaner,
  });

  /// What cleans the answer before it is read.
  final ResponseTextCleaner textCleaner;

  @override
  String get format =>
      'Respond with only a list of comma-separated values, without any '
      'leading or trailing text.\n'
      'Example format: foo, bar, baz';

  @override
  Map<String, Object?>? get jsonSchema => null;

  @override
  List<String> convert(String text) => [
    for (final item in textCleaner.clean(text).split(','))
      if (item.trim().isNotEmpty) item.trim(),
  ];
}
