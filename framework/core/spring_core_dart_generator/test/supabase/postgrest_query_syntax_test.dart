// The build's reading of a @PostgrestQuery text: its pieces (the editor's
// colours), the columns and resources it names with where they belong, its
// mistakes with where they are, and what it names that the migrations do
// not have.
import 'package:spring_core_dart_generator/src/data/data_schema.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_query_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_update_syntax.dart';
import 'package:test/test.dart';

List<String> _tokens(String text) => [
  for (final token in PostgrestQuerySource.parse(text).tokens)
    if (token.kind != PostgrestTokenKind.punctuation)
      '${token.kind.name}:${text.substring(token.start, token.end)}',
];

List<String> _columns(String text) => [
  for (final column in PostgrestQuerySource.parse(text).columns)
    '${[...column.path, column.name].join('.')} ${column.use.name}',
];

List<String> _problems(String text) => [
  for (final problem in PostgrestQuerySource.parse(text).problems)
    '${problem.message} @${text.substring(problem.start, problem.end)}',
];

List<String> _schemaProblems(
  String text,
  DataSchema schema, {
  String table = 'books',
}) => [
  for (final problem in postgrestSchemaProblems(
    PostgrestQuerySource.parse(text),
    schema,
    table,
  ))
    problem.message,
];

DataSchema _migrations(String sql) => DataSchema.fromScripts([
  [sql],
]);

String _missing(String column, String table, [String? near]) =>
    'names the column $column, which $table does not have'
    '${near == null ? '' : "; did you mean '$near'?"}';

String _misplaced(String shown) =>
    'puts $shown where no value goes: an argument is the value after an '
    'operator (title=eq.:title) or after the wildcards of a like or a match '
    '(title=ilike.*:q*, title=imatch.^:q), an item of a list (id=in.(:ids)), '
    'or the limit or the offset @$shown';

String _inKey(String shown) =>
    'puts $shown in the name of a parameter, where a column goes: a '
    'parameter is a value (of a filter, limit, offset) @$shown';

const _books = r'''
create table public.books (id bigint primary key, title text, year int,
  data jsonb, section_id bigint references sections);
create table sections (id bigint primary key, name text);
create or replace function rating(books) returns int
language sql as $$ select 1; $$;
''';

