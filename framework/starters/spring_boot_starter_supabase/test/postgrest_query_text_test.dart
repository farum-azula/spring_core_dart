// The text of a @PostgrestQuery as the starter reads it: the places of the
// arguments (:name, :#{...}), the table (#{#entityName}), and the mistakes
// the build refuses too, in the same words.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_criteria.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_query_text.dart';
import 'package:test/test.dart';

const _where = 'Notes.find: @PostgrestQuery';

Map<String, String> _bound(
  String text, {
  Map<String, Object?> arguments = const {},
  List<Object?> expressions = const [],
}) => Map.fromEntries(
  PostgrestQueryText.parse(text).bind(
    arguments,
    const PostgrestCriteria(),
    where: 'Notes.find',
    entityName: 'notes',
    expressions: expressions,
  ),
);

List<String> _problems(String text, [List<String> parameters = const []]) =>
    PostgrestQueryText.parse(text).problemsFor(_where, parameters);

String _leftOut(String name) =>
    "$_where leaves out the parameter '$name': write :$name where its value "
    'goes, or remove the parameter';

String _misplaced(String shown) =>
    '$_where puts $shown where no value goes: an argument is the value '
    'after an operator (title=eq.:title) or after the wildcards of a like or '
    'a match (title=ilike.*:q*, title=imatch.^:q), an item of a list '
    '(id=in.(:ids)), or the limit or the offset';

String _inKey(String shown) =>
    '$_where puts $shown in the name of a parameter, where a column goes: a '
    'parameter is a value (of a filter, limit, offset)';

