// A choice the app adds values to at run time (`extendedBy` in the theme
// metadata: `motion.content-change`, `loaders.*.kind`): the editor cannot
// know every value, so a value it does not list is no error; a near miss
// of a known one is a warning, and the hover says how values are added.
import 'package:dart_spring_language_server/src/completion.dart';
import 'package:test/test.dart';

import 'support/editor_fixture.dart';

String _change(String value) =>
    '''
spring:
  flutter:
    theme:
      motion:
        content-change: $value
''';

void main() {
  late EditorFixture fixture;

  setUp(() => fixture = EditorFixture.create());
  tearDown(() => fixture.dispose());

  List<String> problemsOf(String text) => messages(
    fixture.workspace.problems(
      fixture.open('lib/resources/application.yml', text),
    ),
  );

  test('a value of the app own, however it is registered, is no error', () {
    expect(problemsOf(_change('glitch')), isEmpty);
    expect(problemsOf(_change('{ type: glitch, duration: 500ms }')), isEmpty);
    expect(
      problemsOf('''
spring:
  flutter:
    theme:
      loaders:
        a: { kind: neon-wave }
'''),
      isEmpty,
    );
  });

  test('a near miss of a known value is a warning with the fix', () {
    final path = fixture.open(
      'lib/resources/application.yml',
      _change('{ type: morhp }'),
    );
    final problem = fixture.workspace.problems(path).single;
    expect(problem.error, isFalse);
    expect(problem.message, contains("Did you mean 'morph'?"));
    expect(problem.message, contains('ContentTransitions.register'));
  });

  test('a choice without extendedBy still rejects an unknown value', () {
    expect(
      problemsOf('''
spring:
  flutter:
    theme:
      motion:
        page-transition: glitch
'''),
      [contains("'glitch' is not allowed here")],
    );
  });

  test('the hover says how the app adds values', () {
    final text = _change('fade');
    final path = fixture.open('lib/resources/application.yml', text);
    final hover = fixture.workspace.hover(path, at(text, 'content-ch|ange'));
    expect(hover, contains('ContentTransitions.register'));
  });

  test('completion still proposes the built-in values', () {
    final text = _change('f');
    final path = fixture.open('lib/resources/application.yml', text);
    final result = fixture.workspace.completion(path, at(text, 'change: f|'));
    expect(
      [for (final item in result?.items ?? const <Completion>[]) item.label],
      containsAll(['fade', 'fade-up']),
    );
  });
}
