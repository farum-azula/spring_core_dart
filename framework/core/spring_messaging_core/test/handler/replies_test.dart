import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../app/journal.dart';
import '../spring_gen/handler/replies.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class RepliesTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late Journal journal;

  @BeforeEach()
  void clearJournal() => journal.entries.clear();

  @Test()
  Future<void> aResultGoesToTheDestinationOfItsClass() async {
    await messagingTemplate.convertAndSend('replies/add', 'milk');
    expect(journal.entries, ['board: milk by null']);
  }

  @Test()
  Future<void> aDestinationTakesTheVariablesOfTheRoute() async {
    await messagingTemplate.convertAndSend('replies/rooms/kitchen/add', 'milk');
    expect(journal.entries, ['room kitchen: milk', 'board: milk by null']);
  }

  @Test()
  Future<void> aNullResultSendsNothingToADestination() async {
    await messagingTemplate.convertAndSend('replies/skip', null);
    expect(journal.entries, isEmpty);
  }

  @Test()
  Future<void> aMessageGoesAsItIs() async {
    await messagingTemplate.convertAndSend('replies/forward', 'milk');
    expect(journal.entries, ['board: milk by the forwarder']);
  }

  @Test()
  Future<void> aRequestGetsTheResultAndTheDestinationsNothing() async {
    final reply = await messagingTemplate.convertSendAndReceive<String>(
      'replies/add',
      'milk',
    );
    expect(reply, 'milk');
    expect(journal.entries, isEmpty);
  }

  @Test()
  Future<void> aFutureIsAwaitedBeforeItsResultIsSent() async {
    journal.entries.addAll(['milk', 'bread']);
    final reply = await messagingTemplate.convertSendAndReceive<int>(
      'replies/count',
      null,
    );
    expect(reply, 2);
  }

  @Test()
  Future<void> aNullResultAnswersARequestAtOnce() async {
    final reply = await messagingTemplate.sendAndReceive(
      'replies/find/bread',
      GenericMessage(null),
    );
    expect(reply, isNotNull);
    expect(reply?.payload, isNull);
    final converted = await messagingTemplate.convertSendAndReceive<String>(
      'replies/find/bread',
      null,
    );
    expect(converted, isNull);
  }

  @Test()
  Future<void> toAStreamRequestAResultIsAStreamOfOneAndNullOfNone() async {
    final found = await messagingTemplate
        .convertSendAndReceiveStream<String>('replies/find/milk', null)
        .toList();
    expect(found, ['found milk']);
    final missing = await messagingTemplate
        .convertSendAndReceiveStream<String>('replies/find/bread', null)
        .toList();
    expect(missing, isEmpty);
  }

  @Test()
  Future<void> aResultWithNowhereToGoFailsTheMessage() async {
    await expectLater(
      messagingTemplate.convertAndSend('replies/count', null),
      throwsA(
        isA<DestinationResolutionException>().having(
          (exception) => exception.message,
          'message',
          'RepliesController.count returned a value to send on, but the '
              'message has no reply channel and its @SendTo() no destination',
        ),
      ),
    );
  }
}

void main() => runSpringTests();
