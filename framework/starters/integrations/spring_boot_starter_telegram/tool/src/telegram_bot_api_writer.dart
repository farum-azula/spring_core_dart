// Writes the Dart model of a BotApiSchema: one library
// (telegram_bot_api.dart) whose parts are the page's sections, the
// method classes and the client's methods. Plain classes with fromJson
// and toJson on dart:convert's maps: no reflection, safe in WebAssembly
// and JavaScript.
//
// - A field's name is Dart's (`chat_id` -> `chatId`); an optional field
//   is nullable.
// - A union (`ChatMember`) is a sealed class; its members implement it,
//   their discriminator (`status`, always "creator") is a getter, not a
//   constructor parameter; an unknown kind decodes as `UnknownChatMember`
//   with the raw map. Members that share a discriminator value, or a
//   union without one, are told apart by the fields they require.
// - `Integer or String` (a chat by id or by @username) is `Object`;
//   `InputFile or String`, and a `String` that may be `attach://<name>`,
//   are `InputFile`; the four kinds of keyboard of a message are the
//   union `ReplyMarkup`.
// - A method returning `X or True` returns `X?` (null for True).
import 'package:dart_style/dart_style.dart';

import 'telegram_bot_api_schema.dart';

/// The library's files by name, formatted.
Map<String, String> writeBotApiModel(BotApiSchema schema) {
  final formatter = DartFormatter(
    languageVersion: DartFormatter.latestLanguageVersion,
  );
  return {
    for (final MapEntry(:key, :value) in _Writer(
      _withUploads(schema),
    ).write().entries)
      key: formatter.format(value, uri: key),
  };
}

// A field the page types `String` whose description says it may be
// `attach://<name>` (an InputMedia's media, thumbnail, cover) takes an
// InputFile: the transport uploads its bytes and writes the reference.
BotApiSchema _withUploads(BotApiSchema schema) => BotApiSchema(
  version: schema.version,
  date: schema.date,
  types: [
    for (final type in schema.types)
      BotApiType(
        name: type.name,
        section: type.section,
        description: type.description,
        oneOf: type.oneOf,
        fields: [
          for (final field in type.fields)
            if (field.type == 'String' &&
                field.description.contains('attach://'))
              BotApiField(
                name: field.name,
                type: 'InputFile',
                required: field.required,
                description: field.description,
              )
            else
              field,
        ],
      ),
  ],
  methods: schema.methods,
);

// Unions the page writes in a field's type (`A or B or C`) that are no
// union of its own.
const _namedUnions = {
  'InlineKeyboardMarkup or ReplyKeyboardMarkup or ReplyKeyboardRemove or '
          'ForceReply':
      'ReplyMarkup',
  'InputMediaAnimation or InputMediaAudio or InputMediaDocument or '
          'InputMediaPhoto or InputMediaVideo or InputMediaVoiceNote':
      'InputRichMedia',
};

const _reserved = {'json'};

const _api = 'package:spring_boot_starter_telegram/src/api';

const _longLines = '// ignore_for_file: lines_longer_than_80_chars';

final class _Union {
  _Union(this.name, this.members, {this.description = ''});
  final String name;
  final List<String> members;
  final String description;
}

final class _Writer {
  _Writer(this.schema)
    : types = {for (final type in schema.types) type.name: type} {
    for (final type in schema.types) {
      if (type.oneOf.isNotEmpty) {
        unions[type.name] = _Union(
          type.name,
          type.oneOf,
          description: type.description,
        );
      }
    }
    for (final MapEntry(:key, :value) in _namedUnions.entries) {
      unions[value] = _Union(
        value,
        key.split(' or '),
        description: 'One of $key.',
      );
    }
    for (final union in unions.values) {
      for (final member in union.members) {
        (unionsOf[member] ??= []).add(union.name);
      }
    }
  }

  final BotApiSchema schema;
  final Map<String, BotApiType> types;
  final unions = <String, _Union>{};
  final unionsOf = <String, List<String>>{};

