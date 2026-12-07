// The content change kinds of the app's own in the editor: a kind the
// metadata lists (`ContentTransitions.register`) is a value of
// `motion.content-change`, completes, and goes to its call; another names
// how to add one.
import 'package:dart_spring_language_server/src/completion.dart';
import 'package:test/test.dart';

import 'support/editor_fixture.dart';

String _theme(String change) =>
    '''
spring:
  flutter:
    theme:
      motion:
        content-change: $change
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

  group('diagnostics', () {
    test('a registered kind, alone or as the type of the map form', () {
      expect(problemsOf(_theme('scan-lines')), isEmpty);
      expect(
        problemsOf(_theme('{ type: scan_lines, duration: 500ms }')),
        isEmpty,
      );
      expect(problemsOf(_theme('fade-up')), isEmpty);
    });

    test('a kind nobody registers names the kinds and how to add one', () {
      final problems = problemsOf(_theme('glitch'));
      expect(problems, hasLength(1));
      expect(problems.single, contains("'glitch' is not allowed here"));
      expect(problems.single, contains('scan-lines'));
      expect(
        problems.single,
        contains("ContentTransitions.register('glitch', ...)"),
      );
    });

    test('the app registering a kind of its own', () {
      fixture.dispose();
      fixture = EditorFixture.create(
        appMetadata: {
          'contentTransitions': [
            {'name': 'glitch', 'source': 'package:app/main.dart', 'line': 12},
          ],
        },
      );
      expect(problemsOf(_theme('glitch')), isEmpty);
      expect(problemsOf(_theme('{ type: glitch }')), isEmpty);
    });
  });

  test('completion proposes the registered kinds', () {
    const text = '''
spring:
  flutter:
    theme:
      motion:
        content-change: s
''';
    final path = fixture.open('lib/resources/application.yml', text);
    final result = fixture.workspace.completion(path, at(text, 'change: s|'));
    expect(
      [for (final item in result?.items ?? const <Completion>[]) item.label],
      contains('scan-lines'),
    );
  });

  test('go to definition leads to the call', () {
    final text = _theme('scan-lines');
    final path = fixture.open('lib/resources/application.yml', text);
    final targets = fixture.workspace.definition(
      path,
      at(text, 'change: scan-|lines'),
    );
    expect(targets.single.path, endsWith('neon_ui/lib/src/transitions.dart'));
    expect(targets.single.startLine, 6);
  });

  test('a loader kind of the app own goes to its class', () {
    const text = '''
spring:
  flutter:
    theme:
      loaders:
        a: { kind: doors }
''';
    final path = fixture.open('lib/resources/application.yml', text);
    final targets = fixture.workspace.definition(
      path,
      at(text, 'kind: do|ors'),
    );
    expect(targets.single.path, endsWith('neon_ui/lib/src/doors_loader.dart'));
    expect(targets.single.startLine, 4);
  });
}
