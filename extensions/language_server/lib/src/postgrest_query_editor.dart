import 'dart:io';

import 'package:dart_spring_language_server/src/completion.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';
import 'package:dart_spring_language_server/src/data_model.dart';
import 'package:dart_spring_language_server/src/diagnostics/problem.dart';
import 'package:dart_spring_language_server/src/index/project_files.dart';
import 'package:dart_spring_language_server/src/project_model.dart';
import 'package:dart_spring_language_server/src/query_places.dart';
import 'package:dart_spring_language_server/src/repository_scan.dart';
import 'package:dart_spring_language_server/src/symbols/source_range.dart';
import 'package:dart_spring_language_server/src/tokens/semantic_tokens.dart';
import 'package:dart_spring_language_server/src/tokens/spel_tokens.dart';
import 'package:spring_core_dart_generator/query_syntax.dart';

/// The name of the Supabase starter's query annotation, whose texts the
/// [PostgrestQueryEditor] reads.
const postgrestQueryAnnotation = 'PostgrestQuery';

// What each operator of the REST API does, for its hover and its proposal.
const _operators = {
  'eq': 'equals (`=`)',
  'neq': 'is not equal (`<>`)',
  'gt': 'is greater than (`>`)',
  'gte': 'is greater than or equal (`>=`)',
  'lt': 'is less than (`<`)',
  'lte': 'is less than or equal (`<=`)',
  'like': 'matches a pattern (`LIKE`), `*` standing for `%`',
  'ilike': 'matches a pattern in any case (`ILIKE`), `*` standing for `%`',
  'match': 'matches a POSIX regular expression (`~`)',
  'imatch': 'matches a POSIX regular expression in any case (`~*`)',
  'in': 'is one of a list (`IN`): `in.(1,2,3)`',
  'is': 'is `null`, `not_null`, `true`, `false` or `unknown` (`IS`)',
  'isdistinct': 'is not equal, a null being a value (`IS DISTINCT FROM`)',
  'fts': 'matches a full-text search, read by `to_tsquery` (`@@`)',
  'plfts': 'matches a full-text search, read by `plainto_tsquery` (`@@`)',
  'phfts': 'matches a full-text search, read by `phraseto_tsquery` (`@@`)',
  'wfts': 'matches a full-text search, read by `websearch_to_tsquery` (`@@`)',
  'cs': 'contains (`@>`): `cs.{a,b}`',
  'cd': 'is contained in (`<@`): `cd.{a,b}`',
  'ov': 'overlaps (`&&`): `ov.{a,b}`, `ov.[1,5]`',
  'sl': 'is strictly left of (`<<`)',
  'sr': 'is strictly right of (`>>`)',
  'nxr': 'does not extend to the right of (`&<`)',
  'nxl': 'does not extend to the left of (`&>`)',
  'adj': 'is adjacent to (`-|-`)',
  'not': 'negates the operator or the group after it (`NOT`)',
  'and': 'all of the conditions in brackets hold (`AND`)',
  'or': 'one of the conditions in brackets holds (`OR`)',
};

// The query parameters of the API a name may be, with what each says.
const _parameters = {
  'select':
      'the columns to read and the resources to embed: '
      '`select=id,title,section:sections(name)`',
  'order': 'the order of the rows: `order=year.desc.nullslast,title`',
  'limit': 'the most rows to read: `limit=20`, `limit=:size`',
  'offset': 'the rows to skip: `offset=:offset`',
  'or': 'the rows one of the conditions holds for: `or=(a.eq.1,b.gt.2)`',
  'and': 'the rows all of the conditions hold for: `and=(a.gt.1,a.lt.9)`',
};

// What `is` compares with.
const _isValues = ['null', 'not_null', 'true', 'false', 'unknown'];

// Where `order` puts a column and its nulls.
const _orderWords = ['asc', 'desc', 'nullsfirst', 'nullslast'];

// A value written as a number.
final _number = RegExp(r'^-?\d+(\.\d+)?$');

