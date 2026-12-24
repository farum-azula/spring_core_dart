import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../protocol/chatter_argument_resolver.dart';
import 'broken_handlers.dart';
import 'limit_interceptor.dart';

void main() {
  test('every mistake of the handlers stops the start, in one report', () {
    const ApplicationContextRunner().withUserConfiguration(brokenHandlers).run((
      context,
    ) {
      final messageHandler = MethodMessageHandler(
        beanFactory: context.context.beanFactory,
        registrations: const [
          MessageEndpointRegistration(
            MessageMapping('broken/count'),
            FunctionEndpoint(
              'the count',
              _count,
              annotations: [SendTo()],
            ),
          ),
        ],
        argumentResolvers: const [ChatterArgumentResolver()],
        interceptors: const [LimitInterceptor()],
      );
      expect(
        messageHandler.afterPropertiesSet,
        throwsA(
          isStateError.having(
            (error) => error.message,
            'message',
            _report,
          ),
        ),
      );
    });
  });

  test('a handler that has not started says so', () {
    const ApplicationContextRunner().run((context) {
      final messageHandler = MethodMessageHandler(
        beanFactory: context.context.beanFactory,
      );
      expect(
        () => messageHandler.handleMessage(GenericMessage('milk')),
        throwsA(
          isStateError.having(
            (error) => error.message,
            'message',
            startsWith('The MethodMessageHandler has not started'),
          ),
        ),
      );
    });
  });
}

int _count(GenericMessage<Object?> message) => 0;

const _report = '''
Invalid message handlers:
  - BrokenController.twice: has several message mappings; use one
  - BrokenController.mismatch: @MessageExceptionHandler<StateError>() handles what its parameter String text cannot take: declare the parameter as a supertype of StateError, or mark it @Payload() when it is the payload
  - BrokenController.nameless: @MessageExceptionHandler() names no type of exceptions: name it (@MessageExceptionHandler<MyException>()), or take the exception as a parameter
  - Ambiguous exception handlers: BrokenController.noteThrown and BrokenController.noteThrownAgain both handle Note
  - BrokenController.result: returns String, which no return value handler takes
  - BrokenController.sendTo: @SendTo(['broken/board']) sends through a messaging template, and its handler has none: declare a GenericMessagingTemplate bean (a MethodMessageHandler made by hand takes it as messagingTemplate:)
  - BrokenController.command: no route compiler knows the mapping ChatCommand
  - BrokenController.limited: @Limited(0) lets no message through
  - BrokenController.who: a Chatter is never missing: chatter is nullable
  - BrokenController.unchecked: @Valid() on parameter note is checked by a validator, and its handler has none: declare a Validator bean (a MethodMessageHandler made by hand takes it as validator:)
  - BrokenController.variable: @DestinationVariable() parameter note is a Note, and a variable of a destination is text that nothing converts to it: take a String, a number, a bool, an enum, or register a converter from String with the ConversionService
  - the count: @SendTo() sends a result on, and none is returned: declare what is returned (a FunctionEndpoint takes it as returnType:)
  - Ambiguous mapping: BrokenController.sound and BrokenController.same both map @MessageMapping('broken/same')
  - Ambiguous mapping: @MessageMapping('broken/notes/{id}/tags') of BrokenController.tagsOf and @MessageMapping('broken/notes/{note}/tags') of BrokenController.tagsOfTheSame take the same messages''';