void main() {
  group('pieces', () {
    test('select: columns, aliases, an embedded resource with its hint', () {
      expect(
        _tokens('select=id,title:name,section:sections!section_id(name)'),
        [
          'parameter:select',
          'column:id',
          'alias:title',
          'column:name',
          'alias:section',
          'resource:sections',
          'hint:section_id',
          'column:name',
        ],
      );
    });

    test('filters: operators, modifiers, keywords, values, places', () {
      expect(
        _tokens(
          'or=(year.gt.:year,title.is.null)&body=fts(english).:words'
          '&data->>kind=eq.x&id=not.in.(1,2)&title=eq.:#{#t.trim()}',
        ),
        [
          'parameter:or',
          'column:year',
          'operator:gt',
          'placeholder::year',
          'column:title',
          'operator:is',
          'keyword:null',
          'column:body',
          'operator:fts',
          'modifier:english',
          'placeholder::words',
          'column:data',
          'jsonPath:->>kind',
          'operator:eq',
          'value:x',
          'column:id',
          'operator:not',
          'operator:in',
          'value:1',
          'value:2',
          'column:title',
          'operator:eq',
          'expression::#{#t.trim()}',
        ],
      );
    });

    test('order, limit, aggregates and the entity table', () {
      expect(
        _tokens(
          'select=count(),price.sum(),parent:#{#entityName}(*)'
          '&order=year.desc.nullslast&limit=10',
        ),
        [
          'parameter:select',
          'function:count',
          'column:price',
          'function:sum',
          'alias:parent',
          'template:#{#entityName}',
          'parameter:order',
          'column:year',
          'keyword:desc',
          'keyword:nullslast',
          'parameter:limit',
          'number:10',
        ],
      );
    });
  });

  test('columns are named with the resource they belong to and what the '
      'text does with them', () {
    expect(
      _columns(
        'select=id,section:sections(name)&section.name=eq.x'
        '&order=year.asc&data->>kind=eq.y',
      ),
      [
        'id selected',
        'section.name selected',
        'section.name filtered',
        'year ordered',
        'data filtered',
      ],
    );
    final resource = PostgrestQuerySource.parse(
      'select=section:sections!section_id(name)',
    ).resources.single;
    expect(resource.name, 'sections');
    expect(resource.label, 'section');
    expect(resource.hints, ['section_id']);
  });

  group('mistakes, with where they are', () {
    test('an operator the API does not have, an order it does not know, a '
        'limit that is no number', () {
      const operator =
          'uses the operator eqq, which the REST API does not have: did you '
          'mean eq? @eqq';
      const order =
          'orders by title "sideways", which the REST API does not know: asc, '
          'desc, nullsfirst or nullslast @sideways';
      expect(_problems('title=eqq.x&order=title.sideways&limit=ten'), [
        operator,
        order,
        'gives limit "ten", not a number of rows @ten',
      ]);
    });

    test('an argument where no value goes, in select, in a key', () {
      const inSelect =
          'puts :c in select, which names columns: a parameter is a value (of '
          'a filter, limit, offset) @:c';
      expect(_problems('year=:year&select=:c&:k=eq.1'), [
        _misplaced(':year'),
        inSelect,
        _inKey(':k'),
      ]);
    });

    test('the wildcards of like or the ^ of match before a place, in the '
        'value of a filter only', () {
      expect(
        _problems('title=ilike.*:a*&year=like.%:b&data=imatch.^:c'),
        isEmpty,
      );
      expect(
        _problems(
          'title=eq.*:a&year=imatch.*:b&data=ilike.^:c'
          '&or=(title.ilike.*:d*)&id=like(any).{*:e}',
        ),
        [
          _misplaced(':a'),
          _misplaced(':b'),
          _misplaced(':c'),
          _misplaced(':d'),
          _misplaced(':e'),
        ],
      );
    });

    test('an alias before the entity table is no place', () {
      expect(_problems('select=*,parent:#{#entityName}(*)'), isEmpty);
    });

    test('an expression in a key is shown once closed', () {
      expect(_problems(':#{#k}=eq.1'), [_inKey(':#{#k}')]);
    });
  });

  group('against the migrations', () {
    test('a column a created table lacks, with the close one', () {
      expect(
        _schemaProblems('select=titel,yeer&id=eq.1', _migrations(_books)),
        [
          _missing('titel', 'books', 'title'),
          _missing('yeer', 'books', 'year'),
        ],
      );
    });

    test('a column far from any is a mistake on a created table', () {
      expect(_schemaProblems('select=isbn', _migrations(_books)), [
        _missing('isbn', 'books'),
      ]);
    });

    test('a function the migrations create is a column of any table', () {
      expect(
        _schemaProblems('select=title,rating', _migrations(_books)),
        isEmpty,
      );
    });

    test('columns of an embedded resource are those of its table; a '
        'resource no migration creates is a mistake', () {
      final schema = _migrations(_books);
      expect(_schemaProblems('select=section:sections(nam)', schema), [
        _missing('nam', 'sections', 'name'),
      ]);
      const embeds =
          'embeds sectionz, which is no table or view the migrations create; '
          "did you mean 'sections'?";
      expect(_schemaProblems('select=sectionz(name)', schema), [embeds]);
    });

    test('the entity table is the repository table', () {
      expect(
        _schemaProblems(
          'select=*,parent:#{#entityName}(titel)',
          _migrations(_books),
        ),
        [_missing('titel', 'books', 'title')],
      );
    });

    test('nothing when the schema cannot tell: a migration not read; on a '
        'table no migration creates, only a close name', () {
      final unread = _migrations(_books)..reliable = false;
      expect(_schemaProblems('select=titel', unread), isEmpty);
      final entitiesOnly = DataSchema()
        ..addEntities([
          const EntityDescription(
            'Book',
            'package:app/book.dart',
            [EntityProperty('title', EntityPropertyKind.column)],
            table: 'books',
          ),
        ]);
      expect(_schemaProblems('select=isbn', entitiesOnly), isEmpty);
      expect(_schemaProblems('select=titel', entitiesOnly), [
        _missing('titel', 'books', 'title'),
      ]);
    });
  });

  group('the keys and the filters', () {
    test('the keys are those of the text, in order; the filters are the '
        'keys that are no order, window or embedded parameter', () {
      final source = PostgrestQuerySource.parse(
        'select=title,chapters(number)&done=is.true&chapters.order=number'
        '&not.or=(a.eq.1,b.eq.2)&order=id.asc&limit=10&offset=5',
      );
      expect(source.keys, [
        'select',
        'done',
        'chapters.order',
        'not.or',
        'order',
        'limit',
        'offset',
      ]);
      expect(source.filters, ['done', 'not.or']);
      expect(
        PostgrestQuerySource.parse('order=id.asc&limit=1').filters,
        isEmpty,
      );
    });

    test('a parameter used by another text is not left out', () {
      final source = PostgrestQuerySource.parse('id=eq.:id');
      expect(
        source.problemsFor('N.m: @PostgrestQuery', ['id', 'done']).single,
        "N.m: @PostgrestQuery leaves out the parameter 'done': write :done "
        'where its value goes, or remove the parameter',
      );
      expect(
        source.problemsFor(
          'N.m: @PostgrestQuery',
          ['id', 'done'],
          usedElsewhere: {'done'},
        ),
        isEmpty,
      );
    });
  });

  group('a @PostgrestUpdate text', () {
    test('a JSON object: its columns, their parameters, its expressions', () {
      final change = PostgrestUpdateSource.parse(
        '{"done": true, "title": :title, "updated_at": :#{#now}, '
        '"settings": {"theme": "dark"}}',
      );
      expect(change.problems, isEmpty);
      expect(change.object, isNull);
      expect(
        [for (final c in change.columns) c.name],
        [
          'done',
          'title',
          'updated_at',
          'settings',
        ],
      );
      expect(
        [for (final c in change.columns) c.parameter],
        [
          null,
          'title',
          null,
          null,
        ],
      );
      expect(change.expressions, ['#now']);
      expect(change.names, {'title'});
      expect(change.usedOf(['id', 'title', 'now']), {'title', 'now'});
      expect(change.usedOf(['id', 'title']).contains('id'), isFalse);
    });

    test('one parameter is the whole change', () {
      final change = PostgrestUpdateSource.parse(':patch');
      expect(change.problems, isEmpty);
      expect(change.object, 'patch');
      expect(change.columns, isEmpty);
      expect(change.names, {'patch'});
    });

    test('#p0 and #a0 name a parameter by its place', () {
      final change = PostgrestUpdateSource.parse('{"title": :#{#p1.trim()}}');
      expect(change.usedOf(['id', 'title']), {'title'});
    });

    test('its mistakes, a sentence each', () {
      List<String> problems(String text) =>
          PostgrestUpdateSource.parse(text).problems;
      expect(problems('').single, startsWith('has no text'));
      expect(problems(':#{#patch}').single, startsWith('is one expression'));
      expect(
        problems('done=true').single,
        startsWith('is no JSON object and no parameter'),
      );
      expect(problems('{}').single, 'sets no column: write {"column": value}');
      expect(
        problems('{done: true}').single,
        startsWith('has a key that is no JSON string'),
      );
      expect(
        problems('{"done": true, "done": false}').single,
        'sets the column done twice',
      );
      expect(problems('{"done": yes}').single, contains('of done'));
      expect(
        problems('{"at": :#{#now').single,
        startsWith('has an expression that is not closed'),
      );
      expect(
        problems('{"done": true} x').single,
        startsWith('has text after its closing "}"'),
      );
    });

    test('a :name that names no parameter', () {
      expect(
        PostgrestUpdateSource.parse(
          '{"title": :titel}',
        ).problemsFor('N.m: @PostgrestUpdate', ['id', 'title']).single,
        'N.m: @PostgrestUpdate names :titel, which is no parameter of the '
        'method (its parameters: id, title)',
      );
    });
  });
}