/// The editor support for the texts of `@PostgrestQuery` methods of
/// repositories (`spring_boot_starter_supabase`): the query parameters of
/// the REST API (`select=id,title&title=eq.:title&order=title.asc`), read
/// by the parser the build checks them with ([PostgrestQuerySource]), so
/// the editor and the build agree on what is a column, an operator or the
/// place of an argument.
///
/// - Colours: the API's parameters and operators as keywords, the columns
///   as properties, the embedded resources as classes, the places of the
///   arguments as variables, the SpEL of `:#{...}` as SpEL.
/// - Go to definition: from `:name` to the method's parameter, from a
///   column to its entity's field, from an embedded resource or
///   `#{#entityName}` to the entity class of its table.
/// - Hovers: a column's property, what an operator does.
/// - Completion: the columns where a column goes (the name of a filter,
///   `select`, `order`, a condition of `or` and `and`), the operators after
///   `column=`, the parameters after `:`, SpEL in `:#{`.
/// - Checks, in the build's words: the text's own mistakes and the
///   method's parameters ([PostgrestQuerySource.problemsFor]), and the
///   columns and resources the schema lacks ([postgrestSchemaProblems]):
///   the schema of the migrations of `lib/resources/` and of the package's
///   Supabase project ([SupabaseMigrations]), with the entities' own
///   columns.
///
/// The parameters and the SpEL are the [QueryPlaces] of the method; the
/// entities come from [DataModel]. A text with an escape (`\n`) or an
/// interpolation is not read: its offsets would not map back to the file.
final class PostgrestQueryEditor {
  /// An editor over [model].
  PostgrestQueryEditor(this.model) : _places = QueryPlaces(model);

  /// What the workspace knows.
  final ProjectModel model;

  final QueryPlaces _places;

  DataModel get _data => model.data;

  final _parsedTexts = Expando<Map<QueryString, PostgrestQuerySource>>(
    'PostgREST texts',
  );

  // The SQL of each package by its root, and the schema made of it with
  // the package's entities (the entities it was made with, the schema).
  final _scripts = <String, _SchemaScripts>{};
  final _schemas = <String, (String, DataSchema)>{};

  /// Forgets the SQL read from the disk: a migration may have changed. The
  /// scan calls it each time it runs.
  void forgetMigrations() {
    _scripts.clear();
    _schemas.clear();
  }

  // The `@PostgrestQuery` methods of [file], each with its repository.
  Iterable<(RepositoryClass, QueryMethod)> _methods(DartFile file) sync* {
    for (final repository in repositoriesIn(file)) {
      for (final method in repository.storeQueries) {
        if (annotationName(method.annotation) == postgrestQueryAnnotation) {
          yield (repository, method);
        }
      }
    }
  }

  PostgrestQuerySource _parsed(DartFile file, QueryString text) =>
      (_parsedTexts[file] ??= {})[text] ??= PostgrestQuerySource.parse(
        text.text,
      );

  /// Whether the literal whose contents start at [contentsOffset] is in
  /// the `@PostgrestQuery` of a repository method, read or not: the generic
  /// annotation-string handling then leaves it alone.
  bool covers(DartFile file, int contentsOffset) => _methods(file).any(
    (found) =>
        contentsOffset >= found.$2.annotation.offset &&
        contentsOffset < found.$2.annotation.end,
  );