  Map<String, String> write() {
    final sections = <String, List<BotApiType>>{};
    for (final type in schema.types) {
      (sections[type.section] ??= []).add(type);
    }
    final parts = <String, String>{};
    for (final MapEntry(:key, :value) in sections.entries) {
      final body = StringBuffer();
      for (final type in value) {
        if (type.name == 'InputFile') {
          continue;
        }
        body.writeln(_type(type));
      }
      if (key == 'available-types') {
        for (final name in _namedUnions.values) {
          body.writeln(_union(unions[name]!));
        }
      }
      if (value.any((type) => type.name == 'Update')) {
        body.writeln(_updateKinds(types['Update']!));
      }
      if (value.any((type) => type.name == 'Message')) {
        body.writeln(_messageContents(types['Message']!));
      }
      // A word of a description longer than a line (a URL) cannot wrap.
      final longDocs = body
          .toString()
          .split('\n')
          .any((line) => line.trimLeft().startsWith('///') && line.length > 80);
      parts['${key.replaceAll('-', '_')}.dart'] =
          '// Written by tool/telegram_bot_api.dart: do not edit.\n'
          '${longDocs ? '$_longLines\n' : ''}'
          '\n'
          "part of 'telegram_bot_api.dart';\n"
          '\n'
          '$body';
    }
    parts['methods.dart'] = _methods();
    parts['telegram_bot_api_methods.dart'] = _client();
    final library = StringBuffer()
      ..writeln('// Written by tool/telegram_bot_api.dart: do not edit.')
      ..writeln('//')
      ..writeln('// The Bot API ${schema.version} (${schema.date}).')
      ..writeln()
      ..writeln('/// The objects and methods of the Telegram Bot API')
      ..writeln('/// ${schema.version}, as Dart classes.')
      ..writeln('library;')
      ..writeln()
      ..writeln("import '$_api/bot_api_method.dart';")
      ..writeln("import '$_api/input_file.dart';")
      ..writeln()
      ..writeln("export '$_api/bot_api_method.dart';")
      ..writeln("export '$_api/input_file.dart';")
      ..writeln();
    for (final name in parts.keys) {
      library.writeln("part '$name';");
    }
    library
      ..writeln()
      ..writeln('/// The version of the Bot API the model is written from.')
      ..writeln("const telegramBotApiVersion = '${schema.version}';");
    return {
      'telegram_bot_api.dart': library.toString(),
      ...parts,
      'telegram_bot_api_results.dart': _results(),
    };
  }

  // What each method returns, as the page says: a library of its own,
  // for the test transport, not part of the model.
  String _results() {
    final buffer = StringBuffer()
      ..writeln('// Written by tool/telegram_bot_api.dart: do not edit.')
      ..writeln()
      ..writeln("/// What each method of the Bot API returns, as Telegram's")
      ..writeln('/// page says (`Message`, `True`, `Array of Message`,')
      ..writeln('/// `Message or True`), for a fake transport that answers')
      ..writeln('/// each method with a value of its type.')
      ..writeln('library;')
      ..writeln()
      ..writeln("/// The result of each method, by the method's name.")
      ..writeln('const Map<String, String> telegramBotApiResults = {');
    for (final method in schema.methods) {
      buffer.writeln("  '${method.name}': '${method.returns}',");
    }
    buffer.writeln('};');
    return buffer.toString();
  }

  // --- objects ---------------------------------------------------------

