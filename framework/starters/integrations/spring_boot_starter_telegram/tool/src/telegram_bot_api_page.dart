// Reads Telegram's Bot API page (core.telegram.org/bots/api) into a
// BotApiSchema: each `h4` of a section is an object (a capitalized name)
// or a method (a lower-case one), its paragraphs the description, its
// table the fields or the parameters, a list of links the members of a
// union.
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'telegram_bot_api_schema.dart';

/// The sections that describe the API's objects and methods; the others
/// (recent changes, making requests, ...) are prose.
const _sections = {
  'getting-updates',
  'available-types',
  'available-methods',
  'updating-messages',
  'stickers',
  'rich-messages',
  'inline-mode',
  'payments',
  'telegram-passport',
  'games',
};

/// Parses [page], the HTML of the Bot API page.
BotApiSchema parseBotApiPage(String page) {
  final document = html.parse(page);
  final content =
      document.querySelector('#dev_page_content') ??
      (throw const FormatException('No #dev_page_content on the page'));
  final (version, date) = _release(content);
  final types = <BotApiType>[];
  final methods = <_PendingMethod>[];
  String? section;
  final children = content.children;
  for (var i = 0; i < children.length; i++) {
    final element = children[i];
    if (element.localName == 'h3') {
      section = _anchor(element);
      continue;
    }
    if (element.localName != 'h4' || !_sections.contains(section)) {
      continue;
    }
    final name = element.text.trim();
    if (!RegExp(r'^[A-Za-z]\w*$').hasMatch(name)) {
      continue;
    }
    final body = <Element>[];
    for (var j = i + 1; j < children.length; j++) {
      final next = children[j];
      if (next.localName == 'h3' || next.localName == 'h4') {
        break;
      }
      body.add(next);
    }
    final description = [
      for (final e in body)
        if (e.localName == 'p' || e.localName == 'blockquote') e,
    ];
    final table = body.where((e) => e.localName == 'table').firstOrNull;
    final text = _plain(description);
    if (name[0].toUpperCase() == name[0]) {
      final list = body.where((e) => e.localName == 'ul').firstOrNull;
      types.add(
        BotApiType(
          name: name,
          section: section!,
          description: text,
          fields: table == null ? const [] : _fields(table, method: false),
          oneOf: table == null && list != null ? _links(list) : const [],
        ),
      );
    } else {
      methods.add(
        _PendingMethod(
          name: name,
          section: section!,
          description: text,
          parameters: table == null ? const [] : _fields(table, method: true),
          returnSentences: description,
        ),
      );
    }
  }
  final typeNames = {for (final type in types) type.name};
  return BotApiSchema(
    version: version,
    date: date,
    types: types,
    methods: [
      for (final method in methods)
        BotApiMethod(
          name: method.name,
          section: method.section,
          description: method.description,
          parameters: method.parameters,
          returns: _returns(method, typeNames),
        ),
    ],
  );
}

final class _PendingMethod {
  _PendingMethod({
    required this.name,
    required this.section,
    required this.description,
    required this.parameters,
    required this.returnSentences,
  });

  final String name;
  final String section;
  final String description;
  final List<BotApiField> parameters;
  final List<Element> returnSentences;
}

// The version and date of the first entry of "Recent changes".
(String, String) _release(Element content) {
  for (final h4 in content.querySelectorAll('h4')) {
    final next = h4.nextElementSibling;
    final match = RegExp(
      r'Bot API (\d+(?:\.\d+)*)',
    ).firstMatch(next?.text ?? '');
    if (match != null) {
      return (match[1]!, h4.text.trim());
    }
  }
  throw const FormatException('No "Bot API <version>" on the page');
}

String? _anchor(Element heading) =>
    heading.querySelector('a.anchor')?.attributes['name'];

String _plain(List<Element> elements) => elements
    .map((e) => e.text.replaceAll(RegExp(r'\s+'), ' ').trim())
    .where((t) => t.isNotEmpty)
    .join('\n');

List<String> _links(Element list) => [
  for (final item in list.querySelectorAll('li'))
    if (item.querySelector('a') case final link?)
      if (RegExp(r'^[A-Z]\w*$').hasMatch(link.text.trim())) link.text.trim(),
];

// The rows of a fields table (Field, Type, Description) or a parameters
// table (Parameter, Type, Required, Description).
List<BotApiField> _fields(Element table, {required bool method}) => [
  for (final row in table.querySelectorAll('tbody tr'))
    if (row.querySelectorAll('td') case final cells when cells.length >= 3)
      _field(cells, method: method),
];

BotApiField _field(List<Element> cells, {required bool method}) {
  final description = cells.last.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return BotApiField(
    name: cells[0].text.trim(),
    type: _type(cells[1].text),
    required: method
        ? cells[2].text.trim() == 'Yes'
        : !description.startsWith('Optional'),
    description: description,
  );
}

// `A, B and C` (a list of choices) is written `A or B or C`.
String _type(String text) => text
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceAll('Float number', 'Float')
    .replaceAll(', ', ' or ')
    .replaceAll(' and ', ' or ');

// What a method returns, from the sentences of its description that say
// so: "Returns True on success.", "On success, the sent Message is
// returned.", "Returns an Array of Update objects.", "... the edited
// Message is returned, otherwise True is returned."
String _returns(_PendingMethod method, Set<String> typeNames) {
  final found = <String>[];
  for (final paragraph in method.returnSentences) {
    final tokens = _tokens(paragraph, typeNames);
    for (final sentence in _sentences(tokens)) {
      final words = sentence.map((t) => t.text.toLowerCase()).join(' ');
      if (!words.contains('return')) {
        continue;
      }
      for (var i = 0; i < sentence.length; i++) {
        final token = sentence[i];
        final name = switch (token) {
          _Token(type: true) => token.text,
          _Token(text: 'True') => 'True',
          _Token(text: 'Int' || 'Integer') => 'Integer',
          _Token(text: 'String') => 'String',
          _Token(text: 'Boolean') => 'Boolean',
          _ => null,
        };
        if (name == null) {
          continue;
        }
        final arrayOf =
            i >= 2 &&
            sentence[i - 1].text.toLowerCase() == 'of' &&
            sentence[i - 2].text.toLowerCase() == 'array';
        final type = arrayOf ? 'Array of $name' : name;
        if (!found.contains(type)) {
          found.add(type);
        }
      }
    }
  }
  if (found.isEmpty) {
    throw FormatException('No return type found for ${method.name}');
  }
  return found.join(' or ');
}

final class _Token {
  _Token(this.text, {this.type = false});
  final String text;
  final bool type;
}

// The words of [paragraph], a link to an object being one token marked
// as a type.
List<_Token> _tokens(Element paragraph, Set<String> typeNames) {
  final tokens = <_Token>[];
  void walk(Node node) {
    if (node is Element && node.localName == 'a') {
      final text = node.text.trim();
      final href = node.attributes['href'] ?? '';
      if (typeNames.contains(text) && href.startsWith('#')) {
        tokens.add(_Token(text, type: true));
        return;
      }
    }
    if (node is Text) {
      for (final word in RegExp('[A-Za-z]+|[.;]').allMatches(node.text)) {
        tokens.add(_Token(word[0]!));
      }
      return;
    }
    node.nodes.forEach(walk);
  }

  walk(paragraph);
  return tokens;
}

Iterable<List<_Token>> _sentences(List<_Token> tokens) sync* {
  var start = 0;
  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i].text == '.' || tokens[i].text == ';') {
      yield tokens.sublist(start, i);
      start = i + 1;
    }
  }
  if (start < tokens.length) {
    yield tokens.sublist(start);
  }
}
