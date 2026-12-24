import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../app/note.dart';
import '../spring_gen/handler/arguments.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class ArgumentsTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  Future<String?> _replyTo(
    String destination,
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) => messagingTemplate.convertSendAndReceive<String>(
    destination,
    payload,
    headers: headers,
  );

  @Test()
  Future<void> aPayloadIsConvertedToItsParameter() async {
    final reply = await _replyTo('arguments/payload', '3');
    expect(reply, 'count 3');
  }

  @Test()
  Future<void> aPayloadThatDoesNotConvertFailsTheMessage() async {
    await expectLater(
      _replyTo('arguments/payload', 'three'),
      throwsA(
        isA<MessageConversionException>().having(
          (exception) => exception.message,
          'message',
          'Cannot convert the payload to int for parameter count',
        ),
      ),
    );
  }

  @Test()
  Future<void> aPayloadThatConvertsToNothingIsMissing() async {
    await expectLater(
      _replyTo('arguments/payload', ' '),
      throwsA(
        isA<MessageHandlingException>().having(
          (exception) => exception.message,
          'message',
          'No payload for parameter count',
        ),
      ),
    );
  }

  @Test()
  Future<void> aParameterNothingElseFillsTakesThePayload() async {
    final reply = await _replyTo(
      'arguments/unannotated',
      const Note('milk', author: 'Ann'),
    );
    expect(reply, 'note milk by Ann');
  }

  @Test()
  Future<void> aHeaderIsGivenByItsName() async {
    final reply = await _replyTo(
      'arguments/header',
      null,
      headers: {'author': 'Ann'},
    );
    expect(reply, 'by Ann');
  }

  @Test()
  Future<void> aMissingHeaderFailsAParameterThatNeedsOne() async {
    await expectLater(
      _replyTo('arguments/header', null),
      throwsA(
        isA<MessageHandlingException>().having(
          (exception) => exception.message,
          'message',
          'No header author for parameter writer',
        ),
      ),
    );
  }

  @Test()
  Future<void>
  aMissingHeaderLeavesANullableParameterNullAndANamedOneItsDefault() async {
    final reply = await _replyTo('arguments/optional-headers', null);
    expect(reply, 'by null, page 1');
  }

  @Test()
  Future<void>
  aHeaderThatConvertsToNothingLeavesANamedParameterItsDefault() async {
    final reply = await _replyTo(
      'arguments/optional-headers',
      null,
      headers: {'author': 'Ann', 'page': ' '},
    );
    expect(reply, 'by Ann, page 1');
  }

  @Test()
  Future<void> aHeaderIsConvertedToItsParameter() async {
    final reply = await _replyTo(
      'arguments/optional-headers',
      null,
      headers: {'author': 'Ann', 'page': '3'},
    );
    expect(reply, 'by Ann, page 3');
  }

  @Test()
  Future<void> everyHeaderIsGivenToAHeadersParameter() async {
    final reply = await _replyTo(
      'arguments/headers',
      null,
      headers: {'author': 'Ann'},
    );
    expect(reply, 'by Ann to arguments/headers');
  }

  @Test()
  Future<void> aMessageParameterTakesThePayloadAsItsTypeArgument() async {
    final reply = await _replyTo('arguments/message', const Note('milk'));
    expect(reply, 'note milk to arguments/message');
  }

  @Test()
  Future<void> aParameterOfAKindOfMessageTakesAMessageOfThatKindOnly() async {
    final reply = await messagingTemplate.sendAndReceive(
      'arguments/error',
      ErrorMessage(StateError('closed')),
    );
    expect(reply?.payload, 'error: Bad state: closed');
    await expectLater(
      _replyTo('arguments/error', 'milk'),
      throwsA(
        isA<MessageHandlingException>().having(
          (exception) => exception.message,
          'message',
          'The message (GenericMessage<Object?>) is not the ErrorMessage '
              'of parameter message',
        ),
      ),
    );
  }

  @Test()
  Future<void> aDestinationVariableIsGivenByItsName() async {
    final reply = await _replyTo('arguments/notes/12', null);
    expect(reply, 'note 12');
  }

  @Test()
  Future<void> aDestinationVariableNamesAValueOfAnEnum() async {
    final byJsonForm = await _replyTo('arguments/priorities/now', null);
    expect(byJsonForm, 'priority urgent');
    final byName = await _replyTo('arguments/priorities/LATER', null);
    expect(byName, 'priority later');
  }

  @Test()
  Future<void>
  aDestinationVariableThatNamesNoValueOfItsEnumFailsTheMessage() async {
    await expectLater(
      _replyTo('arguments/priorities/never', null),
      throwsA(
        isA<MessageConversionException>().having(
          (exception) => exception.message,
          'message',
          'Cannot convert the destination variable {priority} to Priority '
              'for parameter priority',
        ),
      ),
    );
  }

  @Test()
  Future<void> aValidPayloadPasses() async {
    final reply = await _replyTo('arguments/valid', const Note('milk'));
    expect(reply, 'valid milk');
  }

  @Test()
  Future<void> aPayloadThatIsNotValidFailsTheMessage() async {
    await expectLater(
      _replyTo('arguments/valid', const Note(' ')),
      throwsA(
        isA<MessageArgumentNotValidException>()
            .having(
              (exception) => exception.bindingResult.fieldError('text')?.code,
              'the constraint text broke',
              'NotBlank',
            )
            .having(
              (exception) => '$exception',
              'text',
              'MessageArgumentNotValidException: The argument note is not '
                  'valid: 1 error (text: must not be blank)',
            ),
      ),
    );
  }

  @Test()
  Future<void> everyElementOfAValidListIsChecked() async {
    final reply = await _replyTo(
      'arguments/valid-notes',
      const [Note('milk'), Note('eggs')],
    );
    expect(reply, 'valid 2');
    await expectLater(
      _replyTo('arguments/valid-notes', const [Note('milk'), Note(' ')]),
      throwsA(
        isA<MessageArgumentNotValidException>().having(
          (exception) => exception.message,
          'message',
          'The argument notes[1] is not valid: 1 error (text: must not be '
              'blank)',
        ),
      ),
    );
  }

  @Test()
  Future<void> validationGroupsCheckTheirOwnConstraintsOnly() async {
    final reply = await _replyTo(
      'arguments/signed',
      const Note(' ', author: 'Ann'),
    );
    expect(reply, 'signed by Ann');
    await expectLater(
      _replyTo('arguments/signed', const Note('milk')),
      throwsA(
        isA<MessageArgumentNotValidException>().having(
          (exception) => exception.bindingResult.fieldError('author')?.code,
          'the constraint author broke',
          'NotNull',
        ),
      ),
    );
  }
}

void main() => runSpringTests();