  String _type(BotApiType type) {
    if (type.oneOf.isNotEmpty) {
      return _union(unions[type.name]!);
    }
    final discriminators = _discriminatorsOf(type.name);
    final fields = [
      for (final field in type.fields)
        if (!discriminators.containsKey(field.name)) field,
    ];
    final byRequired = _requiredFirst(fields);
    final implemented = unionsOf[type.name] ?? const [];
    final rawUpdate = type.name == 'Update';
    final buffer = StringBuffer()
      ..write(_doc(type.description))
      ..write('final class ${type.name}')
      ..write(
        implemented.isEmpty ? '' : ' implements ${implemented.join(', ')}',
      )
      ..writeln(' {')
      ..writeln('  /// ${_article(type.name, capital: true)} of its fields.')
      ..write('  const ${type.name}(');
    if (fields.isNotEmpty || rawUpdate) {
      buffer.writeln('{');
      for (final field in byRequired) {
        buffer.writeln(
          '    ${field.required ? 'required ' : ''}this.${_name(field.name)},',
        );
      }
      if (rawUpdate) {
        buffer.writeln('    this.json = const {},');
      }
      buffer.write('  }');
    }
    buffer
      ..writeln(');')
      ..writeln()
      ..write(
        _doc(
          'Reads ${_article(type.name)} from the JSON of the Bot API; '
          'unknown fields are ignored.',
          indent: '  ',
        ),
      )
      ..writeln(
        fields.isEmpty && !rawUpdate
            ? '  factory ${type.name}.fromJson(Map<String, Object?> _) => '
                  'const ${type.name}();'
            : '  factory ${type.name}.fromJson(Map<String, Object?> json) => '
                  '${type.name}(',
      );
    for (final field in fields) {
      final value = "json['${field.name}']";
      final decoded = field.required
          ? _decode(field.type, value)
          : _dartType(field.type) == 'Object'
          ? value
          : '$value == null ? null : ${_decode(field.type, value)}';
      buffer.writeln('    ${_name(field.name)}: $decoded,');
    }
    if (rawUpdate) {
      buffer.writeln('    json: json,');
    }
    if (fields.isNotEmpty || rawUpdate) {
      buffer.writeln('  );');
    }
    buffer.writeln();
    for (final field in fields) {
      buffer
        ..write(_doc(field.description, indent: '  '))
        ..writeln(
          '  final ${_dartType(field.type)}${field.required ? '' : '?'} '
          '${_name(field.name)};',
        )
        ..writeln();
    }
    if (rawUpdate) {
      buffer
        ..writeln(
          '  /// The update as Telegram sent it: an update of a kind newer '
          'than the model is read from here.',
        )
        ..writeln('  final Map<String, Object?> json;')
        ..writeln();
    }
    for (final MapEntry(:key, :value) in discriminators.entries) {
      buffer
        ..writeln('  @override')
        ..writeln("  String get ${_name(key)} => '$value';")
        ..writeln();
    }
    buffer
      ..writeln(
        implemented.isNotEmpty
            ? '  @override'
            : '  /// The JSON of the Bot API; an absent field is left out.',
      )
      ..writeln('  Map<String, Object?> toJson() => {');
    for (final MapEntry(:key, :value) in discriminators.entries) {
      buffer.writeln("    '$key': '$value',");
    }
    for (final field in fields) {
      buffer.writeln(_entry(field));
    }
    buffer
      ..writeln('  };')
      ..writeln('}');
    return buffer.toString();
  }

  // The kinds of update as a table: each optional field of `Update`, its
  // name on the Bot API and the class of its value, so the bot reads an
  // update's kind without a branch per kind.
  String _updateKinds(BotApiType update) {
    final kinds = [
      for (final field in update.fields)
        if (!field.required) field,
    ];
    final buffer = StringBuffer()
      ..writeln('/// The kinds of [Update]: which of its fields is set.')
      ..writeln('enum UpdateKind {');
    for (final field in kinds) {
      buffer
        ..write(_doc(field.description, indent: '  '))
        ..writeln(
          "  ${_name(field.name)}('${field.name}', ${_dartType(field.type)}),",
        );
    }
    buffer
      ..writeln('  ;')
      ..writeln()
      ..writeln('  UpdateKind(this.apiName, this.payloadType);')
      ..writeln()
      ..writeln(
        "  /// The field's name on the Bot API, as `allowed_updates` names "
        'it.',
      )
      ..writeln('  final String apiName;')
      ..writeln()
      ..writeln("  /// The class of the field's value.")
      ..writeln('  final Type payloadType;')
      ..writeln()
      ..writeln("  /// The field's value in [update], or `null`.")
      ..writeln('  Object? payloadOf(Update update) => switch (this) {');
    for (final field in kinds) {
      final name = _name(field.name);
      buffer.writeln('    UpdateKind.$name => update.$name,');
    }
    buffer
      ..writeln('  };')
      ..writeln()
      ..writeln(
        '  /// The kind of [update]: its first field that is set, or `null` '
        'for a kind newer than the model.',
      )
      ..writeln('  static UpdateKind? of(Update update) {')
      ..writeln('    for (final kind in values) {')
      ..writeln('      if (kind.payloadOf(update) != null) {')
      ..writeln('        return kind;')
      ..writeln('      }')
      ..writeln('    }')
      ..writeln('    return null;')
      ..writeln('  }')
      ..writeln('}');
    return buffer.toString();
  }

