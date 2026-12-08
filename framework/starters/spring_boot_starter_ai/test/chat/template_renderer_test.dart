import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

void main() {
  const renderer = StTemplateRenderer();

  test('fills {name}; escaped braces and non-names stay', () {
    expect(
      renderer.render('About {topic}.', {'topic': 'space'}),
      'About space.',
    );
    expect(
      renderer.render(r'A \{literal\} and {x}', {'x': 1}),
      'A {literal} and 1',
    );
    expect(
      renderer.render('{"json": true} {x}', {'x': 'y'}),
      '{"json": true} y',
    );
    expect(renderer.render('{a.b}', {'a.b': 'dotted'}), 'dotted');
  });

  test('a variable no value fills fails, or stays when asked', () {
    expect(
      () => renderer.render('{a} {b}', {'a': 1}),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', contains('b')),
      ),
    );
    expect(
      const StTemplateRenderer(validation: TemplateValidation.keep).render(
        '{a} {b}',
        {'a': 1},
      ),
      '1 {b}',
    );
  });

  test('other delimiters; the no-op renderer', () {
    expect(
      const StTemplateRenderer(start: '<', end: '>').render('Hi <name> {x}', {
        'name': 'Ann',
      }),
      'Hi Ann {x}',
    );
    expect(const NoOpTemplateRenderer().render('{x}', {'x': 1}), '{x}');
  });

  test('PromptTemplate and SystemPromptTemplate', () {
    const template = PromptTemplate(
      'Five books about {topic}, {style}.',
      variables: {'style': 'short'},
    );
    final prompt = template.create({'topic': 'space'});
    expect(prompt.userMessage!.text, 'Five books about space, short.');
    expect(
      const SystemPromptTemplate('You are {role}.')
          .createMessage({'role': 'a librarian'}),
      isA<SystemMessage>().having(
        (m) => m.text,
        'text',
        'You are a librarian.',
      ),
    );
  });
}
