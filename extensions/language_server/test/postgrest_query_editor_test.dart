// The texts of `@PostgrestQuery` methods of a repository (the Supabase
// starter's queries of the REST API): colours, navigation, hovers,
// completion, and the build's checks in its words, against the schema of
// the package's Supabase project.
import 'dart:io';

import 'package:dart_spring_language_server/src/workspace.dart';
import 'package:test/test.dart';

import 'support/data_fixture.dart';
import 'support/editor_fixture.dart';

// Three `@PostgrestQuery` methods over the shop's books: an argument and an
// embedded resource, SpEL, the entity's own table.
const _queries = '''
abstract interface class BookQueries implements DataRepository<Book, int> {
  @PostgrestQuery(
    'select=id,title,author:authors!author(name)'
    '&title=eq.:title&order=year.desc',
  )
  Future<List<Book>> titled(String title);

  @PostgrestQuery('title=eq.:#{#book.title}&limit=10')
  Future<List<Book>> likeBook(Book book);

  @PostgrestQuery('select=*,parent:#{#entityName}(title)&year=gt.:year')
  Future<List<Book>> since(int year);
}
''';

const _source = '$dataShopSource$_queries';

// The shop plus a repository with the given methods.
String _repository(String methods) =>
    '''
$dataShopSource
abstract interface class CaseQueries implements DataRepository<Book, int> {
$methods
}
''';

// A `@PostgrestQuery` method with [query] and the parameters
// (String title, int year).
String _query(String query) =>
    "@PostgrestQuery('$query')\n"
    '  Future<List<Book>> a(String title, int year);';

// The zero-based line of [marker] in [text].
int _line(String text, String marker) =>
    '\n'.allMatches(text.substring(0, at(text, marker))).length;

// Where [marker] is in `lib/shop.dart` of [text], as the tests write the
// places go to definition leads to.
String _place(String text, String marker) {
  final offset = at(text, marker);
  final column = offset - text.substring(0, offset).lastIndexOf('\n') - 1;
  return 'shop.dart:${_line(text, marker)}:$column';
}

// The text [problem] underlines in [text].
String _underlined(String text, Problem problem) => text
    .split('\n')[problem.range.startLine]
    .substring(problem.range.startColumn, problem.range.endColumn);

