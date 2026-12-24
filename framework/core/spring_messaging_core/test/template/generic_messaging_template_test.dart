import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../app/journal.dart';
import '../app/note.dart';
import '../spring_gen/template/generic_messaging_template.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class GenericMessagingTemplateTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late ApplicationContext context;

  @Autowired()
  late Journal journal;

  @BeforeEach()
  void clearJournal() => journal.entries.clear();

  @Test()
  Future<void> aMessageGoesWithItsDestinationAmongItsHeaders() async {
    final reply = await messagingTemplate.sendAndReceive(
      'template/echo',
      GenericMessage('milk', const {'author': 'Ann'}),
    );
    expect(reply?.payload, 'milk');
    expect(reply?.headers, {
      'author': 'Ann',
      MessageHeaders.destinationHeader: 'template/echo',
    });
  }

  @Test()
  Future<void> aValueGoesWithTheHeadersGivenAsThePostProcessorLeavesIt() async {
    await messagingTemplate.convertAndSend(
      'template/journal',
      'milk',
      headers: {'author': 'Ann'},
      postProcessor: (message) => message.withHeaders({'page': 2}),
    );
    expect(journal.entries, ['milk by Ann, page 2']);
  }

  @Test()
  Future<void> aValueIsConvertedOnItsWayAndItsReplyOnTheWayBack() async {
    final reply = await messagingTemplate.convertSendAndReceive<Note>(
      'template/shout',
      const Note('milk', author: 'Ann'),
    );
    expect(reply?.text, 'MILK');
    expect(reply?.author, 'Ann');
  }

  @Test()
  Future<void> aReplyThatDoesNotConvertFailsTheRequest() async {
    await expectLater(
      messagingTemplate.convertSendAndReceive<int>('template/echo', 'milk'),
      throwsA(
        isA<MessageConversionException>().having(
          (exception) => exception.message,
          'message',
          'Cannot convert the reply from template/echo (String) to int',
        ),
      ),
    );
  }

  @Test()
  Future<void> aReplyThatAlreadyIsOfTheTypeAskedForIsTakenAsItIs() async {
    final reply = await messagingTemplate.convertSendAndReceive<Note>(
      'template/first',
      null,
    );
    expect(reply?.text, 'milk');
  }

  @Test()
  Future<void> aReplyTheConverterFailsOnFailsTheRequestWithItsCause() async {
    await expectLater(
      messagingTemplate.convertSendAndReceive<Note>('template/malformed', null),
      throwsA(
        isA<MessageConversionException>()
            .having(
              (exception) => exception.message,
              'message',
              'Cannot convert the reply from template/malformed (String) to '
                  'Note',
            )
            .having(
              (exception) => exception.cause,
              'cause',
              isNotNull,
            ),
      ),
    );
  }

  @Test()
  Future<void> aValueTheConverterFailsOnFailsTheSendWithItsCause() async {
    await expectLater(
      messagingTemplate.convertAndSend('template/journal', Object()),
      throwsA(
        isA<MessageConversionException>()
            .having(
              (exception) => exception.message,
              'message',
              'Cannot write a payload of type Object',
            )
            .having(
              (exception) => exception.cause,
              'cause',
              isNotNull,
            ),
      ),
    );
  }

  @Test()
  Future<void> theFailureOfAHandlerIsTheFailureOfTheRequest() async {
    await expectLater(
      messagingTemplate.convertSendAndReceive<String>('template/fail', null),
      throwsA(
        isA<MessageDeliveryException>()
            .having(
              (exception) => exception.cause,
              'cause',
              isStateError,
            )
            .having(
              (exception) => exception.failedMessage?.headers.destination,
              'destination of the failed message',
              'template/fail',
            ),
      ),
    );
  }

  @Test()
  Future<void> aChannelBeanIsFoundByItsName() async {
    final byBeanName = GenericMessagingTemplate(
      destinationResolver: BeanFactoryChannelResolver(context),
    );
    await byBeanName.convertAndSend('inbox', 'milk');
    expect(journal.entries, ['inbox: milk']);
  }

  @Test()
  Future<void> aNameOfNoChannelBeanFailsTheSend() async {
    final byBeanName = GenericMessagingTemplate(
      destinationResolver: BeanFactoryChannelResolver(context),
    );
    await expectLater(
      byBeanName.convertAndSend('nowhere', 'milk'),
      throwsA(
        isA<DestinationResolutionException>().having(
          (exception) => exception.message,
          'message',
          'No channel bean named "nowhere"',
        ),
      ),
    );
    await expectLater(
      byBeanName.convertAndSend('journal', 'milk'),
      throwsA(
        isA<DestinationResolutionException>().having(
          (exception) => exception.message,
          'message',
          'The bean "journal" (Journal) is not a MessageChannel',
        ),
      ),
    );
  }
}

void main() => runSpringTests();
