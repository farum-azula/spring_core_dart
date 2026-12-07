// The Bot API as read from Telegram's page: the snapshot the model is
// written from (tool/telegram_bot_api/telegram_bot_api_<version>.json).
// A type is written as on the page: `Integer`, `String`, `Boolean`,
// `True`, `Float`, a type's name, `Array of <type>`, `<type> or <type>`.

/// The whole Bot API of one version.
final class BotApiSchema {
  BotApiSchema({
    required this.version,
    required this.date,
    required this.types,
    required this.methods,
  });

  factory BotApiSchema.fromJson(Map<String, Object?> json) => BotApiSchema(
    version: json['version']! as String,
    date: json['date']! as String,
    types: [
      for (final type in json['types']! as List<Object?>)
        BotApiType.fromJson(type! as Map<String, Object?>),
    ],
    methods: [
      for (final method in json['methods']! as List<Object?>)
        BotApiMethod.fromJson(method! as Map<String, Object?>),
    ],
  );

  /// `10.5`.
  final String version;

  /// The release's date as the page writes it: `November 22, 2026`.
  final String date;

  /// The objects, in the page's order.
  final List<BotApiType> types;

  /// The methods, in the page's order.
  final List<BotApiMethod> methods;

  Map<String, Object?> toJson() => {
    'version': version,
    'date': date,
    'types': [for (final type in types) type.toJson()],
    'methods': [for (final method in methods) method.toJson()],
  };
}

/// An object of the Bot API: fields, or a union of other objects.
final class BotApiType {
  BotApiType({
    required this.name,
    required this.section,
    required this.description,
    this.fields = const [],
    this.oneOf = const [],
  });

  factory BotApiType.fromJson(Map<String, Object?> json) => BotApiType(
    name: json['name']! as String,
    section: json['section']! as String,
    description: json['description']! as String,
    fields: [
      for (final field in (json['fields'] as List<Object?>?) ?? const [])
        BotApiField.fromJson(field! as Map<String, Object?>),
    ],
    oneOf: [
      for (final name in (json['oneOf'] as List<Object?>?) ?? const [])
        name! as String,
    ],
  );

  /// `Message`.
  final String name;

  /// The page's section: `available-types`, `stickers`, `inline-mode`.
  final String section;

  /// The description, as plain text.
  final String description;

  /// The fields, in the page's order.
  final List<BotApiField> fields;

  /// For a union (`ChatMember`): the objects it is one of.
  final List<String> oneOf;

  Map<String, Object?> toJson() => {
    'name': name,
    'section': section,
    'description': description,
    if (fields.isNotEmpty) 'fields': [for (final f in fields) f.toJson()],
    if (oneOf.isNotEmpty) 'oneOf': oneOf,
  };
}

/// A field of an object or a parameter of a method.
final class BotApiField {
  BotApiField({
    required this.name,
    required this.type,
    required this.required,
    required this.description,
  });

  factory BotApiField.fromJson(Map<String, Object?> json) => BotApiField(
    name: json['name']! as String,
    type: json['type']! as String,
    required: json['required']! as bool,
    description: json['description']! as String,
  );

  /// `chat_id`.
  final String name;

  /// `Integer or String`.
  final String type;

  /// Whether it is always there (a field) or must be sent (a parameter).
  final bool required;

  /// The description, as plain text.
  final String description;

  Map<String, Object?> toJson() => {
    'name': name,
    'type': type,
    'required': required,
    'description': description,
  };
}

/// A method of the Bot API.
final class BotApiMethod {
  BotApiMethod({
    required this.name,
    required this.section,
    required this.description,
    required this.parameters,
    required this.returns,
  });

  factory BotApiMethod.fromJson(Map<String, Object?> json) => BotApiMethod(
    name: json['name']! as String,
    section: json['section']! as String,
    description: json['description']! as String,
    parameters: [
      for (final p in (json['parameters'] as List<Object?>?) ?? const [])
        BotApiField.fromJson(p! as Map<String, Object?>),
    ],
    returns: json['returns']! as String,
  );

  /// `sendMessage`.
  final String name;

  /// The page's section.
  final String section;

  /// The description, as plain text.
  final String description;

  /// The parameters, in the page's order.
  final List<BotApiField> parameters;

  /// What an `ok` answer's `result` is: `Message`, `True`,
  /// `Array of Update`, `Message or True`.
  final String returns;

  Map<String, Object?> toJson() => {
    'name': name,
    'section': section,
    'description': description,
    if (parameters.isNotEmpty)
      'parameters': [for (final p in parameters) p.toJson()],
    'returns': returns,
  };
}