void main() {
  late EditorFixture fixture;
  late String path;

  setUp(() {
    (fixture, path) = dataFixture(source: _source);
  });
  tearDown(() => fixture.dispose());

  group('colours', () {
    String? colourAt(String marker) {
      final offset = at(_source, marker);
      final position = fixture.workspace
          .file(path)!
          .lineInfo
          .getLocation(offset);
      for (final token in fixture.workspace.semanticTokens(path)) {
        if (token.line == position.lineNumber - 1 &&
            token.column <= position.columnNumber - 1 &&
            position.columnNumber - 1 < token.column + token.length) {
          return token.type.legendName;
        }
      }
      return null;
    }

    test('parameters, columns, resources, operators and arguments', () {
      expect(colourAt('|select=id,title'), 'keyword');
      expect(colourAt('select=|id,title'), 'property');
      expect(colourAt('|author:authors'), 'variable'); // the alias
      expect(colourAt('author:|authors'), 'class');
      expect(colourAt('authors!|author('), 'property'); // the hint
      expect(colourAt('!author(|name)'), 'property');
      // the second literal of the text, on a line of its own
      expect(colourAt('&title=|eq.:title'), 'keyword');
      expect(colourAt('&title=eq.|:title'), 'variable');
      expect(colourAt('&|order=year'), 'keyword');
      expect(colourAt('order=|year.desc'), 'property');
      expect(colourAt('order=year.|desc'), 'keyword');
      expect(colourAt('&limit=|10'), 'number');
    });

    test('SpEL inside :#{...} and the table in #{#entityName}', () {
      expect(colourAt('eq.|:#{#book.title}'), 'keyword');
      expect(colourAt('eq.:#{|#book.title}'), 'variable');
      expect(colourAt('eq.:#{#book.|title}'), 'property');
      expect(colourAt('parent:|#{#entityName}'), 'keyword');
      expect(colourAt('#{|#entityName}'), 'variable');
      expect(colourAt('gt.|:year'), 'variable');
    });
  });

  group('go to definition', () {
    List<String> go(String marker) => [
      for (final r in fixture.workspace.definition(path, at(_source, marker)))
        '${r.path.split('/').last}:${r.startLine}:${r.startColumn}',
    ];

    test(':name goes to the parameter of the method', () {
      expect(go('eq.|:title'), [_place(_source, 'titled(String |title)')]);
      expect(go('gt.:|year'), [_place(_source, 'since(int |year)')]);
    });

    test('#book in SpEL goes to the parameter', () {
      expect(
        go('eq.:#{|#book.title}').single,
        startsWith('shop.dart:${_line(_source, 'likeBook(Book book)')}:'),
      );
    });

    test('a column goes to the field, in an embedded resource too', () {
      expect(
        go('select=id,|title').single,
        startsWith('shop.dart:${_line(_source, '  String title;')}:'),
      );
      expect(
        go('!author(|name)').single,
        startsWith('shop.dart:${_line(_source, '  String name;')}:'),
      );
    });

    test('a resource and #{#entityName} go to the entity class', () {
      expect(go('author:|authors'), [_place(_source, 'class |Author {')]);
      expect(go('#{#entity|Name}'), [_place(_source, 'class |Book {')]);
    });
  });

  group('hovers', () {
    String? hover(String marker) =>
        fixture.workspace.hover(path, at(_source, marker));

    test('a column: its property, column and type', () {
      final text = hover('select=id,|title')!;
      expect(text, contains('**Book.title**'));
      expect(text, contains('column `title`'));
      expect(hover('!author(|name)'), contains('**Author.name**'));
    });

    test('an operator and a parameter of the API say what they do', () {
      expect(hover('&title=|eq.:title'), '**eq**: equals (`=`)');
      expect(hover('|select=id'), startsWith('**select**: the columns'));
    });

    test('an argument, a resource and the table of the entity', () {
      expect(
        hover('eq.|:title'),
        allOf(contains('String title'), contains('titled')),
      );
      expect(hover('author:|authors'), contains('**Author**'));
      expect(
        hover('#{#entity|Name}'),
        '**#{#entityName}**: `books`, the table of `Book`',
      );
    });
  });

  group('checks', () {
    List<Problem> problems(String methods) {
      final (other, otherPath) = dataFixture(source: _repository(methods));
      addTearDown(other.dispose);
      return other.workspace.problems(otherPath);
    }

    test('the texts of the shop have no problem', () {
      expect(problemsOf(fixture.workspace, path), isEmpty);
    });

    test('an argument where no value goes, in the words of the build', () {
      const methods =
          "@PostgrestQuery('title=:title')\n"
          '  Future<List<Book>> bare(String title);';
      final problem = problems(methods).single;
      expect(problem.error, isTrue);
      expect(
        problem.message,
        'CaseQueries.bare: @PostgrestQuery puts :title where no value goes: '
        'an argument is the value after an operator (title=eq.:title) or '
        'after the wildcards of a like or a match (title=ilike.*:q*, '
        'title=imatch.^:q), an item of a list (id=in.(:ids)), or the limit '
        'or the offset',
      );
      expect(_underlined(_repository(methods), problem), ':title');
    });

    test('a :name that is no parameter, and the parameter left out', () {
      const methods =
          "@PostgrestQuery('title=eq.:titel')\n"
          '  Future<List<Book>> typo(String title);';
      final found = problems(methods);
      expect(found, hasLength(2));
      expect(
        found[0].message,
        'CaseQueries.typo: @PostgrestQuery names :titel, which is no '
        'parameter of the method (its parameters: title)',
      );
      expect(
        found[1].message,
        "CaseQueries.typo: @PostgrestQuery leaves out the parameter 'title': "
        'write :title where its value goes, or remove the parameter',
      );
      expect([for (final p in found) p.error], [isTrue, isTrue]);
      expect(_underlined(_repository(methods), found[0]), ':titel');
      expect(_underlined(_repository(methods), found[1]), 'title');
    });

    test('a Limit is no argument of the text, nor left out', () {
      const methods =
          "@PostgrestQuery('title=eq.:title&order=year.desc')\n"
          '  Future<List<Book>> latest(String title, Limit limit);\n'
          "  @PostgrestQuery('order=year&year=gt.:limit')\n"
          '  Future<List<Book>> capped(Limit limit);';
      final found = problems(methods);
      expect(found, hasLength(1));
      expect(
        found.single.message,
        'CaseQueries.capped: @PostgrestQuery names :limit, which is no '
        'parameter of the method (it has none)',
      );
    });

    test('a ScrollPosition is no argument of the text, nor left out', () {
      const methods =
          "@PostgrestQuery('title=eq.:title&order=year.desc&limit=:size')\n"
          '  Future<Window<Book>> feed(\n'
          '    String title,\n'
          '    int size,\n'
          '    ScrollPosition position,\n'
          '  );\n'
          "  @PostgrestQuery('order=year&year=gt.:position')\n"
          '  Future<Window<Book>> named(KeysetScrollPosition position);';
      final found = problems(methods);
      expect(found, hasLength(1));
      expect(
        found.single.message,
        'CaseQueries.named: @PostgrestQuery names :position, which is no '
        'parameter of the method (it has none)',
      );
    });

    test('SpEL in :#{...}: an unknown variable', () {
      final texts = [
        for (final p in problems(
          "@PostgrestQuery('title=eq.:#{#bok.title}')\n"
          '  Future<List<Book>> a(Book book);',
        ))
          p.message,
      ];
      expect(texts, anyElement(contains("Unknown variable '#bok'")));
      expect(texts, anyElement(contains("Did you mean '#book'?")));
    });

    test('without migrations, only a name close to a column of the entity', () {
      final texts = [
        for (final p in problems(
          "@PostgrestQuery('select=titel,price&year=gt.:year')\n"
          '  Future<List<Book>> a(int year);',
        ))
          p.message,
      ];
      expect(texts, hasLength(1));
      expect(
        texts.single,
        'CaseQueries.a: @PostgrestQuery names the column titel, which books '
        "does not have; did you mean 'title'?",
      );
    });

    test("the migrations of the package's Supabase project know the tables "
        'and their columns', () {
      final text = _repository(
        "@PostgrestQuery('select=price,rating,authorz(name)')\n"
        '  Future<List<Book>> a();',
      );
      final (other, otherPath) = dataFixture(source: text);
      addTearDown(other.dispose);
      // Without them, a column may be one the entities do not map.
      expect(other.workspace.problems(otherPath), isEmpty);

      // The project beside the package, as `supabase init` writes it.
      void write(String relative, String content) =>
          File('${other.root.path}/$relative')
            ..createSync(recursive: true)
            ..writeAsStringSync(content);
      write('supabase/config.toml', 'project_id = "app"\n');
      write(
        'supabase/migrations/20260101000000_shop.sql',
        'create table authors (id bigint primary key, name text);\n'
            'create table books (id bigint primary key, title text, '
            'year int, in_stock boolean, author bigint references authors);\n',
      );
      write(
        'supabase/migrations/20260102000000_rating.sql',
        'alter table books add column rating int;\n',
      );
      other.workspace.refresh(force: true);

      final found = other.workspace.problems(otherPath);
      expect(found, hasLength(2));
      expect(
        found[0].message,
        'CaseQueries.a: @PostgrestQuery embeds authorz, which is no table or '
        "view the migrations create; did you mean 'authors'?",
      );
      expect(
        found[1].message,
        'CaseQueries.a: @PostgrestQuery names the column price, which books '
        'does not have',
      );
      expect(_underlined(text, found[0]), 'authorz');
      expect(_underlined(text, found[1]), 'price');
      // and the columns they add are proposed after the entity's
      final labels = [
        for (final item
            in other.workspace
                .completion(otherPath, at(text, 'select=|'))!
                .items)
          item.label,
      ];
      expect(labels, containsAll(['title', 'in_stock', 'rating']));
    });

    test('the migrations of lib/resources count too', () {
      final text = _repository(
        "@PostgrestQuery('select=title,price')\n  Future<List<Book>> a();",
      );
      final (other, otherPath) = dataFixture(source: text);
      addTearDown(other.dispose);
      expect(other.workspace.problems(otherPath), isEmpty);
      other.open(
        'lib/resources/db/migration/V1__shop.sql',
        'create table books (id bigint primary key, title text, year int, '
            'in_stock boolean, author bigint);\n',
      );
      final found = other.workspace.problems(otherPath);
      expect(found, hasLength(1));
      expect(
        found.single.message,
        'CaseQueries.a: @PostgrestQuery names the column price, which books '
        'does not have',
      );
      expect(_underlined(text, found.single), 'price');
    });
  });

  group('completion', () {
    List<String> complete(String query, String marker) {
      final text = _repository(_query(query));
      final (other, otherPath) = dataFixture(source: text);
      addTearDown(other.dispose);
      final result = other.workspace.completion(otherPath, at(text, marker));
      return [for (final item in result?.items ?? <Completion>[]) item.label];
    }

    test('the operators after column=, the words after is.', () {
      expect(
        complete('title=', 'title=|'),
        containsAll(['eq', 'neq', 'in', 'is', 'like', 'fts', 'not']),
      );
      expect(
        complete('title=not.', 'title=not.|'),
        allOf(contains('eq'), isNot(contains('not'))),
      );
      expect(complete('title=is.', 'title=is.|'), [
        'null',
        'not_null',
        'true',
        'false',
        'unknown',
      ]);
    });

    test('the stored columns of the entity where a column goes', () {
      final select = complete('select=', 'select=|');
      expect(select, containsAll(['id', 'title', 'year', 'in_stock']));
      expect(select, isNot(contains('inStock'))); // the column, not the field
      expect(select, isNot(contains('cache'))); // @Transient
      expect(select, isNot(contains('notes'))); // @MappedCollection
      expect(complete('select=id,ti', 'select=id,ti|'), contains('title'));
      expect(complete('order=', 'order=|'), contains('year'));
      expect(complete('or=(', 'or=(|'), contains('title'));
    });

    test('the columns of an embedded resource', () {
      expect(complete('select=id,author:authors(', 'authors(|'), [
        'id',
        'name',
      ]);
    });

    test('the words after an ordered column, operators in a condition', () {
      expect(complete('order=year.', 'order=year.|'), [
        'asc',
        'desc',
        'nullsfirst',
        'nullslast',
      ]);
      expect(complete('or=(year.gt.1,title.', ',title.|'), contains('eq'));
    });

    test('the method parameters after :', () {
      expect(complete('title=eq.:', 'eq.:|'), ['title', 'year']);
      expect(complete('title=eq.:ti', 'eq.:ti|'), ['title', 'year']);
    });

    test('the names of filters and the parameters of the API after &', () {
      expect(
        complete('title=eq.:title&', 'title&|'),
        containsAll(['id', 'title', 'select', 'order', 'limit', 'offset']),
      );
    });

    test('in :#{ the parameters as #name', () {
      expect(
        complete('title=eq.:#{#', 'eq.:#{#|'),
        containsAll(['title', 'year', 'root', 'entityName']),
      );
    });

    test('nothing where a number goes or outside a text', () {
      expect(complete('limit=', 'limit=|'), isEmpty);
      expect(
        fixture.workspace.completion(path, at(_source, 'class BookQu|eries')),
        isNull,
      );
    });
  });
}