  // Fields of a message that are no content of it (where it comes from,
  // what it answers, how its text is marked up).
  static const _notContent = {
    'from',
    'sender_chat',
    'chat',
    'forward_origin',
    'reply_to_message',
    'external_reply',
    'quote',
    'reply_to_story',
    'via_bot',
    'entities',
    'caption_entities',
    'link_preview_options',
    'reply_markup',
  };

  // Where several fields of a message have one class, the one that is its
  // content (a photo's sizes, not a new chat photo's).
  static const _contentOf = {'List<PhotoSize>': 'photo'};

  // The contents a message may carry, by class: each object field of
  // `Message` whose class no other field has, so `@UpdateMapping()` finds
  // a handler's payload by its type without a branch per content.
  String _messageContents(BotApiType message) {
    final counts = <String, int>{};
    for (final field in message.fields) {
      final type = _dartType(field.type);
      counts[type] = (counts[type] ?? 0) + 1;
    }
    final buffer = StringBuffer()
      ..writeln(
        '/// The contents a [Message] may carry, by their class: '
        'a contact, a location, a document, the photo sizes, a service '
        'message, ...',
      )
      ..writeln(
        'final Map<Type, Object? Function(Message message)> messageContents '
        '= {',
      );
    for (final field in message.fields) {
      final type = _dartType(field.type);
      final chosen = _contentOf[type];
      if (_notContent.contains(field.name) ||
          _isPlain(field.type) ||
          (chosen == null ? counts[type] != 1 : chosen != field.name)) {
        continue;
      }
      buffer.writeln('  $type: (message) => message.${_name(field.name)},');
    }
    buffer.writeln('};');
    return buffer.toString();
  }

  // The map entry of [field] in toJson.
  String _entry(BotApiField field) {
    final name = _name(field.name);
    if (field.required) {
      return "    '${field.name}': ${_encode(field.type, name)},";
    }
    final encoded = _encode(field.type, name);
    if (encoded == name) {
      return "    '${field.name}': ?$name,";
    }
    if (encoded == '$name.toJson()') {
      return "    '${field.name}': ?$name?.toJson(),";
    }
    return "    if ($name case final $name?) '${field.name}': "
        '${_encode(field.type, name)},';
  }

  // The discriminators of [type] in each union it is a member of.
  Map<String, String> _discriminatorsOf(String type) {
    final result = <String, String>{};
    for (final union in unionsOf[type] ?? const <String>[]) {
      if (_discriminator(unions[union]!) case (final field, final values)) {
        result[field] = values[type]!;
      }
    }
    return result;
  }

  static final _fixed = RegExp(r'(?:always|must be)\s*[“"]?([a-z_0-9]+)');

  // The union's discriminator: the first field of every member, when its
  // description fixes its value (`always “creator”`, `must be photo`);
  // null when the members have none in common.
  (String, Map<String, String>)? _discriminator(_Union union) {
    String? field;
    final values = <String, String>{};
    for (final member in union.members) {
      final type = types[member];
      final first = type?.fields.firstOrNull;
      final value = first == null
          ? null
          : _fixed.firstMatch(first.description)?[1];
      if (type == null ||
          type.oneOf.isNotEmpty ||
          first == null ||
          value == null ||
          (field != null && first.name != field)) {
        return null;
      }
      field = first.name;
      values[member] = value;
    }
    return field == null ? null : (field, values);
  }