void main() {
  group('expressions', () {
    test('are listed in the order of the text, and their values bound '
        'where they stand', () {
      const text =
          'title=eq.:#{#title.trim()}&id=in.(:#{#ids})&limit=:#{#size * 2}';
      expect(PostgrestQueryText.parse(text).expressions, [
        '#title.trim()',
        '#ids',
        '#size * 2',
      ]);
      expect(
        _bound(
          text,
          expressions: [
            'Dune',
            [1, 2],
            20,
          ],
        ),
        {'title': 'eq.Dune', 'id': 'in.(1,2)', 'limit': '20'},
      );
    });

    test('an & or a brace inside an expression does not split the text', () {
      const text = "title=eq.:#{#a && #b ? '}&x' : 'y'}&year=gt.:year";
      final parsed = PostgrestQueryText.parse(text);
      expect(parsed.expressions, ["#a && #b ? '}&x' : 'y'"]);
      expect(parsed.problemsFor(_where, ['a', 'b', 'year']), isEmpty);
    });

    test('a parameter read only by an expression is used: #name, #p0, '
        '#a1; #root uses them all', () {
      expect(_problems('title=eq.:#{#title}', ['title']), isEmpty);
      expect(_problems('title=eq.:#{#p0 + #a1}', ['title', 'year']), isEmpty);
      expect(_problems('title=eq.:#{#root[0]}', ['title', 'year']), isEmpty);
      expect(_problems('title=eq.:#{#title}', ['title', 'year']), [
        _leftOut('year'),
      ]);
    });

    test('a null value is refused but after is.', () {
      expect(
        () => _bound('title=eq.:#{#title}', expressions: [null]),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            contains('the value of :#{#title} is null'),
          ),
        ),
      );
      expect(_bound('title=is.:#{#title}', expressions: [null]), {
        'title': 'is.null',
      });
    });

    test('one not closed is a mistake', () {
      expect(_problems('title=eq.:#{#title'), [
        '$_where has an expression that is not closed: :#{#title',
      ]);
    });
  });

  group('#{#entityName}', () {
    test('is the table of the entity, in a key and in a value', () {
      expect(_bound('select=*,parent:#{#entityName}(*)'), {
        'select': '*,parent:notes(*)',
      });
      expect(_bound('#{#entityName}.order=id.asc'), {'notes.order': 'id.asc'});
    });

    test('any other #{...} is a mistake', () {
      const message =
          '$_where has #{#title}, which is not allowed in the text: only '
          '#{#entityName} is; to bind a value write :#{#title}';
      expect(_problems('title=eq.#{#title}'), [message]);
    });
  });

  group('where an argument goes', () {
    test('after an operator, in a list, as the limit and the offset', () {
      expect(
        _problems(
          'title=not.eq.:title&body=fts(english).:words&id=in.(:a,:b)'
          '&tags=cs.{:tag}&or=(year.gt.:year,year.is.:none)'
          '&limit=:size&offset=:start',
          ['title', 'words', 'a', 'b', 'tag', 'year', 'none', 'size', 'start'],
        ),
        isEmpty,
      );
    });

    test('in the place of an operator it is a mistake', () {
      expect(_problems('title=:title', ['title']), [_misplaced(':title')]);
      expect(_problems('or=(:condition)', ['condition']), [
        _misplaced(':condition'),
      ]);
      expect(_problems('title=eq.:#{#t}.:x', ['t', 'x']), [_misplaced(':x')]);
    });

    test('in the name of a parameter it is a mistake, not a parameter left '
        'out', () {
      expect(_problems(':column=eq.1', ['column']), [_inKey(':column')]);
      expect(_problems(':#{#column}=eq.1', ['column']), [
        _inKey(':#{#column}'),
        _leftOut('column'),
      ]);
    });

    test('an alias, a time and a cast are text', () {
      expect(_problems('select=section:sections(*)&at=eq.10:30'), isEmpty);
      expect(_problems('select=id::text'), isEmpty);
    });
  });

  // What a caller passes is matched as it is: never a wildcard, a regular
  // expression or an operator of a query of words, which only the text
  // gives.
  group('a value is data in a pattern', () {
    test(r'after like and ilike its %, _ and \ match themselves; the text '
        'puts the wildcards around it', () {
      expect(
        _bound(
          'title=ilike.*:q*&code=like.:code&body=not.like.%:end',
          arguments: {'q': '50%_off', 'code': r'a\b', 'end': 'x'},
        ),
        {
          'title': r'ilike.*50\%\_off*',
          'code': r'like.a\\b',
          'body': 'not.like.%x',
        },
      );
    });

    test('a * cannot be data after like: refused, naming no value', () {
      expect(
        () => _bound('title=ilike.*:q*', arguments: {'q': 'a*secret'}),
        throwsA(
          isA<InvalidDataArgumentException>()
              .having(
                (e) => e.message,
                'message',
                startsWith('Notes.find: the value of :q holds a *'),
              )
              .having((e) => e.message, 'message', isNot(contains('secret'))),
        ),
      );
    });

    test('after match and imatch its characters match themselves', () {
      expect(
        _bound(
          'title=imatch.^:prefix&code=match.:code',
          arguments: {'prefix': 'a.b(', 'code': r'^x$|y'},
        ),
        {'title': r'imatch.^a\.b\(', 'code': r'match.\^x\$\|y'},
      );
    });

    test('after fts each word is a word to find, never an operator', () {
      expect(
        _bound(
          'body=fts(english).:words',
          arguments: {'words': "cat's  !dog | <->"},
        ),
        {'body': "fts(english).'cat''s' & '!dog' & '|' & '<->'"},
      );
    });

    test('in a list and in a group, alone and quoted', () {
      expect(
        _bound(
          'title=ilike(any).{:a,:b}&or=(title.ilike.:q,body.imatch.:p)',
          arguments: {'a': '50%', 'b': 'x_y', 'q': 'a_b', 'p': 'c.d'},
        ),
        {
          'title': r'ilike(any).{"50\\%","x\\_y"}',
          'or': r'(title.ilike."a\\_b",body.imatch."c\\.d")',
        },
      );
    });

    test('an expression is data too', () {
      expect(
        _bound('title=ilike.*:#{#q}*', expressions: ['50%']),
        {'title': r'ilike.*50\%*'},
      );
    });

    test('the text gives a pattern only in the value of a filter, and only '
        'the wildcards of its operator', () {
      expect(
        _problems('a=ilike.*:a*&b=like.%:b&c=imatch.^:c&d=match.^:d', [
          'a',
          'b',
          'c',
          'd',
        ]),
        isEmpty,
      );
      expect(_problems('a=eq.*:a', ['a']), [_misplaced(':a')]);
      expect(_problems('a=imatch.*:a', ['a']), [_misplaced(':a')]);
      expect(_problems('a=ilike.^:a', ['a']), [_misplaced(':a')]);
      expect(_problems('or=(a.ilike.*:a*)', ['a']), [_misplaced(':a')]);
      expect(_problems('a=ilike(any).{*:a}', ['a']), [_misplaced(':a')]);
    });
  });

  test('a collection alone in a list gives its items, elsewhere a list; '
      'text in brackets is quoted', () {
    expect(
      _bound(
        'id=in.(:ids)&tags=ov.:tags&or=(title.eq.:title)',
        arguments: {
          'ids': [1, 2],
          'tags': ['a', 'b'],
          'title': 'a,b',
        },
      ),
      {'id': 'in.(1,2)', 'tags': 'ov.("a","b")', 'or': '(title.eq."a,b")'},
    );
  });

  group('a @PostgrestUpdate text', () {
    test('binds its columns: a JSON value as it is, an argument and an '
        'expression as the column converts them', () {
      final change = PostgrestUpdateText.parse(
        '{"done": true, "settings": {"theme": "dark"}, "title": :title, '
        '"updated_at": :#{#now}}',
      );
      expect(
        change.problemsFor('Notes.m: @PostgrestUpdate', ['title', 'now']),
        isEmpty,
      );
      expect(change.columns, ['done', 'settings', 'title', 'updated_at']);
      expect(change.names, {'title'});
      expect(change.expressions, ['#now']);
      expect(
        change.bind(
          {'title': 'Plan'},
          convert: (column, value) => '$column:$value',
          expressions: ['noon'],
        ),
        {
          'done': true,
          'settings': {'theme': 'dark'},
          'title': 'title:Plan',
          'updated_at': 'updated_at:noon',
        },
      );
    });

    test('one parameter is the whole object', () {
      final change = PostgrestUpdateText.parse(':patch');
      expect(change.object, 'patch');
      expect(change.columns, isEmpty);
      expect(change.names, {'patch'});
    });

    test('the parameters its expressions read are used', () {
      final change = PostgrestUpdateText.parse('{"title": :#{#p1.trim()}}');
      expect(change.usedOf(['id', 'title']), {'title'});
    });

    test('its mistakes, in the words of the build', () {
      List<String> problems(String text, [List<String> names = const []]) =>
          PostgrestUpdateText.parse(
            text,
          ).problemsFor('Notes.m: @PostgrestUpdate', names);
      expect(
        problems('').single,
        startsWith('Notes.m: @PostgrestUpdate has no text'),
      );
      expect(
        problems(':#{#patch}').single,
        startsWith('Notes.m: @PostgrestUpdate is one expression'),
      );
      expect(
        problems('done=true').single,
        contains('is no JSON object and no parameter'),
      );
      expect(
        problems('{}').single,
        'Notes.m: @PostgrestUpdate sets no column: write {"column": value}',
      );
      expect(
        problems('{"done": true, "done": false}').single,
        'Notes.m: @PostgrestUpdate sets the column done twice',
      );
      expect(
        problems('{"title": :titel}', ['title']).single,
        'Notes.m: @PostgrestUpdate names :titel, which is no parameter of '
        'the method (its parameters: title)',
      );
    });
  });
}
