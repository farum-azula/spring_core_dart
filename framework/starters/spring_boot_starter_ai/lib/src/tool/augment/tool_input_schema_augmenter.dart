import 'package:spring_boot_dart/spring_boot_dart.dart'
    show JsonSchemaGenerator, ObjectMapper;

/// An argument added to a tool's input schema: its JSON [name], the
/// [schema] of its value (and the [definitions] the schema refers to),
/// what it is ([description]) and whether the model must give it
/// ([required]).
///
/// Spring AI (Java): `ToolInputSchemaAugmenter.AugmentedArgumentType`
/// (`name`, `type`, `description`, `required`; here the type's schema).
final class AugmentedArgumentType {
  /// The argument [name] of [schema].
  const AugmentedArgumentType(
    this.name,
    this.schema, {
    this.description = '',
    this.required = false,
    this.definitions = const {},
  });

  /// The argument's JSON name.
  final String name;

  /// The JSON Schema of its value.
  final Map<String, Object?> schema;

  /// What it is, for the model; none when empty.
  final String description;

  /// Whether the model must give it.
  final bool required;

  /// The `$defs` [schema] refers to (the classes of its value).
  final Map<String, Object?> definitions;
}

/// Adds arguments to a tool's input schema: the properties of an
/// `@Introspected` class, which the model fills with every call (its
/// reasoning, how sure it is) and the tool never sees.
///
/// Spring AI (Java): `ToolInputSchemaAugmenter` (a record's components
/// there, an `@Introspected` class's properties here).
abstract final class ToolInputSchemaAugmenter {
  /// The arguments of the `@Introspected` class [T], read with [mapper]'s
  /// classes, as a `FunctionToolCallback`'s input is: each property by
  /// its JSON name, of its schema, described by its
  /// `@JsonPropertyDescription` (`no description` without one), required
  /// when the constructor requires it. A class that is not introspected,
  /// or that has no property, is an [ArgumentError].
  ///
  /// Spring AI (Java): `toAugmentedArgumentTypes(Class)`, which reads
  /// each component's `@ToolParam` (here `@ToolParam` goes on the
  /// parameters of `@Tool` methods only).
  static List<AugmentedArgumentType> toAugmentedArgumentTypes<T>(
    ObjectMapper mapper,
  ) {
    if (mapper.introspector.forType(T) == null) {
      throw ArgumentError.value(
        T,
        'T',
        'is not introspected: mark it @Introspected()',
      );
    }
    final classSchema = JsonSchemaGenerator(
      introspector: mapper.introspector,
    ).schemaOf(T);
    final properties = switch (classSchema['properties']) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    if (properties.isEmpty) {
      throw ArgumentError.value(T, 'T', 'must have at least one property');
    }
    final required = switch (classSchema['required']) {
      final List<Object?> list => list.toSet(),
      _ => const <Object?>{},
    };
    final definitions = switch (classSchema[r'$defs']) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    return [
      for (final MapEntry(key: name, value: schema) in properties.entries)
        if (schema is Map<String, Object?>)
          AugmentedArgumentType(
            name,
            {
              for (final MapEntry(:key, :value) in schema.entries)
                if (key != 'description') key: value,
            },
            description: switch (schema['description']) {
              final String description => description,
              _ => 'no description',
            },
            required: required.contains(name),
            definitions: definitions,
          ),
    ];
  }

  /// [schema] with [arguments] added: each a property (replacing one of
  /// its name), described when its description is not empty, in
  /// `required` when it is; the classes they use in `$defs`. [schema] is
  /// not changed.
  ///
  /// Spring AI (Java): `augmentToolInputSchema(String, List)`, which
  /// takes and returns the schema's JSON text.
  static Map<String, Object?> augmentToolInputSchema(
    Map<String, Object?> schema,
    List<AugmentedArgumentType> arguments,
  ) {
    final augmented = _copy(schema)! as Map<String, Object?>;
    final properties = switch (augmented['properties']) {
      final Map<String, Object?> map => map,
      _ => augmented['properties'] = <String, Object?>{},
    };
    for (final argument in arguments) {
      properties[argument.name] = {
        ...(_copy(argument.schema)! as Map<String, Object?>),
        if (argument.description.isNotEmpty)
          'description': argument.description,
      };
      if (argument.required) {
        final required = switch (augmented['required']) {
          final List<Object?> list => list,
          _ => augmented['required'] = <Object?>[],
        };
        if (!required.contains(argument.name)) {
          required.add(argument.name);
        }
      }
      if (argument.definitions.isNotEmpty) {
        final defs = switch (augmented[r'$defs']) {
          final Map<String, Object?> map => map,
          _ => augmented[r'$defs'] = <String, Object?>{},
        };
        for (final MapEntry(:key, :value) in argument.definitions.entries) {
          defs.putIfAbsent(key, () => _copy(value));
        }
      }
    }
    return augmented;
  }

  // A deep, modifiable copy of a JSON value.
  static Object? _copy(Object? value) => switch (value) {
    final Map<Object?, Object?> map => <String, Object?>{
      for (final MapEntry(:key, :value) in map.entries) '$key': _copy(value),
    },
    final List<Object?> list => [for (final item in list) _copy(item)],
    _ => value,
  };
}
