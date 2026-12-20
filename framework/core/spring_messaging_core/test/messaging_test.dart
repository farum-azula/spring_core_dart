// The spring-messaging base: destination patterns, and the method
// message handler over hand-written bean definitions (what the generator
// records): routes, arguments, results, exception handlers, interceptors,
// and the problems that stop the start.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

final class _Notes {
  final calls = <String>[];
}

final class _Errors {}

final class NoteNotFound implements Exception {}

final class _Recorded implements MessageReturnValueHandler {
  final values = <Object?>[];

  @override
  bool supportsReturnType(MessageReturnType returnType) =>
      returnType.type.type == String;

  @override
  void handleReturnValue(
    Object? value,
    MessageReturnType returnType,
    GenericMessage<Object?> message,
  ) => values.add(value);
}

final class _Order with MessageHandlerInterceptor {
  _Order(this.log, {this.stop = false});

  final List<String> log;
  final bool stop;

  @override
  bool preHandle(GenericMessage<Object?> message, MessageEndpoint h) {
    log.add('pre ${h.description.split('.').last}');
    return !stop;
  }

  @override
  void postHandle(
    GenericMessage<Object?> message,
    MessageEndpoint h,
    Object? result,
  ) => log.add('post $result');

  @override
  void afterCompletion(
    GenericMessage<Object?> message,
    MessageEndpoint h,
    Object? error,
  ) => log.add('after ${error.runtimeType}');
}

final class _Text {
  _Text(this.text);
  final String text;
}

final class _NotBlank implements Validator {
  @override
  bool supports(Object target) => target is _Text;

  @override
  void validate(Object target, Errors errors) {
    if ((target as _Text).text.isEmpty) {
      errors.reject('blank');
    }
  }
}

IntrospectedMethod<_Notes> _method(
  String name,
  List<Object> annotations, {
  List<IntrospectedParameter> parameters = const [],
  TypeInfo<Object?>? returns,
  bool isFuture = false,
  Object? Function(_Notes notes, List<Object?> arguments)? invoke,
  Object? Function(_Notes, List<Object?>, Map<Symbol, Object?>)? invokeNamed,
}) => IntrospectedMethod<_Notes>(
  name,
  invoke:
      invoke ??
      (notes, arguments) {
        notes.calls.add('$name $arguments');
        return returns == null ? null : '$name done';
      },
  invokeNamed: invokeNamed,
  parameters: parameters,
  returnTypeInfo: returns,
  isVoid: returns == null,
  isFuture: isFuture,
  annotations: annotations,
);