  String _union(_Union union) {
    final discriminator = _discriminator(union);
    final unknown = 'Unknown${union.name}';
    final buffer = StringBuffer()
      ..write(_doc(union.description))
      ..writeln('sealed class ${union.name} {')
      ..writeln('  const ${union.name}();')
      ..writeln()
      ..writeln(
        '  /// Reads the member the JSON describes; an unknown one is '
        '[$unknown].',
      )
      ..writeln(
        '  factory ${union.name}.fromJson(Map<String, Object?> json) {',
      );
    if (union.name == 'MaybeInaccessibleMessage') {
      buffer.writeln(
        "    return json['date'] == 0 ? InaccessibleMessage.fromJson(json) "
        ': Message.fromJson(json);',
      );
    } else if (discriminator != null) {
      final groups = <String, List<String>>{};
      for (final member in union.members) {
        (groups[discriminator.$2[member]!] ??= []).add(member);
      }
      buffer.writeln("    switch (json['${discriminator.$1}']) {");
      for (final MapEntry(:key, :value) in groups.entries) {
        buffer
          ..writeln("      case '$key':")
          ..writeln('        ${_byFields(value, unknown)}');
      }
      buffer
        ..writeln('      default:')
        ..writeln('        return $unknown(json);')
        ..writeln('    }');
    } else {
      buffer.writeln('    ${_byFields(union.members, unknown)}');
    }
    buffer
      ..writeln('  }')
      ..writeln();
    if (discriminator != null) {
      buffer
        ..writeln('  /// The kind of ${union.name}.')
        ..writeln('  String get ${_name(discriminator.$1)};')
        ..writeln();
    }
    buffer
      ..writeln('  /// The JSON of the Bot API.')
      ..writeln('  Map<String, Object?> toJson();')
      ..writeln('}')
      ..writeln()
      ..writeln(
        '/// ${_article(union.name, capital: true)} of a kind newer than '
        'the model, kept as Telegram sent it.',
      )
      ..writeln('final class $unknown extends ${union.name} {')
      ..writeln('  /// The member [json].')
      ..writeln('  const $unknown(this.json);')
      ..writeln()
      ..writeln('  /// The JSON as Telegram sent it.')
      ..writeln('  final Map<String, Object?> json;')
      ..writeln();
    if (discriminator != null) {
      buffer
        ..writeln('  @override')
        ..writeln(
          '  String get ${_name(discriminator.$1)} => '
          "json['${discriminator.$1}'] as String? ?? '';",
        )
        ..writeln();
    }
    buffer
      ..writeln('  @override')
      ..writeln('  Map<String, Object?> toJson() => json;')
      ..writeln('}');
    return buffer.toString();
  }

  // The member of [members] whose required fields the JSON has, the one
  // requiring most first; [unknown] when none fits.
  String _byFields(List<String> members, String unknown) {
    if (members.length == 1) {
      return 'return ${members.single}.fromJson(json);';
    }
    final ordered = [...members]
      ..sort(
        (a, b) => _requiredNames(b).length.compareTo(_requiredNames(a).length),
      );
    final checks = [
      for (final member in ordered)
        if (_requiredNames(member) case final names when names.isNotEmpty)
          'if (${names.map((n) => "json.containsKey('$n')").join(' && ')}) '
              '{ return $member.fromJson(json); }'
        else
          'return $member.fromJson(json);',
    ];
    final fallback = checks.last.startsWith('return ')
        ? ''
        : ' return $unknown(json);';
    return '${checks.join(' ')}$fallback';
  }

  // The required fields of [member], its discriminators left out.
  List<String> _requiredNames(String member) {
    final discriminators = _discriminatorsOf(member);
    return [
      for (final field in types[member]?.fields ?? const <BotApiField>[])
        if (field.required && !discriminators.containsKey(field.name))
          field.name,
    ];
  }

