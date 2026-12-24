// The application's A2UI functions: an A2uiFunction bean (lateFee, the
// renderer's alone) and the @A2uiFunctionMapping methods of a bean
// (copiesOnShelf, the renderer's and the model's; placeOf, the model's
// alone). The catalog describes them; a surface calls them from its
// values and bindings; the model calls them through callRendererFunction
// and gets their value, or an error that carries no stack trace; the
// prompts name them; a catalog of misused functions fails at start.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';
import 'support/library.dart';

ObjectMapper _mapper() => ObjectMapper(
  introspector: Introspector(introspections: $application.introspections),
);

A2uiCatalog _catalogOf(List<A2uiFunction<Object, Object?>> functions) =>
    A2uiCatalog(
      const [],
      _mapper(),
      functions: functions,
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );

Map<String, Object?> _functionOf(A2uiCatalog catalog, String name) {
  final functions = catalog.document()['functions'];
  return switch (functions) {
    final Map<String, Object?> byName => byName[name]! as Map<String, Object?>,
    final List<Object?> list => list.cast<Map<String, Object?>>().singleWhere(
      (function) => function['name'] == name,
    ),
    _ => throw StateError('No functions in the catalog document'),
  };
}

// The model's callRendererFunction of [name] with [args] in [catalog]'s
// catalog, as the renderer answers it.
Future<Map<String, Object?>> _callFromModel(
  A2uiCatalog catalog,
  String name,
  Map<String, Object?> args,
) async {
  final sent = <RendererToAgentMessage>[];
  final processor = catalog.processor(outbound: sent.add);
  addTearDown(processor.dispose);
  processor.processMessages([
    {
      'version': '1.0',
      'callRendererFunction': {
        'functionCallId': 'c1',
        'callFunction': {
          '@call': name,
          'catalogId': catalog.id,
          'args': args,
        },
      },
    },
  ]);
  for (var i = 0; i < 100 && sent.isEmpty; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  final response =
      (sent.single.toJson() as Map<String, Object?>)['rendererFunctionResponse']
          as Map<String, Object?>;
  expect(response['functionCallId'], 'c1');
  return response;
}

// The failures reported to FlutterError while [body] runs.
Future<List<FlutterErrorDetails>> _reported(
  Future<void> Function() body,
) async {
  final reported = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = reported.add;
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return reported;
}

void main() {
  group('the catalog', () {
    test('has the A2uiFunction beans and the @A2uiFunctionMapping methods, '
        'described for the model', () async {
      final (catalog, _) = await startLibrary();
      expect(
        [for (final function in catalog.functions) function.name],
        unorderedEquals(['lateFee', 'copiesOnShelf', 'placeOf']),
      );
      expect(_functionOf(catalog, 'lateFee'), {
        'type': 'object',
        'description': 'The late fee of a book returned late',
        'returnType': 'string',
        'properties': {
          '@call': {'const': 'lateFee'},
          'args': {
            'type': 'object',
            'properties': {
              'days': {
                r'$ref': r'common_types.json#/$defs/DynamicNumber',
                'description':
                    'How many days late the book is. It must satisfy '
                    '{"minimum":0,"maximum":365}.',
              },
            },
            'required': ['days'],
            'unevaluatedProperties': false,
          },
        },
        'required': ['@call', 'args'],
      });
      expect(_functionOf(catalog, 'copiesOnShelf'), {
        'type': 'object',
        'description': 'How many copies of a book are on the shelf',
        'returnType': 'number',
        'allowedCallers': 'rendererOrAgent',
        'properties': {
          '@call': {'const': 'copiesOnShelf'},
          'args': {
            'type': 'object',
            'properties': {
              'title': {
                r'$ref': r'common_types.json#/$defs/DynamicString',
                'description':
                    'The title of the book. It must satisfy '
                    r'{"minLength":1,"pattern":"\\S"}.',
              },
            },
            'required': ['title'],
            'unevaluatedProperties': false,
          },
        },
        'required': ['@call', 'args'],
      });
      expect(_functionOf(catalog, 'placeOf'), {
        'type': 'object',
        'returnType': 'object',
        'allowedCallers': 'agentOnly',
        'properties': {
          '@call': {'const': 'placeOf'},
          'args': isA<Map<String, Object?>>(),
        },
        'required': ['@call', 'args'],
      });
    });

    test('infers the return type from the value: a list an array, a check a '
        'validationResult, void and Null void, an @Introspected class an '
        'object, anything else any; a given one wins', () {
      final catalog = _catalogOf([
        A2uiFunction<LateFee, List<String>>('names', (_) => const []),
        A2uiFunction<LateFee, ValidationResult>(
          'onTime',
          (fee) => ValidationResult(valid: fee.days == 0),
        ),
        A2uiFunction<LateFee, void>('forgive', (_) {}),
        A2uiFunction<LateFee, Null>('nothing', (_) => null),
        A2uiFunction<LateFee, ShelfPlace>(
          'place',
          (_) => const ShelfPlace(aisle: 1, shelf: 'A'),
        ),
        A2uiFunction<LateFee, Object?>('anything', (_) => null),
        A2uiFunction<LateFee, Object?>(
          'counted',
          (_) => 1,
          returnType: A2uiReturnType.number,
        ),
      ]);
      expect(
        {
          for (final name in [
            'names',
            'onTime',
            'forgive',
            'nothing',
            'place',
            'anything',
            'counted',
          ])
            name: _functionOf(catalog, name)['returnType'],
        },
        {
          'names': 'array',
          'onTime': 'validationResult',
          'forgive': 'void',
          'nothing': 'void',
          'place': 'object',
          'anything': 'any',
          'counted': 'number',
        },
      );
    });

    test(
      'gives the schema of a function of its own, and refuses another',
      () async {
        final (catalog, _) = await startLibrary();
        final lateFee = catalog.functions.firstWhere(
          (f) => f.name == 'lateFee',
        );
        expect(catalog.argumentsSchemaOf(lateFee)['required'], ['days']);
        expect(
          () => catalog.argumentsSchemaOf(
            A2uiFunction<LateFee, String>('lateFee', (_) => ''),
          ),
          throwsArgumentError,
        );
      },
    );

    for (final (name, functions, message) in [
      (
        'two functions of one name',
        [
          A2uiFunction<LateFee, String>('lateFee', (_) => ''),
          A2uiFunction<TitleQuery, String>('lateFee', (_) => ''),
        ],
        'Two A2uiFunction functions are named lateFee',
      ),
      (
        "a function named as one of A2UI's basic catalog",
        [A2uiFunction<LateFee, String>('formatString', (_) => '')],
        "The A2uiFunction formatString has the name of a function of A2UI's "
            'basic catalog',
      ),
      (
        'a name that is no A2UI identifier',
        [A2uiFunction<LateFee, String>('late-fee', (_) => '')],
        'The A2uiFunction name "late-fee" is no A2UI identifier',
      ),
      (
        'arguments that are no @Introspected class',
        [A2uiFunction<Duration, String>('wait', (_) => '')],
        'The arguments of the A2uiFunction wait, Duration, are no '
            '@Introspected class with a constructor',
      ),
      (
        'an argument named as no A2UI identifier',
        [A2uiFunction<DashedLabel, String>('label', (_) => '')],
        'The argument "display-label" of the A2uiFunction label',
      ),
    ]) {
      test('fails at start for $name', () {
        expect(
          () => _catalogOf(functions),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              contains(message),
            ),
          ),
        );
      });
    }
  });

  group('the renderer', () {
    Future<List<String>> show(
      WidgetTester tester,
      Object? format, {
      Map<String, Object?>? dataModel,
    }) async {
      final (catalog, _) = await startLibraryIn(tester);
      final errors = <String>[];
      late SurfaceModel<ComponentImplementation> surface;
      final processor = processorOf(
        catalog,
        errors: errors,
        created: (created) => surface = created,
      );
      addTearDown(processor.dispose);
      processor.processMessages([
        createSurface(catalog.id, [
          {'id': 'root', 'component': 'BookEdition', 'format': format},
        ], dataModel: dataModel),
      ]);
      await showSurface(tester, surface);
      return errors;
    }

    testWidgets('calls a function from a value, with no round trip to the '
        'model', (tester) async {
      final errors = await show(tester, {
        '@call': 'lateFee',
        'args': {'days': 3},
      });
      expect(errors, isEmpty);
      expect(find.textContaining('€0.75'), findsOneWidget);
    });

    testWidgets('calls a function from a binding, again when the bound data '
        'changes', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      late SurfaceModel<ComponentImplementation> surface;
      final processor = processorOf(
        catalog,
        created: (created) => surface = created,
      );
      addTearDown(processor.dispose);
      processor.processMessages([
        createSurface(
          catalog.id,
          [
            {
              'id': 'root',
              'component': 'BookEdition',
              'format': {
                '@call': 'lateFee',
                'args': {
                  'days': {'@path': '/loan/days'},
                },
              },
            },
          ],
          dataModel: {
            'loan': {'days': 4},
          },
        ),
      ]);
      await showSurface(tester, surface);
      expect(find.textContaining('€1.00'), findsOneWidget);
      processor.processMessages([
        {
          'version': '1.0',
          'updateDataModel': {
            'surfaceId': 'library',
            'path': '/loan/days',
            'value': 10,
          },
        },
      ]);
      await tester.pump();
      expect(find.textContaining('€2.50'), findsOneWidget);
    });

    testWidgets('refuses arguments that break their constraints: the error '
        'goes to the surface, the function does not run', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final messages = <String>[];
      late SurfaceModel<ComponentImplementation> surface;
      final processor = catalog.processor();
      addTearDown(processor.dispose);
      processor.model.onSurfaceCreated.subscribe((created) {
        surface = created;
        created.onError.subscribe((error) => messages.add(error.message));
      });
      processor.processMessages([
        createSurface(catalog.id, [
          {
            'id': 'root',
            'component': 'BookEdition',
            'format': {
              '@call': 'lateFee',
              'args': {'days': 400},
            },
          },
        ]),
      ]);
      await showSurface(tester, surface);
      expect(
        messages,
        contains(contains('Invalid arguments of lateFee: days must be')),
      );
      expect(find.textContaining('€'), findsNothing);
    });
  });

  group("the model's callRendererFunction", () {
    test('of a function the model may call gets its value', () async {
      final (catalog, _) = await startLibrary();
      expect(
        await _callFromModel(catalog, 'copiesOnShelf', {'title': 'Dune'}),
        {
          'functionCallId': 'c1',
          'value': 3,
        },
      );
    });

    test(
      'of an async function of the model alone gets its value as JSON',
      () async {
        final (catalog, _) = await startLibrary();
        expect(await _callFromModel(catalog, 'placeOf', {'title': 'Dune'}), {
          'functionCallId': 'c1',
          'value': {'aisle': 3, 'shelf': 'B'},
        });
      },
    );

    test('of a function of the renderer alone is refused', () async {
      final (catalog, _) = await startLibrary();
      expect(await _callFromModel(catalog, 'lateFee', {'days': 1}), {
        'functionCallId': 'c1',
        'error': {
          'code': 'INVALID_FUNCTION_CALL',
          'message': contains('rendererOnly'),
        },
      });
    });

    test('with a call of a function of the renderer alone in its arguments '
        'is refused', () async {
      final (catalog, _) = await startLibrary();
      final response = await _callFromModel(catalog, 'copiesOnShelf', {
        'title': {
          '@call': 'lateFee',
          'args': {'days': 1},
        },
      });
      expect(response['error'], {
        'code': 'INVALID_FUNCTION_CALL',
        'message': contains('rendererOnly'),
      });
    });

    for (final (name, args, message) in [
      ('a blank title', {'title': ''}, 'title must not be blank'),
      ('no title', <String, Object?>{}, 'title'),
      ('a title of another type', {'title': 3}, 'title'),
    ]) {
      test('with invalid arguments ($name) is refused, the function does not '
          'run', () async {
        final (catalog, _) = await startLibrary();
        final response = await _callFromModel(catalog, 'copiesOnShelf', args);
        expect(response['error'], {
          'code': 'INVALID_FUNCTION_CALL',
          'message': contains(message),
        });
      });
    }

    test(
      "of a function that throws an Exception gets the exception's "
      'message, without its type or stack trace; the failure is reported',
      () async {
        final (catalog, _) = await startLibrary();
        late Map<String, Object?> response;
        final reported = await _reported(() async {
          response = await _callFromModel(catalog, 'copiesOnShelf', {
            'title': 'Unknown',
          });
        });
        expect(response['error'], {
          'code': 'EXECUTION_ERROR',
          'message': 'No book is titled Unknown',
        });
        expect(reported.single.exception, isA<FormatException>());
        expect(reported.single.stack, isNotNull);
      },
    );

    test('of a function that fails with an Error gets none of its text: no '
        'path, no stack trace; the failure is reported with both', () async {
      final (catalog, _) = await startLibrary();
      late Map<String, Object?> response;
      final reported = await _reported(() async {
        response = await _callFromModel(catalog, 'copiesOnShelf', {
          'title': 'Broken',
        });
      });
      expect(response['error'], {
        'code': 'EXECUTION_ERROR',
        'message': 'The function copiesOnShelf failed.',
      });
      expect('$response', isNot(contains('/var/library')));
      expect('$response', isNot(contains('#0')));
      expect(reported.single.exception, isA<StateError>());
      expect('${reported.single.stack}', contains('library_app.dart'));
    });

    testWidgets('in a reply of the conversation: the value goes back to the '
        'model in the next turn', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = MockChatModel()
        ..respondStream([
          block('Let me look.', [
            {
              'version': '1.0',
              'callRendererFunction': {
                'functionCallId': 'shelf-1',
                'callFunction': {
                  '@call': 'copiesOnShelf',
                  'catalogId': catalog.id,
                  'args': {'title': 'Dune'},
                },
              },
            },
          ]),
        ])
        ..respondStream(['Three copies.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('Is Dune in?'));
      await drain(tester, conversation);
      expect(model.prompts, hasLength(2));
      final turn = model.prompts.last.messages.last.text;
      expect(turn, contains('"rendererFunctionResponse"'));
      expect(turn, contains('"functionCallId":"shelf-1"'));
      expect(turn, contains('"value":3'));
    });
  });

  group('the prompts', () {
    Future<String> system(WidgetTester tester, {required int window}) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = MockChatModel()..respondStream(['ok']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
        capabilities: ModelCapabilities(contextWindow: window),
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('x'));
      return model.prompts.last.messages.first.text;
    }

    testWidgets('Express names each function with its arguments and '
        'description, and lets the model call only those it may', (
      tester,
    ) async {
      final prompt = await system(tester, window: 8192);
      expect(prompt, contains('• lateFee(days)'));
      expect(
        prompt,
        contains('  - Description: The late fee of a book returned late'),
      );
      expect(prompt, contains('  - days: How many days late the book is.'));
      expect(prompt, contains('• copiesOnShelf(title)'));
      expect(prompt, contains('• placeOf(title)'));
      final callable = RegExp(
        r'Only these functions can be called this way: (.*)\.',
      ).firstMatch(prompt)![1]!;
      expect(callable, contains('`copiesOnShelf`'));
      expect(callable, contains('`placeOf`'));
      expect(callable, isNot(contains('lateFee')));
    });

    testWidgets("JSON names each function in the app's catalog schema", (
      tester,
    ) async {
      final prompt = await system(tester, window: 128000);
      expect(prompt, contains('"lateFee"'));
      expect(prompt, contains('"How many copies of a book are on the shelf"'));
      expect(prompt, contains('"allowedCallers":"agentOnly"'));
    });

    testWidgets('a reply calling a function in a value compiles from Express '
        'and is drawn', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = MockChatModel()
        ..respondStream([
          'The fee.\n<a2ui>\nsurface("fee")\n'
              'root = BookEdition(lateFee(days=2))\n</a2ui>\n',
        ])
        ..respondStream(['Not asked.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
        format: const A2uiAgentReplyFormat(ExpressFormatFactory()),
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('The fee'));
      await drain(tester, conversation);
      expect(textsOf(conversation, A2uiEntryKind.error), isEmpty);
      await showSurface(tester, surfacesOf(conversation).single);
      expect(find.textContaining('€0.50'), findsOneWidget);
    });
  });
}
