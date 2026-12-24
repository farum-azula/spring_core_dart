import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../spring_gen/handler/exception_handlers.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class ExceptionHandlersTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @CapturedOutput()
  late CapturedLogs logs;

  Future<String?> _replyFrom(String destination) =>
      messagingTemplate.convertSendAndReceive<String>(destination, null);

  @Test()
  Future<void> theParameterNamesTheTypeOfTheExceptions() async {
    final reply = await _replyFrom('failing/format');
    expect(reply, 'malformed: not a note');
  }

  @Test()
  Future<void> aRepeatedAnnotationNamesSeveralTypes() async {
    final afterTimeout = await _replyFrom('failing/timeout');
    expect(afterTimeout, 'unavailable');
    final afterStateError = await _replyFrom('failing/state');
    expect(afterStateError, 'unavailable');
  }

  @Test()
  Future<void> aHandlerTakesTheMessageBesideTheException() async {
    final reply = await messagingTemplate.convertSendAndReceive<String>(
      'failing/argument',
      'milk',
    );
    expect(reply, 'invalid: no text in "milk" at failing/argument');
  }

  @Test()
  Future<void> theExceptionGoesToTheParameterDeclaredAsOne() async {
    final reply = await messagingTemplate.convertSendAndReceive<String>(
      'failing/unimplemented',
      'milk',
    );
    expect(reply, 'later: no drafts yet for "milk"');
  }

  @Test()
  Future<void> theHandlerOfTheNearestTypeIsCalled() async {
    final reply = await _replyFrom('failing/range');
    expect(reply, 'out of range: too long');
  }

  @Test()
  Future<void> aHandlerTakesTheSubtypesOfItsType() async {
    final reply = await _replyFrom('failing/index');
    expect(reply, 'out of range: Index out of range');
  }

  @Test()
  Future<void> theHandlersOfAControllerComeBeforeThoseOfTheAdviceBeans() async {
    final reply = await _replyFrom('failing/timeout');
    expect(reply, 'unavailable');
  }

  @Test()
  Future<void>
  theAdviceOfTheLowestOrderThatAppliesAnswersForAController() async {
    final reply = await _replyFrom('failing/unsupported');
    expect(reply, 'this controller: no drafts');
  }

  @Test()
  Future<void> anAdviceIsNarrowedByTheLibrariesOfTheControllers() async {
    final reply = await _replyFrom('drafts/unsupported');
    expect(reply, 'this directory: no drafts');
  }

  @Test()
  Future<void> anAdviceIsNarrowedByTheAnnotationsOfTheControllers() async {
    final reply = await _replyFrom('scoped/unsupported');
    expect(reply, 'the scoped controllers: no drafts');
  }

  @Test()
  Future<void> anAdviceOfEveryControllerAnswersForTheOthers() async {
    final reply = await _replyFrom('advised/unsupported');
    expect(reply, 'every controller: no drafts');
  }

  @Test()
  Future<void> onlyAnAdviceOfEveryControllerAnswersForAFunction() async {
    final reply = await _replyFrom('functions/unsupported');
    expect(reply, 'every controller: no drafts');
  }

  @Test()
  Future<void> theFailureAHandlerOfItFailsOnStaysInTheLog() async {
    await expectLater(
      messagingTemplate.convertAndSend('advised/unsupported', null),
      throwsA(isA<DestinationResolutionException>()),
    );
    final record = logs.atLevel(SpringLogLevel.error).single;
    expect(
      record.message,
      'FailuresAdvice.unsupported failed while it handled the failure of '
      'AdvisedController.unsupported',
    );
    expect(record.error, isUnsupportedError);
  }

  @Test()
  Future<void> anExceptionNoHandlerTakesIsThrownToTheSender() async {
    await expectLater(
      _replyFrom('failing/unknown'),
      throwsA(
        isA<MessageDeliveryException>().having(
          (exception) => exception.cause.toString(),
          'cause',
          'Exception: unknown',
        ),
      ),
    );
  }
}

void main() => runSpringTests();
