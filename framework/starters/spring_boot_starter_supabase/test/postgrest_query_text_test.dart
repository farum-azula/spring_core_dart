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
    'after an operator (title=eq.:title), an item of a list (id=in.(:ids)), '
    'or the limit or the offset';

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
}