  // --- methods ---------------------------------------------------------

  String _methods() {
    final buffer = StringBuffer()
      ..writeln('// Written by tool/telegram_bot_api.dart: do not edit.')
      ..writeln()
      ..writeln("part of 'telegram_bot_api.dart';")
      ..writeln();
    for (final method in schema.methods) {
      final name = _className(method.name);
      final result = _resultType(method.returns);
      buffer
        ..write(_doc(method.description))
        ..writeln('final class $name implements BotApiMethod<$result> {')
        ..writeln('  /// The call of `${method.name}` with its parameters.')
        ..write('  const $name(');
      if (method.parameters.isNotEmpty) {
        buffer.writeln('{');
        for (final parameter in _requiredFirst(method.parameters)) {
          buffer.writeln(
            '    ${parameter.required ? 'required ' : ''}'
            'this.${_name(parameter.name)},',
          );
        }
        buffer.write('  }');
      }
      buffer
        ..writeln(');')
        ..writeln();
      for (final parameter in method.parameters) {
        buffer
          ..write(_doc(parameter.description, indent: '  '))
          ..writeln(
            '  final ${_dartType(parameter.type)}'
            '${parameter.required ? '' : '?'} ${_name(parameter.name)};',
          )
          ..writeln();
      }
      buffer
        ..writeln('  @override')
        ..writeln("  String get methodName => '${method.name}';")
        ..writeln()
        ..writeln('  @override')
        ..writeln('  Map<String, Object?> parameters() => {');
      for (final parameter in method.parameters) {
        buffer.writeln(_entry(parameter));
      }
      buffer
        ..writeln('  };')
        ..writeln()
        ..writeln('  @override')
        ..writeln(
          '  $result readResult(Object? json) => '
          '${_decodeResult(method.returns)};',
        )
        ..writeln('}')
        ..writeln();
    }
    return buffer.toString();
  }

  String _client() {
    final buffer = StringBuffer()
      ..writeln('// Written by tool/telegram_bot_api.dart: do not edit.')
      ..writeln()
      ..writeln("part of 'telegram_bot_api.dart';")
      ..writeln()
      ..writeln(
        '/// One method per method of the Bot API, each executing its '
        'method class.',
      )
      ..writeln('abstract mixin class TelegramBotApiMethods {')
      ..writeln('  /// Executes [method] and reads its result.')
      ..writeln('  Future<R> execute<R>(BotApiMethod<R> method);')
      ..writeln();
    for (final method in schema.methods) {
      final name = _className(method.name);
      final result = _resultType(method.returns);
      buffer
        ..write(_doc(method.description, indent: '  '))
        ..write('  Future<$result> ${method.name}(');
      if (method.parameters.isNotEmpty) {
        buffer.writeln('{');
        for (final parameter in _requiredFirst(method.parameters)) {
          buffer.writeln(
            '    ${parameter.required ? 'required ' : ''}'
            '${_dartType(parameter.type)}${parameter.required ? '' : '?'} '
            '${_name(parameter.name)},',
          );
        }
        buffer.write('  }');
      }
      buffer.write(
        ') => execute(${method.parameters.isEmpty ? 'const ' : ''}$name(',
      );
      for (final parameter in method.parameters) {
        final field = _name(parameter.name);
        buffer.write('$field: $field, ');
      }
      buffer
        ..writeln('));')
        ..writeln();
    }
    buffer.writeln('}');
    return buffer.toString();
  }

  // --- types -----------------------------------------------------------

  String _dartType(String type) {
    if (type.startsWith('Array of ')) {
      return 'List<${_dartType(type.substring('Array of '.length))}>';
    }
    return switch (type) {
      'Integer' => 'int',
      'Float' => 'double',
      'String' => 'String',
      'Boolean' || 'True' => 'bool',
      'InputFile' || 'InputFile or String' => 'InputFile',
      'Integer or String' => 'Object',
      _ when type.contains(' or ') => _unionOf(type),
      _ when types.containsKey(type) => type,
      _ => throw FormatException('Unknown type "$type"'),
    };
  }

