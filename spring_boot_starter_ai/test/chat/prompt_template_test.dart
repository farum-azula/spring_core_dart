// The prompt templates: user, system and assistant templates, a chat
// template of several, templates read from a Resource, a Resource as a
// variable; the ChatClient's system and user text from a Resource.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

/// A resource read only asynchronously, as a Flutter asset is, counting
/// its reads.
final class _AsyncResource extends AbstractResource {
  _AsyncResource(this.text);

  final String text;
  int reads = 0;

  @override
  String get description => 'async resource';

  @override
  bool exists() => true;

  @override
  Future<Uint8List> readAsBytes() async {
    reads++;
    return Uint8List.fromList(utf8.encode(text));
  }
}

final class _FailingResource extends AbstractResource {
  int failures = 1 << 30;

  @override
  String get description => 'failing resource';

  @override
  bool exists() => true;

  @override
  Future<Uint8List> readAsBytes() async {
    if (failures-- > 0) {
      throw StateError('gone');
    }
    return Uint8List.fromList(utf8.encode('Back'));
  }
}

void main() {
  group('templates', () {
    test("an assistant template makes the model's message", () {
      const template = AssistantPromptTemplate('I recommend {title}.');
      final message = template.createMessage({'title': 'Dune'});
      expect(message, isA<AssistantMessage>());
      expect(message.text, 'I recommend Dune.');
      final prompt = template.create({'title': 'Emma'});
      expect(prompt.messages.single.text, 'I recommend Emma.');
      expect(
        template
            .createMessage(
              const {'title': 'x'},
              [
                Media.png([1]),
              ],
            )
            .media,
        hasLength(1),
      );
    });

    test('a chat template: one message per template, in order', () {
      final chat = ChatPromptTemplate([
        const SystemPromptTemplate('You recommend {genre} books.'),
        const PromptTemplate('Something for a {mood} evening'),
        const AssistantPromptTemplate('Try {title}.'),
      ]);
      const values = {'genre': 'science fiction', 'mood': 'calm', 'title': 'x'};
      final messages = chat.createMessages(values);
      expect(messages.map((m) => m.messageType), [
        MessageType.system,
        MessageType.user,
        MessageType.assistant,
      ]);
      expect(
        chat.render(values),
        [
          'You recommend science fiction books.',
          'Something for a calm evening',
          'Try x.',
        ].join(),
      );
      const options = ChatOptions(temperature: 0.1);
      final prompt = chat.create(values, options);
      expect(prompt.messages, hasLength(3));
      expect(prompt.options, same(options));
    });

    test('a template from a Resource', () async {
      final template = await PromptTemplate.fromResource(
        ByteArrayResource.fromString('Books about {topic}'),
        variables: {'topic': 'space'},
      );
      expect(template.render(), 'Books about space');
      final system = await SystemPromptTemplate.fromResource(
        _AsyncResource('You are {role}.'),
      );
      expect(
        system.createMessage({'role': 'a librarian'}),
        isA<SystemMessage>(),
      );
      final assistant = await AssistantPromptTemplate.fromResource(
        ByteArrayResource.fromString('{answer}'),
      );
      expect(assistant.createMessage({'answer': 'Dune'}).text, 'Dune');
      await expectLater(
        PromptTemplate.fromResource(ByteArrayResource.fromString('  ')),
        throwsArgumentError,
      );
    });

    test('a Resource as a variable is its text', () {
      const template = PromptTemplate('Context: {context}');
      expect(
        template.render({
          'context': ByteArrayResource.fromString('Dune is a novel.'),
        }),
        'Context: Dune is a novel.',
      );
      expect(
        template.render({
          'context': const DescriptiveResource('nothing'),
        }),
        'Context: ',
      );
      expect(
        () => template.render({'context': _AsyncResource('x')}),
        throwsStateError,
      );
    });

    test('copyWith: another template, variables, renderer', () {
      const template = SystemPromptTemplate(
        'Hi {name}',
        variables: {'name': 'Ann'},
      );
      final other = template.copyWith(template: 'Bye {name}');
      expect(other, isA<SystemPromptTemplate>());
      expect(other.render(), 'Bye Ann');
      expect(
        template
            .copyWith(
              renderer: const StTemplateRenderer(start: '<', end: '>'),
            )
            .copyWith(template: 'Hi <name>')
            .render(),
        'Hi Ann',
      );
    });
  });

  group('ChatClient', () {
    test('the system and user text of a Resource, with params', () async {
      final model = MockChatModel()..respond('ok');
      final system = _AsyncResource('You recommend {genre} books.');
      await ChatClient.create(model)
          .prompt()
          .systemResource(system, params: {'genre': 'science fiction'})
          .userResource(
            ByteArrayResource.fromString('Something {mood}'),
            params: {'mood': 'calm'},
            media: [
              Media.png([1]),
            ],
          )
          .call()
          .content();
      expect(
        model.lastPrompt.systemMessage!.text,
        'You recommend science fiction books.',
      );
      expect(model.lastPrompt.userMessage!.text, 'Something calm');
      expect(model.lastPrompt.userMessage!.media, hasLength(1));
    });

    test('a default of a Resource is read once for every call', () async {
      final model = MockChatModel()
        ..respond('a')
        ..respond('b');
      final system = _AsyncResource('You recommend books.');
      final chat = ChatClient.builder(model)
          .defaultSystemResource(system)
          .defaultUserResource(_AsyncResource('Something to read'))
          .build();
      await chat.prompt().call().content();
      expect(
        await chat.prompt().stream().content().join(),
        'b',
      );
      expect(system.reads, 1);
      expect(model.prompts.last.systemMessage!.text, 'You recommend books.');
      expect(model.prompts.last.userMessage!.text, 'Something to read');
    });

    test('a text given after a Resource replaces it, and back', () async {
      final model = MockChatModel()
        ..respond('a')
        ..respond('b');
      final chat = ChatClient.builder(
        model,
      ).defaultSystemResource(_AsyncResource('From the resource')).build();
      await chat.prompt('x').system('Given').call().content();
      expect(model.lastPrompt.systemMessage!.text, 'Given');
      await chat
          .prompt('x')
          .system('Given')
          .systemResource(ByteArrayResource.fromString('Again'))
          .call()
          .content();
      expect(model.lastPrompt.systemMessage!.text, 'Again');
    });

    test('a resource that cannot be read fails the call', () async {
      final model = MockChatModel()..respond('ok');
      final chat = ChatClient.create(model);
      await expectLater(
        chat.prompt().userResource(_FailingResource()).call().content(),
        throwsStateError,
      );
      await expectLater(
        chat.prompt().userResource(_FailingResource()).stream().content(),
        emitsError(isStateError),
      );
      expect(model.prompts, isEmpty);
    });

    test('a default that failed to be read is read again', () async {
      final model = MockChatModel()..respond('ok');
      final resource = _FailingResource()..failures = 1;
      final chat = ChatClient.builder(
        model,
      ).defaultSystemResource(resource).build();
      await expectLater(chat.prompt('x').call().content(), throwsStateError);
      expect(await chat.prompt('x').call().content(), 'ok');
      expect(model.lastPrompt.systemMessage!.text, 'Back');
    });
  });
}