void main() {
  group('DestinationPattern', () {
    test('variables, a regular expression, the rest', () {
      final pattern = DestinationPattern.parse('notes/{id}/tags/{tag:[a-z]+}');
      expect(pattern.match('notes/12/tags/home'), {'id': '12', 'tag': 'home'});
      expect(pattern.match('notes/12/tags/Home'), isNull);
      expect(pattern.match('notes/1/2/tags/home'), isNull);
      expect(pattern.variableNames, ['id', 'tag']);
      expect(DestinationPattern.parse('files/*').match('files/a/b'), isEmpty);
      expect(DestinationPattern.parse('notes').isExact, isTrue);
    });

    test('a separator of its own: callback data', () {
      final pattern = DestinationPattern.parse('delete:{id}', separator: ':');
      expect(pattern.match('delete:42'), {'id': '42'});
      expect(pattern.match('delete:4:2'), isNull);
      expect(pattern.literalLength, 7);
    });

    test('a variable expression stays within its segment', () {
      final pattern = DestinationPattern.parse('files/{path:.+}');
      expect(pattern.match('files/a'), {'path': 'a'});
      expect(pattern.match('files/a/b'), isNull);
    });

    test('text and variables share a segment', () {
      final pattern = DestinationPattern.parse(r'note-{id:\d+}.json');
      expect(pattern.match('note-12.json'), {'id': '12'});
      expect(pattern.match('note-12xjson'), isNull);
      expect(pattern.match('note-x.json'), isNull);
    });

    test('a variable takes a segment of one character or more', () {
      final pattern = DestinationPattern.parse('notes/{id}');
      expect(pattern.match('notes/'), isNull);
      expect(pattern.match('notes/7'), {'id': '7'});
    });

    test('the rest follows what its segment starts with', () {
      final named = DestinationPattern.parse('files/{name}*');
      expect(named.match('files/a.txt'), {'name': 'a.txt'});
      expect(named.match('files/a/b'), {'name': 'a'});
      final rest = DestinationPattern.parse('notes/*');
      expect(rest.match('notes'), isNull);
      expect(rest.match('notes/'), isEmpty);
    });

    test('an empty separator is refused', () {
      expect(
        () => DestinationPattern.parse('notes', separator: ''),
        throwsArgumentError,
      );
    });

    test('malformed patterns', () {
      for (final bad in ['notes/{id', 'a/*/b', '{1x}', '{id}/{id}']) {
        expect(
          () => DestinationPattern.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });

  group('MethodMessageHandler', () {
    late _Notes notes;
    late _Recorded results;
    final log = <String>[];

    MethodMessageHandler handler(
      List<IntrospectedMethod<_Notes>> methods, {
      List<IntrospectedMethod<_Errors>> advice = const [],
      List<MessageHandlerInterceptor> interceptors = const [],
      Validator? validator,
    }) {
      notes = _Notes();
      results = _Recorded();
      log.clear();
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Notes>(
            name: 'notes',
            create: (_) => notes,
            annotations: const [Controller()],
            annotatedMethods: methods,
          ),
        );
      if (advice.isNotEmpty) {
        factory.registerBeanDefinition(
          BeanDefinition<_Errors>(
            name: 'errors',
            create: (_) => _Errors(),
            annotations: const [ControllerAdvice()],
            annotatedMethods: advice,
          ),
        );
      }
      return MethodMessageHandler(
        beanFactory: factory,
        returnValueHandlers: [results],
        interceptors: interceptors,
        validator: validator,
      )..afterPropertiesSet();
    }

    GenericMessage<Object?> to(String destination, [Object? payload]) =>
        GenericMessage(payload, {MessageHeaders.destination: destination});

    test('a destination variable, converted; the result handled', () async {
      final messages = handler([
        _method(
          'done',
          [const MessageMapping('notes/{id}/done')],
          parameters: [
            const IntrospectedParameter(
              'id',
              type: ClassType<int>(),
              annotations: [DestinationVariable()],
            ),
          ],
          returns: const ClassType<String>(),
        ),
      ]);
      expect(await messages.handleMessage(to('notes/12/done')), isTrue);
      expect(notes.calls, ['done [12]']);
      expect(results.values, ['done done']);
      expect(await messages.handleMessage(to('elsewhere')), isFalse);
    });

    test(
      'the payload, a header, the headers, the message, a default',
      () async {
        final messages = handler([
          _method(
            'note',
            [const MessageMapping('note')],
            parameters: [
              const IntrospectedParameter('count', type: ClassType<int>()),
              const IntrospectedParameter(
                'source',
                type: ClassType<String>(nullable: true),
                annotations: [Header('source')],
              ),
              const IntrospectedParameter(
                'headers',
                type: ClassType<MessageHeaders>(),
              ),
              const IntrospectedParameter(
                'message',
                type: ClassType<GenericMessage<Object?>>(),
              ),
              const IntrospectedParameter(
                'limit',
                type: ClassType<int>(),
                symbol: #limit,
                annotations: [Header('limit')],
              ),
            ],
            // Without the optional named argument the method is called
            // positionally, and the parameter keeps its default.
            invoke: (notes, positional) {
              notes.calls.add('${positional[0]} ${positional[1]} default');
              return null;
            },
            invokeNamed: (notes, positional, named) {
              final headers = positional[2]! as MessageHeaders;
              final message = positional[3]! as GenericMessage<Object?>;
              notes.calls.add(
                '${positional[0]} ${positional[1]} '
                '${headers.destinationValue} ${message.payload} '
                '${named[#limit]}',
              );
              return null;
            },
          ),
        ]);
        await messages.handleMessage(
          GenericMessage<Object?>('3', {
            MessageHeaders.destination: 'note',
            'source': 'chat',
          }),
        );
        await messages.handleMessage(
          GenericMessage<Object?>('4', {
            MessageHeaders.destination: 'note',
            'limit': '5',
          }),
        );
        expect(notes.calls, ['3 chat default', '4 null note 4 5']);
      },
    );

    test(
      'a value that does not convert is a MessageConversionException',
      () async {
        final messages = handler([
          _method(
            'done',
            [const MessageMapping('notes/{id}')],
            parameters: [
              const IntrospectedParameter(
                'id',
                type: ClassType<int>(),
                annotations: [DestinationVariable()],
              ),
            ],
          ),
        ]);
        await expectLater(
          messages.handleMessage(to('notes/abc')),
          throwsA(isA<MessageConversionException>()),
        );
      },
    );

    test(
      'the more specific route first, then the order of the methods',
      () async {
        final messages = handler([
          _method('byId', [const MessageMapping('notes/{id}')]),
          _method('fresh', [const MessageMapping('notes/new')]),
          _method('any', [const MessageMapping()]),
        ]);
        await messages.handleMessage(to('notes/new'));
        await messages.handleMessage(to('notes/7'));
        await messages.handleMessage(to('other'));
        expect(notes.calls, ['fresh []', 'byId []', 'any []']);
        expect(
          [
            for (final h in messages.handlerMethods)
              h.endpoint.description.split('.').last,
          ],
          [
            'fresh',
            'byId',
            'any',
          ],
        );
      },
    );

    test('a Future result is awaited before it is handled', () async {
      final messages = handler([
        _method(
          'later',
          [const MessageMapping('later')],
          returns: const ClassType<String>(),
          isFuture: true,
          invoke: (notes, arguments) async => 'later done',
        ),
      ]);
      await messages.handleMessage(to('later'));
      expect(results.values, ['later done']);
    });

    test('the problems stop the start, all of them', () {
      expect(
        () => handler([
          _method(
            'count',
            [const MessageMapping('a')],
            returns: const ClassType<int>(),
          ),
          _method('broken', [const MessageMapping('b/{id')]),
          _method('twice', [
            const MessageMapping('c'),
            const MessageMapping('d'),
          ]),
          _method('first', [const MessageMapping('same')]),
          _method('second', [const MessageMapping('same')]),
          _method('vague', [const MessageExceptionHandler()]),
        ]),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf([
              contains(
                '_Notes.count returns int, which no return value '
                'handler takes',
              ),
              contains('_Notes.broken: An unclosed { in "b/{id"'),
              contains('_Notes.twice has several message mappings'),
              contains(
                'Ambiguous mapping: _Notes.first and _Notes.second '
                "both map @MessageMapping('same')",
              ),
              contains(
                '@MessageExceptionHandler _Notes.vague: give the '
                'exception types',
              ),
            ]),
          ),
        ),
      );
    });

    group('exceptions', () {
      IntrospectedMethod<_Notes> failing() => _method(
        'find',
        [const MessageMapping('find')],
        invoke: (notes, arguments) => throw NoteNotFound(),
      );

      test("the controller's handler of the most specific type", () async {
        final messages = handler([
          failing(),
          _method(
            'anything',
            [const MessageExceptionHandler()],
            parameters: [
              const IntrospectedParameter('e', type: ClassType<Object>()),
            ],
            returns: const ClassType<String>(),
            invoke: (notes, arguments) => 'anything',
          ),
          _method(
            'notFound',
            [const MessageExceptionHandler()],
            parameters: [
              const IntrospectedParameter(
                'e',
                type: ClassType<NoteNotFound>(),
              ),
              const IntrospectedParameter(
                'message',
                type: ClassType<GenericMessage<Object?>>(),
              ),
            ],
            returns: const ClassType<String>(),
            invoke: (notes, arguments) {
              final message = arguments[1]! as GenericMessage<Object?>;
              return 'not found at ${message.headers.destinationValue}';
            },
          ),
        ]);
        await messages.handleMessage(to('find'));
        expect(results.values, ['not found at find']);
      });

      test('then the advice; none: thrown', () async {
        final handled = handler(
          [failing()],
          advice: [
            IntrospectedMethod<_Errors>(
              'all',
              invoke: (errors, arguments) {
                log.add('advice ${arguments.single.runtimeType}');
                return null;
              },
              parameters: const [
                IntrospectedParameter('e', type: ClassType<NoteNotFound>()),
              ],
              isVoid: true,
              annotations: const [MessageExceptionHandler()],
            ),
          ],
        );
        await handled.handleMessage(to('find'));
        expect(log, ['advice NoteNotFound']);
        final unhandled = handler([failing()]);
        await expectLater(
          unhandled.handleMessage(to('find')),
          throwsA(isA<NoteNotFound>()),
        );
      });

      test('@Valid: MessageArgumentNotValidException', () async {
        final messages = handler([
          _method(
            'add',
            [const MessageMapping('add')],
            parameters: [
              const IntrospectedParameter(
                'text',
                type: ClassType<_Text>(),
                annotations: [Payload(), Valid()],
              ),
            ],
          ),
        ], validator: _NotBlank());
        await messages.handleMessage(to('add', _Text('milk')));
        expect(notes.calls, hasLength(1));
        await expectLater(
          messages.handleMessage(to('add', _Text(''))),
          throwsA(
            isA<MessageArgumentNotValidException>().having(
              (e) => e.bindingResult.allErrors.single.code,
              'code',
              'blank',
            ),
          ),
        );
      });
    });

    test('interceptors around the call, in order; false stops', () async {
      final ordered = handler(
        [
          _method(
            'note',
            [const MessageMapping('note')],
            returns: const ClassType<String>(),
          ),
        ],
        interceptors: [_Order(log)],
      );
      await ordered.handleMessage(to('note'));
      expect(log, ['pre note', 'post note done', 'after Null']);
      final stopped = handler(
        [
          _method('note', [const MessageMapping('note')]),
        ],
        interceptors: [_Order(log, stop: true)],
      );
      await stopped.handleMessage(to('note'));
      expect(log, ['pre note']);
      expect(notes.calls, isEmpty);
    });
  });

  group('the exception handlers a handler reads', () {
    IntrospectedMethod<_Errors> answer() => IntrospectedMethod<_Errors>(
      'answer',
      invoke: (errors, arguments) => 0,
      parameters: const [
        IntrospectedParameter('error', type: ClassType<NoteNotFound>()),
      ],
      returnTypeInfo: const ClassType<int>(),
      annotations: const [MessageExceptionHandler()],
    );

    DefaultListableBeanFactory beans({Object? advice}) {
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Notes>(
            name: 'notes',
            create: (_) => _Notes(),
            annotations: const [Controller()],
            annotatedMethods: [
              _method('find', [const MessageMapping('find')]),
            ],
          ),
        )
        ..registerBeanDefinition(
          BeanDefinition<_Errors>(
            name: 'chat',
            create: (_) => _Errors(),
            annotations: const [Controller()],
            annotatedMethods: [
              IntrospectedMethod<_Errors>(
                'say',
                invoke: (errors, arguments) => null,
                isVoid: true,
                annotations: const [_ChatMapping('say')],
              ),
              answer(),
            ],
          ),
        );
      if (advice != null) {
        factory.registerBeanDefinition(
          BeanDefinition<_Errors>(
            name: 'advice',
            create: (_) => _Errors(),
            annotations: [advice],
            annotatedMethods: [answer()],
          ),
        );
      }
      return factory;
    }

    MethodMessageHandler plain(
      DefaultListableBeanFactory factory, {
      List<Type> adviceKinds = const [],
    }) => MethodMessageHandler(
      beanFactory: factory,
      accepts: (mapping) => mapping.runtimeType == MessageMapping,
      adviceKinds: adviceKinds,
    );

    final unhandledInt = throwsA(
      isA<StateError>().having(
        (error) => error.message,
        'message',
        contains('returns int, which no return value handler takes'),
      ),
    );

    test('not those of a controller it maps nothing of', () {
      expect(plain(beans()).afterPropertiesSet, returnsNormally);
    });

    test("a protocol's advice only when it names the advice's kind", () {
      expect(
        plain(beans(advice: const _ChatAdvice())).afterPropertiesSet,
        returnsNormally,
      );
      expect(
        plain(
          beans(advice: const _ChatAdvice()),
          adviceKinds: const [_ChatAdvice],
        ).afterPropertiesSet,
        unhandledInt,
      );
    });

    test('an advice whose scope takes none of its controllers: not', () {
      expect(
        plain(
          beans(advice: const ControllerAdvice.of(assignableTypes: [_Errors])),
        ).afterPropertiesSet,
        returnsNormally,
      );
      expect(
        plain(beans(advice: const ControllerAdvice())).afterPropertiesSet,
        unhandledInt,
      );
    });
  });
}

final class _ChatMapping extends MessageMapping {
  const _ChatMapping(super.destination);
}

final class _ChatAdvice extends ControllerAdvice implements ProtocolAdvice {
  const _ChatAdvice();
}
