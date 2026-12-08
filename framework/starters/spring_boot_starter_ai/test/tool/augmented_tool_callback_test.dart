// Tool argument augmentation: the properties of an @Introspected class
// added to a tool's schema, given to a consumer with every call and taken
// out before the tool runs; the provider of a bean's or a provider's
// tools; the schema augmenter on its own.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/tools_app.dart';
import '../spring_gen/app/tools_app.spring.dart';

final class _Weather implements ToolCallback {
  final List<String> received = [];

  @override
  ToolDefinition get definition => const ToolDefinition(
    name: 'weather',
    description: 'The weather of a city',
    inputSchema: {
      'type': 'object',
      'properties': {
        'city': {'type': 'string'},
      },
      'required': ['city'],
    },
  );

  @override
  ToolMetadata get metadata => const ToolMetadata(returnDirect: true);

  @override
  String call(String arguments, [ToolContext? context]) {
    received.add(arguments);
    return '{"rain": true}';
  }
}

Future<void> _withMapper(Future<void> Function(ObjectMapper mapper) body) =>
    const ApplicationContextRunner()
        .withUserConfiguration($application)
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withBean<ChatModel>(MockChatModel.new)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await body(context.getBean<ObjectMapper>());
        });

void main() {
  test('the arguments of a class: names, schemas, descriptions', () async {
    await _withMapper((mapper) async {
      final types =
          ToolInputSchemaAugmenter.toAugmentedArgumentTypes<Reasoning>(
            mapper,
          );
      expect(types.map((t) => t.name), ['innerThought', 'confidence']);
      expect(types.first.schema, {'type': 'string'});
      expect(types.first.description, 'Why you call this tool, step by step');
      expect(types.first.required, isTrue);
      expect(types.last.required, isFalse);
      expect(
        () =>
            ToolInputSchemaAugmenter.toAugmentedArgumentTypes<_Weather>(mapper),
        throwsArgumentError,
      );
    });
  });

  test('the schema with the arguments added; the original unchanged', () {
    const schema = <String, Object?>{
      'type': 'object',
      'properties': {
        'city': {'type': 'string'},
      },
    };
    final augmented = ToolInputSchemaAugmenter.augmentToolInputSchema(schema, [
      const AugmentedArgumentType(
        'why',
        {'type': 'string'},
        description: 'Why',
        required: true,
      ),
      const AugmentedArgumentType(
        'book',
        {r'$ref': r'#/$defs/Book'},
        definitions: {
          'Book': {'type': 'object'},
        },
      ),
    ]);
    expect(augmented, {
      'type': 'object',
      'properties': {
        'city': {'type': 'string'},
        'why': {'type': 'string', 'description': 'Why'},
        'book': {r'$ref': r'#/$defs/Book'},
      },
      'required': ['why'],
      r'$defs': {
        'Book': {'type': 'object'},
      },
    });
    expect((schema['properties']! as Map).keys, ['city']);
  });

  test('a call: the consumer gets the arguments, the tool its own', () async {
    await _withMapper((mapper) async {
      final weather = _Weather();
      final events = <AugmentedArgumentEvent<Reasoning>>[];
      final tool = AugmentedToolCallback<Reasoning>(
        weather,
        mapper: mapper,
        argumentConsumer: events.add,
      );
      expect(tool.definition.name, 'weather');
      expect(tool.metadata.returnDirect, isTrue);
      final schema = tool.definition.inputSchema;
      expect((schema['properties']! as Map).keys, [
        'city',
        'innerThought',
        'confidence',
      ]);
      expect(schema['required'], ['city', 'innerThought']);

      const arguments =
          '{"city":"Lyon","innerThought":"The rain","confidence":0.9}';
      expect(await tool.call(arguments), '{"rain": true}');
      expect(jsonDecode(weather.received.single), {'city': 'Lyon'});
      final event = events.single;
      expect(event.rawInput, arguments);
      expect(event.toolDefinition, same(tool.definition));
      expect(event.arguments!.innerThought, 'The rain');
      expect(event.arguments!.confidence, 0.9);
    });
  });

  test('kept for the tool, or no consumer at all', () async {
    await _withMapper((mapper) async {
      final weather = _Weather();
      await AugmentedToolCallback<Reasoning>(
        weather,
        mapper: mapper,
        removeExtraArgumentsAfterProcessing: false,
      ).call('{"city":"Lyon","innerThought":"x"}');
      expect(jsonDecode(weather.received.single), {
        'city': 'Lyon',
        'innerThought': 'x',
      });
      await AugmentedToolCallback<Reasoning>(
        weather,
        mapper: mapper,
      ).call('{"city":"Nice","innerThought":"y"}');
      expect(jsonDecode(weather.received.last), {'city': 'Nice'});
    });
  });

  test("the provider: a bean's @Tool methods, augmented, in a call", () async {
    final model = MockChatModel()
      ..respondToolCalls([
        const ToolCallPart(
          id: 'c1',
          name: 'findBooks',
          arguments: '{"phrase":"dune","innerThought":"A book on sand"}',
        ),
      ])
      ..respond('Dune.');
    await const ApplicationContextRunner()
        .withUserConfiguration($application)
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withBean<ChatModel>(() => model)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final catalog = context.getBean<CatalogTools>();
          final thoughts = <String?>[];
          final provider = AugmentedToolCallbackProvider<Reasoning>(
            catalog,
            mapper: context.getBean<ObjectMapper>(),
            argumentConsumer: (event) =>
                thoughts.add(event.arguments?.innerThought),
          );
          expect(
            identical(
              provider.toolCallbacks.first,
              provider.toolCallbacks.first,
            ),
            isTrue,
          );
          final answer = await context
              .getBean<ChatClientBuilder>()
              .build()
              .prompt('A book about sand?')
              .tools([provider])
              .call()
              .content();
          expect(answer, 'Dune.');
          expect(thoughts, ['A book on sand']);
          expect(catalog.calls, ['findBooks(dune, 5)']);
          final sent = model.prompts.first.options!.toolCallbacks.firstWhere(
            (tool) => tool.definition.name == 'findBooks',
          );
          expect(
            (sent.definition.inputSchema['properties']! as Map).keys,
            containsAll(['phrase', 'innerThought', 'confidence']),
          );
        });
  });
}