  // The union of the members of [type] (`A or B`): a named one, or the
  // smallest union of the page that holds them all.
  String _unionOf(String type) {
    if (_namedUnions[type] case final name?) {
      return name;
    }
    final members = type.split(' or ').toSet();
    final holding = [
      for (final union in unions.values)
        if (union.members.toSet().containsAll(members)) union,
    ]..sort((a, b) => a.members.length.compareTo(b.members.length));
    if (holding.isEmpty) {
      throw FormatException('No union for "$type"');
    }
    return holding.first.name;
  }

  bool _isPlain(String type) => switch (_dartType(type)) {
    'int' || 'double' || 'String' || 'bool' || 'Object' || 'InputFile' => true,
    _ => false,
  };

  String _decode(String type, String value) {
    if (type.startsWith('Array of ')) {
      final element = type.substring('Array of '.length);
      return '[for (final e in $value! as List<Object?>) '
          '${_decode(element, 'e')}]';
    }
    return switch (_dartType(type)) {
      'int' => '($value! as num).toInt()',
      'double' => '($value! as num).toDouble()',
      'String' => '$value! as String',
      'bool' => '$value! as bool',
      'Object' => '$value!',
      'InputFile' => 'InputFile.id($value! as String)',
      final name => '$name.fromJson($value! as Map<String, Object?>)',
    };
  }

  String _encode(String type, String value) {
    if (type.startsWith('Array of ')) {
      final element = type.substring('Array of '.length);
      final inner = _encode(element, 'e');
      return inner == 'e' ? value : '[for (final e in $value) $inner]';
    }
    return _isPlain(type) ? value : '$value.toJson()';
  }

  // What a call returns: `X or True` is `X?`.
  String _resultType(String returns) {
    final parts = returns.split(' or ');
    if (parts.length == 2 && parts.contains('True')) {
      return '${_dartType(parts.firstWhere((p) => p != 'True'))}?';
    }
    return _dartType(returns);
  }

  String _decodeResult(String returns) {
    final parts = returns.split(' or ');
    if (parts.length == 2 && parts.contains('True')) {
      final other = parts.firstWhere((p) => p != 'True');
      return 'json is bool ? null : ${_decode(other, 'json')}';
    }
    return _decode(returns, 'json');
  }

  // --- names and docs --------------------------------------------------

  static List<BotApiField> _requiredFirst(List<BotApiField> fields) => [
    ...fields.where((f) => f.required),
    ...fields.where((f) => !f.required),
  ];

  static String _name(String snake) {
    final parts = snake.split('_');
    final name =
        parts.first +
        parts
            .skip(1)
            .map((p) => p.isEmpty ? '' : p[0].toUpperCase() + p.substring(1))
            .join();
    return _reserved.contains(name) ? '${name}Value' : name;
  }

  static String _className(String method) =>
      method[0].toUpperCase() + method.substring(1);

  static String _article(String name, {bool capital = false}) {
    final article = 'AEIOU'.contains(name[0]) ? 'an' : 'a';
    return capital
        ? '${article[0].toUpperCase()}${article.substring(1)} $name'
        : '$article $name';
  }

  static String _doc(String text, {String indent = ''}) {
    if (text.isEmpty) {
      return '';
    }
    final escaped = text
        .replaceAll('[', r'\[')
        .replaceAll(']', r'\]')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
    final buffer = StringBuffer();
    for (final paragraph in escaped.split('\n')) {
      if (buffer.isNotEmpty) {
        buffer.writeln('$indent///');
      }
      var line = '';
      for (final word in paragraph.split(' ')) {
        if (line.isNotEmpty &&
            indent.length + 4 + line.length + 1 + word.length > 80) {
          buffer.writeln('$indent/// $line');
          line = word;
        } else {
          line = line.isEmpty ? word : '$line $word';
        }
      }
      if (line.isNotEmpty) {
        buffer.writeln('$indent/// $line');
      }
    }
    return buffer.toString();
  }
}