  // The text at [offset] of [file], with its method and the offset in it.
  (RepositoryClass, QueryMethod, QueryString, int)? _at(
    DartFile file,
    int offset,
  ) {
    for (final (repository, method) in _methods(file)) {
      for (final text in method.texts) {
        if (text.textOffset(offset) case final at?) {
          return (repository, method, text, at);
        }
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // Colours
  // ---------------------------------------------------------------------

  /// Calls [add] with the file span and the semantic token type of each
  /// piece of every `@PostgrestQuery` text of [file], cut at the line ends.
  void tokens(DartFile file, AddToken add) {
    for (final (_, method) in _methods(file)) {
      for (final text in method.texts) {
        _colour(_parsed(file, text), (start, end, type, [modifiers = 0]) {
          for (final (from, to) in text.lineSpans(start, end)) {
            add(from, to, type);
          }
        });
      }
    }
  }

  static void _colour(PostgrestQuerySource source, AddToken put) {
    final text = source.text;
    for (final PostgrestToken(:kind, :start, :end) in source.tokens) {
      switch (kind) {
        case PostgrestTokenKind.parameter ||
            PostgrestTokenKind.operator ||
            PostgrestTokenKind.modifier ||
            PostgrestTokenKind.keyword:
          put(start, end, TokenType.keyword);
        case PostgrestTokenKind.column || PostgrestTokenKind.hint:
          put(start, end, TokenType.property);
        case PostgrestTokenKind.resource:
          put(start, end, TokenType.classType);
        case PostgrestTokenKind.alias || PostgrestTokenKind.placeholder:
          put(start, end, TokenType.variable);
        case PostgrestTokenKind.function:
          put(start, end, TokenType.method);
        case PostgrestTokenKind.cast:
          put(start, end, TokenType.type);
        case PostgrestTokenKind.jsonPath:
          final arrow = text.startsWith('->>', start) ? 3 : 2;
          put(start, start + arrow, TokenType.operator);
          put(start + arrow, end, TokenType.property);
        case PostgrestTokenKind.value:
          put(
            start,
            end,
            _number.hasMatch(text.substring(start, end))
                ? TokenType.number
                : TokenType.string,
          );
        case PostgrestTokenKind.string:
          put(start, end, TokenType.string);
        case PostgrestTokenKind.number:
          put(start, end, TokenType.number);
        case PostgrestTokenKind.expression || PostgrestTokenKind.template:
          // `:#{` or `#{`, the SpEL, then `}`.
          final (expression, open) = _expression(text, start, end);
          put(start, open, TokenType.keyword);
          spelTokens(expression, open, put);
          put(open + expression.length, end, TokenType.keyword);
        case PostgrestTokenKind.punctuation:
          break;
      }
    }
  }

  // The SpEL of the place or template from [start] to [end] of [text], and
  // where it starts: after `{`, up to the `}` that closes it.
  static (String, int) _expression(String text, int start, int end) {
    final open = text.indexOf('{', start) + 1;
    final close = end > open && text.codeUnitAt(end - 1) == 0x7D
        ? end - 1
        : end;
    return (text.substring(open, close), open);
  }

  // ---------------------------------------------------------------------
  // Checks
  // ---------------------------------------------------------------------

  /// The problems of the `@PostgrestQuery` methods of [file] (at [path]),
  /// as the build words them: the text's own mistakes and the method's
  /// parameters, invalid SpEL in a `:#{...}`, then the columns and
  /// resources the schema lacks.
  List<Problem> problems(DartFile file, String path) {
    final problems = <Problem>[];
    for (final (repository, method) in _methods(file)) {
      for (final text in method.texts) {
        _textProblems(file, path, repository, method, text, problems);
      }
    }
    return problems;
  }

  void _textProblems(
    DartFile file,
    String path,
    RepositoryClass repository,
    QueryMethod method,
    QueryString text,
    List<Problem> problems,
  ) {
    final source = _parsed(file, text);
    final where =
        '${repository.name}.${method.method.name.lexeme}: '
        '@$postgrestQueryAnnotation';
    void report((int, int) span, String message, {bool error = true}) =>
        problems.add(
          Problem(
            model.locations.rangeOf(file, span.$1, span.$2),
            message,
            error: error,
          ),
        );

    // A Pageable, a Sort, a Limit or a ScrollPosition is no argument of the
    // text (the build refuses it in its own words), so not one the text
    // leaves out.
    final parameters = [
      for (final parameter in method.parameters)
        if (!parameter.isSpecial) parameter,
    ];
    final names = [for (final parameter in parameters) parameter.name];
    final messages = source.problemsFor(where, names);
    // Where each problem is, in the order the build lists them: the text's
    // own mistakes, each `:name` that names no parameter, each parameter
    // left out. Should the build list others, they underline the text.
    final used = source.usedOf(names);
    final spans = <List<(int, int)>>[
      for (final problem in source.problems)
        [_span(text, problem.start, problem.end)],
      for (final name in source.names)
        if (!names.contains(name))
          [
            for (final place in source.placeholders)
              if (place.name == name) _span(text, place.start, place.end),
          ],
      for (final parameter in parameters)
        if (!used.contains(parameter.name))
          [(parameter.offset, parameter.offset + parameter.name.length)],
    ];
    for (final (index, message) in messages.indexed) {
      for (final span
          in spans.length == messages.length
              ? spans[index]
              : [_span(text, 0, text.text.length)]) {
        report(span, message);
      }
    }
    final expressions = <String>[];
    for (final place in source.placeholders) {
      if (place.expression == null) {
        continue;
      }
      final base = place.expressionStart;
      final expression = source.text.substring(base, place.end - 1);
      expressions.add(expression);
      _places.expressionProblems(
        file,
        path,
        method,
        expression,
        <String>{},
        (start, end, message, {error = true}) => report(
          _span(text, base + start, base + end),
          message,
          error: error,
        ),
      );
    }
    _places.cachedQueryProblems(file, path, method, expressions, problems);
    for (final problem in _schemaProblems(path, repository, source)) {
      report(
        _span(text, problem.start, problem.end),
        '$where ${problem.message}',
      );
    }
  }

  // The file span of `[start, end)` of [text]; an empty one is the
  // character before it, or the whole string when there is none.
  static (int, int) _span(QueryString text, int start, int end) =>
      text.span(start, end) ??
      (start > 0 ? text.span(start - 1, start) : null) ??
      (text.node.offset, text.node.end);

  // What [source], the text of a method of [repository] in the file
  // [path], names that the schema lacks, on the table of the repository's
  // entity, as the build checks it.
  List<PostgrestProblem> _schemaProblems(
    String path,
    RepositoryClass repository,
    PostgrestQuerySource source,
  ) {
    final entity = _entity(repository, path);
    final schema = entity == null ? null : _schema(path);
    if (entity == null || schema == null) {
      return const [];
    }
    final described = schema.entities(entity.name).firstOrNull;
    final table = described == null
        ? schema.table(entity.table ?? DataSchema.snakeCase(entity.name))
        : schema.tableOf(described);
    return table == null
        ? const []
        : postgrestSchemaProblems(source, schema, table.name);
  }

  // The schema the build checks the texts of the package of [path]
  // against: the SQL of the package and of its Supabase project, with the
  // columns of its entities. `null` when the application names its tables
  // and columns by a strategy of its own, which the editor cannot follow.
  DataSchema? _schema(String path) {
    final root = model.packages.packageRootOf(path);
    final entities = _entities(path, root);
    if (entities == null) {
      return null;
    }
    final signature = entities.map(_signature).join('\n');
    if (_schemas[root] case (final known, final schema)
        when known == signature) {
      return schema;
    }
    final scripts = _scripts[root] ??= _SchemaScripts.read(root, model.files);
    final schema = DataSchema.fromScripts(scripts.variants)
      ..reliable = scripts.reliable
      ..addEntities(entities);
    _schemas[root] = (signature, schema);
    return schema;
  }

  // The `@Table` classes of the package at [root] (seen from its file
  // [path]) as the build describes them to the schema: those of its source
  // and of its own metadata. One the editor cannot see whole is left out (a
  // column of a superclass it lacks would look like a typo); `null` when
  // the metadata leaves the names to a naming strategy of the
  // application's.
  List<EntityDescription>? _entities(String path, String root) {
    final metadata = model.metadataFor(path);
    final own = [
      for (final entity in metadata.entities)
        if (entity.package == metadata.packageName) entity,
    ];
    if (own.any(
      (entity) =>
          entity.table == null ||
          entity.properties.any((p) => p.kind == 'column' && p.column == null),
    )) {
      return null;
    }
    final names = {
      for (final entity in own) entity.className,
      for (final info in model.classes.allClasses)
        if (info.annotationNames.contains('Table') &&
            info.path.startsWith('$root/'))
          info.name,
    }.toList()..sort();
    return [
      for (final name in names)
        if (_data.entity(name, path) case final entity? when entity.complete)
          _description(entity),
    ];
  }

  // [entity] as the schema knows an entity: its table, and how each
  // property is stored.
  static EntityDescription _description(EntityView entity) => EntityDescription(
    entity.name,
    entity.path ?? entity.source ?? '',
    [
      for (final property in entity.properties)
        if (property.isMappedCollection)
          EntityProperty(
            property.name,
            EntityPropertyKind.collection,
            child: _childClass(property.type),
          )
        else if (property.isColumn)
          EntityProperty(
            property.name,
            EntityPropertyKind.column,
            column: property.column,
          ),
      for (final name in entity.transients)
        EntityProperty(name, EntityPropertyKind.transient),
    ],
    table: entity.table,
  );

  // What of [entity] makes the schema, to tell when it changed.
  static String _signature(EntityDescription entity) => [
    entity.className,
    entity.table,
    for (final property in entity.properties)
      [
        property.name,
        property.kind.name,
        property.column,
        property.child,
      ].join(':'),
  ].join(',');

  // The class a `@MappedCollection` of [type] holds: `C` of `List<C>`,
  // `Set<C>`, `Map<K, C>`, or the type itself.
  static String? _childClass(String type) {
    final open = type.indexOf('<');
    final close = type.lastIndexOf('>');
    final inner = open < 0 || close < open
        ? type
        : type.substring(open + 1, close).split(',').last;
    return RegExp(r'[A-Za-z_$][\w$]*').firstMatch(inner)?[0];
  }

  // ---------------------------------------------------------------------
  // Navigation and hovers
  // ---------------------------------------------------------------------

  /// Where go to definition leads from [offset] of [file]; `null` when
  /// [offset] is not in a `@PostgrestQuery` text, empty when it is but
  /// there is nothing to go to.
  List<SourceRange>? definition(DartFile file, String path, int offset) {
    final found = _at(file, offset);
    if (found == null) {
      return null;
    }
    final (repository, method, text, at) = found;
    final source = _parsed(file, text);
    final token = _tokenAt(source, at);
    if (token == null) {
      return const [];
    }
    switch (token.kind) {
      case PostgrestTokenKind.placeholder:
        return _places.parameterRanges(
          file,
          method,
          source.text.substring(token.start + 1, token.end),
        );
      case PostgrestTokenKind.expression:
        final (expression, open) = _expression(
          source.text,
          token.start,
          token.end,
        );
        return _places.expressionDefinition(
          file,
          method,
          expression,
          (at - open).clamp(0, expression.length),
          offset,
        );
      case PostgrestTokenKind.template:
        final entity = _entity(repository, path);
        return entity == null ? const [] : _data.locate(entity, path);
      case PostgrestTokenKind.column:
        final (_, property) = _column(repository, path, source, token);
        return property == null
            ? const []
            : _data.locateProperty(property, path);
      case PostgrestTokenKind.resource:
        final entity = _resource(repository, path, source, token);
        return entity == null ? const [] : _data.locate(entity, path);
      case _:
        return const [];
    }
  }

  /// The hover at [offset] of [file]; `null` when [offset] is not in a
  /// `@PostgrestQuery` text or has nothing to say.
  String? hover(DartFile file, String path, int offset) {
    final found = _at(file, offset);
    if (found == null) {
      return null;
    }
    final (repository, method, text, at) = found;
    final source = _parsed(file, text);
    final token = _tokenAt(source, at);
    if (token == null) {
      return null;
    }
    final written = source.text.substring(token.start, token.end);
    switch (token.kind) {
      case PostgrestTokenKind.placeholder:
        return _places.parameterText(method, written.substring(1));
      case PostgrestTokenKind.expression:
        final (expression, open) = _expression(
          source.text,
          token.start,
          token.end,
        );
        return _places.expressionHover(
          file,
          method,
          expression,
          (at - open).clamp(0, expression.length),
          offset,
        );
      case PostgrestTokenKind.template:
        final entity = _entity(repository, path);
        return entity == null
            ? "**$entityNameTemplate**: the table of the repository's entity"
            : '**$entityNameTemplate**: '
                  '`${entity.table ?? DataSchema.snakeCase(entity.name)}`, '
                  'the table of `${entity.name}`';
      case PostgrestTokenKind.column:
        final (entity, property) = _column(repository, path, source, token);
        return entity == null || property == null
            ? null
            : _data.describeProperty(entity, property);
      case PostgrestTokenKind.resource:
        final entity = _resource(repository, path, source, token);
        return entity == null ? null : _data.describe(entity);
      case PostgrestTokenKind.operator:
        final meaning = _operators[written];
        return meaning == null ? null : '**$written**: $meaning';
      case PostgrestTokenKind.parameter:
        final meaning = _parameters[written];
        return meaning == null ? null : '**$written**: $meaning';
      case _:
        return null;
    }
  }

  // The piece of [source] at [at], punctuation aside: the one that covers
  // it, else the one that ends there.
  static PostgrestToken? _tokenAt(PostgrestQuerySource source, int at) {
    PostgrestToken? ending;
    for (final token in source.tokens) {
      if (token.kind == PostgrestTokenKind.punctuation) {
        continue;
      }
      if (at >= token.start && at < token.end) {
        return token;
      }
      if (at == token.end) {
        ending = token;
      }
    }
    return ending;
  }

  // The entity of [repository], seen from the file [path].
  EntityView? _entity(RepositoryClass repository, String path) {
    final name = _data.entityOf(repository.declaration, path);
    return name == null ? null : _data.entity(name, path);
  }

  // The entity and the table of the resource at [labels] of [source] (the
  // labels `select` gives embedded resources, outermost first): the
  // repository's for none. A label `select` does not give is taken for the
  // name of a table.
  (EntityView?, String?) _target(
    RepositoryClass repository,
    String path,
    PostgrestQuerySource source,
    List<String> labels,
  ) {
    final root = _entity(repository, path);
    final rootTable = root == null
        ? null
        : root.table ?? DataSchema.snakeCase(root.name);
    var target = (root, rootTable);
    final parents = <String>[];
    for (final label in labels) {
      final resource = source.resources
          .where((r) => r.label == label && _samePath(r.path, parents))
          .firstOrNull;
      final name = resource?.name ?? label;
      target = name == entityNameTemplate
          ? (root, rootTable)
          : (_data.entityOfTable(name, path), name);
      parents.add(label);
    }
    return target;
  }

  // The entity of the column at [token] and the property stored in it, as
  // far as they are known.
  (EntityView?, PropertyView?) _column(
    RepositoryClass repository,
    String path,
    PostgrestQuerySource source,
    PostgrestToken token,
  ) {
    final column = source.columns
        .where((c) => c.start == token.start)
        .firstOrNull;
    if (column == null) {
      return (null, null);
    }
    final (entity, _) = _target(repository, path, source, column.path);
    return (entity, entity == null ? null : _property(entity, column.name));
  }

  // The entity of the table the resource at [token] stands for: one
  // `select` embeds, or one a filter, an order or a condition names by its
  // label.
  EntityView? _resource(
    RepositoryClass repository,
    String path,
    PostgrestQuerySource source,
    PostgrestToken token,
  ) {
    final embedded = source.resources
        .where((r) => r.start == token.start)
        .firstOrNull;
    if (embedded != null) {
      return _target(repository, path, source, [
        ...embedded.path,
        embedded.label,
      ]).$1;
    }
    final label = _unquote(source.text.substring(token.start, token.end));
    final columnPath = source.columns
        .map((c) => c.path)
        .where((p) => p.contains(label))
        .firstOrNull;
    return _target(
      repository,
      path,
      source,
      columnPath == null
          ? [label]
          : columnPath.sublist(0, columnPath.indexOf(label) + 1),
    ).$1;
  }

  // The property of [entity] stored in [column] (in any case).
  static PropertyView? _property(EntityView entity, String column) {
    final wanted = column.toLowerCase();
    for (final property in entity.properties) {
      final stored = property.column ?? DataSchema.snakeCase(property.name);
      if (stored.toLowerCase() == wanted ||
          property.name.toLowerCase() == wanted) {
        return property;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // Completion
  // ---------------------------------------------------------------------

  /// The proposals at [offset] of [file] inside a `@PostgrestQuery` text:
  /// the method's parameters after `:`, SpEL in `:#{`, the columns where a
  /// column goes (the name of a filter, with the API's query parameters,
  /// `select`, `order`, a condition of `or` and `and`), the operators after
  /// `column=`, the words after `is.` and after an ordered column. `null`
  /// when [offset] is not in such a text or nothing fits.
  CompletionResult? completion(DartFile file, String path, int offset) {
    final found = _at(file, offset);
    if (found == null) {
      return null;
    }
    final (repository, method, text, at) = found;
    final proposals = _proposals(
      file,
      path,
      repository,
      method,
      _parsed(file, text),
      text.text.substring(0, at),
    );
    return proposals == null
        ? null
        : CompletionResult(
            model.locations.rangeOf(file, offset - proposals.$1, offset),
            proposals.$2,
          );
  }

  // The proposals after [before], the text up to the cursor, each with the
  // length of the text before the cursor it replaces.
  (int, List<Completion>)? _proposals(
    DartFile file,
    String path,
    RepositoryClass repository,
    QueryMethod method,
    PostgrestQuerySource source,
    String before,
  ) {
    final open = before.lastIndexOf('#{');
    if (open >= 0 && closingBrace(before, open + 2) < 0) {
      return _places.expressionCompletion(
        file,
        method,
        before.substring(open + 2),
      );
    }
    // A `:` after a letter, a digit or a `:` is text, as the build reads it.
    final place = RegExp(r'(?<![A-Za-z0-9_:]):(\w*)$').firstMatch(before);
    if (place != null) {
      return (place[1]!.length, _places.parameterCompletions(method));
    }
    List<Completion> columns(List<String> labels) =>
        _columnCompletions(repository, path, source, labels);
    final pair = before.substring(_pairStart(before));
    final equals = pair.indexOf('=');
    if (equals < 0) {
      final key = RegExp(r'^((?:[\w$]+\.)*)([\w$]*)$').firstMatch(pair);
      return key == null
          ? null
          : (key[2]!.length, [...columns(_labels(key[1]!)), ..._names]);
    }
    final segments = pair.substring(0, equals).split('.');
    final labels = _labels(segments.take(segments.length - 1).join('.'));
    final value = pair.substring(equals + 1);
    return switch (segments.last) {
      'select' => _selectProposals(value, labels, columns),
      'order' => _orderProposals(value, labels, columns),
      'limit' || 'offset' || 'on_conflict' || 'columns' => null,
      'or' || 'and' => _conditionProposals(value, labels, columns),
      _ => _filterProposals(value),
    };
  }

  // In `select`: the columns of the resource embedded around the cursor.
  static (int, List<Completion>)? _selectProposals(
    String value,
    List<String> labels,
    List<Completion> Function(List<String>) columns,
  ) {
    final at = _selectColumn(value);
    if (at == null) {
      return null;
    }
    final (embedded, typed) = at;
    return (typed.length, columns([...labels, ...embedded]));
  }

  // In `order`: the columns, those of a resource in `name(`, and the words
  // after an ordered column.
  static (int, List<Completion>)? _orderProposals(
    String value,
    List<String> labels,
    List<Completion> Function(List<String>) columns,
  ) {
    final item = value.substring(value.lastIndexOf(',') + 1).trimLeft();
    if (RegExp(r'^[\w$]*$').hasMatch(item)) {
      return (item.length, columns(labels));
    }
    if (RegExp(r'^([\w$]+)\(\s*([\w$]*)$').firstMatch(item) case final m?) {
      return (m[2]!.length, columns([...labels, m[1]!]));
    }
    final word = RegExp(
      r'^[\w$"]+(?:\([^)]*\))?(?:->>?[\w$]+)*(?:\.[a-z]+)*\.([a-z]*)$',
    ).firstMatch(item);
    return word == null ? null : (word[1]!.length, _words(_orderWords));
  }

  // In a group of `or` / `and`: the columns where a condition starts, the
  // operators after `column.`, the words after `is.`.
  static (int, List<Completion>)? _conditionProposals(
    String value,
    List<String> labels,
    List<Completion> Function(List<String>) columns,
  ) {
    final condition = _openCondition(value);
    if (condition == null) {
      return null;
    }
    if (RegExp(
          r'^(?:not\.)?[\w$.]+?\.(?:not\.)?is\.([a-z_]*)$',
        ).firstMatch(condition)
        case final m?) {
      return (m[1]!.length, _words(_isValues));
    }
    final operator = RegExp(
      r'([\w$]+)(?:->>?[\w$]+)*\.(not\.)?([a-z]*)$',
    ).firstMatch(condition);
    if (operator != null &&
        operator[1] != 'not' &&
        !postgrestOperators.contains(operator[1])) {
      return (
        operator[3]!.length,
        _operatorCompletions(negatable: operator[2] == null),
      );
    }
    final column = RegExp(r'^(?:not\.)?([\w$]*)$').firstMatch(condition);
    return column == null ? null : (column[1]!.length, columns(labels));
  }

  // In the value of a filter: the operators, and the words after `is.`.
  static (int, List<Completion>)? _filterProposals(String value) {
    if (RegExp(r'^(?:not\.)?is\.([a-z_]*)$').firstMatch(value) case final m?) {
      return (m[1]!.length, _words(_isValues));
    }
    final operator = RegExp(r'^(not\.)?([a-z]*)$').firstMatch(value);
    return operator == null
        ? null
        : (
            operator[2]!.length,
            _operatorCompletions(negatable: operator[1] == null),
          );
  }

  // The columns of the resource at [labels]: the stored properties of its
  // entity, then the other columns the schema gives its table.
  List<Completion> _columnCompletions(
    RepositoryClass repository,
    String path,
    PostgrestQuerySource source,
    List<String> labels,
  ) {
    final (entity, table) = _target(repository, path, source, labels);
    final seen = <String>{};
    final result = <Completion>[];
    for (final property in entity?.columns ?? const <PropertyView>[]) {
      final column = property.column ?? DataSchema.snakeCase(property.name);
      if (seen.add(column.toLowerCase())) {
        result.add(
          Completion(
            column,
            detail: property.type,
            documentation:
                'stored property `${property.name}` of `${entity!.name}`',
          ),
        );
      }
    }
    final known = table == null ? null : _schema(path)?.table(table);
    for (final column in known?.columns ?? const <String>[]) {
      if (seen.add(column.toLowerCase())) {
        result.add(
          Completion(
            column,
            detail: 'column',
            documentation: 'column of `${known!.name}`',
          ),
        );
      }
    }
    return result;
  }

  // The query parameters of the API, for the name of a parameter.
  static final List<Completion> _names = [
    for (final MapEntry(:key, :value) in _parameters.entries)
      Completion(
        key,
        kind: 14,
        detail: 'query parameter',
        documentation: value,
      ),
  ];

  static List<Completion> _operatorCompletions({required bool negatable}) => [
    for (final operator in postgrestOperators)
      Completion(
        operator,
        kind: 24,
        detail: 'operator',
        documentation: _operators[operator],
      ),
    if (negatable)
      Completion(
        'not',
        kind: 24,
        detail: 'operator',
        documentation: _operators['not'],
      ),
  ];

  static List<Completion> _words(List<String> words) => [
    for (final word in words) Completion(word, kind: 14, detail: 'keyword'),
  ];

  // Where the parameter the end of [before] is in starts: after the last
  // `&` but one in quoted text inside brackets or in an expression, as the
  // build splits the text.
  static int _pairStart(String before) {
    var start = before.startsWith('?') ? 1 : 0;
    var depth = 0;
    var quoted = false;
    for (var i = start; i < before.length; i++) {
      final c = before[i];
      if (quoted) {
        if (c == r'\') {
          i++;
        } else if (c == '"') {
          quoted = false;
        }
        continue;
      }
      if (before.startsWith(':#{', i) || before.startsWith('#{', i)) {
        final close = closingBrace(before, i + (c == ':' ? 3 : 2));
        if (close < 0) {
          return start;
        }
        i = close;
        continue;
      }
      switch (c) {
        case '"' when depth > 0:
          quoted = true;
        case '(' || '{':
          depth++;
        case ')' || '}' when depth > 0:
          depth--;
        case '&':
          start = i + 1;
      }
    }
    return start;
  }

  // The labels of a key's resources ([prefix], `lines.` of
  // `lines.quantity`), without `not`.
  static List<String> _labels(String prefix) => [
    for (final segment in prefix.split('.'))
      if (segment.isNotEmpty && segment != 'not') _unquote(segment),
  ];

  // Where the cursor is in the value of `select` ([value], up to the
  // cursor): the labels of the resources embedded around it, and what is
  // typed of a column; `null` where no column goes.
  static (List<String>, String)? _selectColumn(String value) {
    final labels = <String>[];
    var itemStart = 0;
    for (var i = 0; i < value.length; i++) {
      final c = value[i];
      if (c == '"') {
        final close = value.indexOf('"', i + 1);
        if (close < 0) {
          return null;
        }
        i = close;
        continue;
      }
      if (value.startsWith('#{', i)) {
        final close = closingBrace(value, i + 2);
        if (close < 0) {
          return null;
        }
        i = close;
        continue;
      }
      switch (c) {
        case '(':
          labels.add(_label(value.substring(itemStart, i)));
          itemStart = i + 1;
        case ')':
          if (labels.isNotEmpty) {
            labels.removeLast();
          }
        case ',':
          itemStart = i + 1;
      }
    }
    final typed = RegExp(
      r'^\s*(?:\.\.\.)?(?:[\w$]+:)?([\w$]*)$',
    ).firstMatch(value.substring(itemStart));
    return typed == null ? null : (labels, typed[1]!);
  }

  // The label of the resource an item of `select` embeds ([item], the text
  // before its `(`): its alias, else its name, without its `!` hints.
  static String _label(String item) {
    var text = item.trim();
    if (text.startsWith('...')) {
      text = text.substring(3);
    }
    final hint = text.indexOf('!');
    if (hint >= 0) {
      text = text.substring(0, hint);
    }
    final colon = text.indexOf(':');
    return _unquote(
      colon > 0 && !text.startsWith('::', colon)
          ? text.substring(0, colon)
          : text,
    );
  }

  // The condition of a group of `or` / `and` that the end of [value] is
  // in: the text after the innermost group's `(` or its last `,`; `null`
  // outside a group, in a list or in quoted text.
  static String? _openCondition(String value) {
    // Each open bracket: whether it is a group, and where its current item
    // starts.
    final open = <(bool, int)>[];
    var quoted = false;
    for (var i = 0; i < value.length; i++) {
      final c = value[i];
      if (quoted) {
        if (c == r'\') {
          i++;
        } else if (c == '"') {
          quoted = false;
        }
        continue;
      }
      if (value.startsWith(':#{', i) || value.startsWith('#{', i)) {
        final close = closingBrace(value, i + (c == ':' ? 3 : 2));
        if (close < 0) {
          return null;
        }
        i = close;
        continue;
      }
      switch (c) {
        case '"' when open.isNotEmpty:
          quoted = true;
        case '(' || '{':
          final head = value
              .substring(open.isEmpty ? 0 : open.last.$2, i)
              .trim();
          open.add((
            c == '(' &&
                (head.isEmpty || RegExp(r'^(not\.)?(and|or)$').hasMatch(head)),
            i + 1,
          ));
        case ')' || '}':
          if (open.isNotEmpty) {
            open.removeLast();
          }
        case ',' when open.isNotEmpty:
          open[open.length - 1] = (open.last.$1, i + 1);
      }
    }
    if (quoted || open.isEmpty || !open.last.$1) {
      return null;
    }
    return value.substring(open.last.$2).trimLeft();
  }

  static String _unquote(String name) =>
      name.length >= 2 && name.startsWith('"') && name.endsWith('"')
      ? name.substring(1, name.length - 1)
      : name;

  static bool _samePath(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

// The SQL the build reads the schema of a package from, in the order it
// runs: the migrations and init scripts among the files of its
// `lib/resources/` ([SchemaSources]), then the migrations of its Supabase
// project ([SupabaseMigrations]).
final class _SchemaScripts {
  _SchemaScripts(this.variants, {required this.reliable});

  // The scripts of the package at [root], the open documents' unsaved text
  // first.
  factory _SchemaScripts.read(String root, ProjectFiles files) {
    final sources = SchemaSources.find(_resources(root, files));
    return _SchemaScripts([
      ...sources.variants,
      ...SupabaseMigrations.find(Directory(root).uri),
    ], reliable: sources.reliable);
  }

  // The alternatives the schema may come from, each its scripts in order.
  final List<List<String>> variants;

  // Whether every location the settings name is among the files read.
  final bool reliable;

  static final _schemaFile = RegExp(r'\.(sql|ya?ml|properties)$');

  // The files below `lib/resources/` of the package at [root] that may say
  // its schema (SQL, and the settings that place it), by their path below
  // that directory; a directory that cannot be listed adds none.
  static Map<String, String> _resources(String root, ProjectFiles files) {
    final directory = Directory('$root/lib/resources');
    final result = <String, String>{};
    try {
      if (!directory.existsSync()) {
        return result;
      }
      for (final entity in directory.listSync(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File || !_schemaFile.hasMatch(entity.path)) {
          continue;
        }
        if (files.textOf(entity.path) case final text?) {
          final relative = entity.path.substring(directory.path.length + 1);
          result[relative.replaceAll(r'\', '/')] = text;
        }
      }
    } on FileSystemException {
      return result;
    }
    return result;
  }
}
