import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../app/journal.dart';
import '../app/note.dart';
import '../spring_gen/handler/streams.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class StreamsTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late Journal journal;

  @BeforeEach()
  void clearJournal() => journal.entries.clear();

  @Test()
  Future<void> aStreamGoesInAndOutElementByElement() async {
    await messagingTemplate.convertAndSend(
      'streams/import',
      Stream.fromIterable(const [Note('milk'), Note('bread')]),
    );
    expect(journal.entries, ['board: milk', 'board: bread']);
  }

  @Test()
  Future<void> eachElementIsReadAsTheTypeOfTheStream() async {
    await messagingTemplate.convertAndSend(
      'streams/import',
      Stream.fromIterable(const ['{"text": "milk"}']),
    );
    expect(journal.entries, ['board: milk']);
  }

  @Test()
  Future<void> anElementThatCannotBeReadFailsTheMessage() async {
    await expectLater(
      messagingTemplate.convertAndSend(
        'streams/import',
        Stream.fromIterable(const ['{"text": "milk"}', 'no note']),
      ),
      throwsA(isA<MessageConversionException>()),
    );
    expect(journal.entries, ['board: milk']);
  }

  @Test()
  Future<void> aSingleValueIsAStreamOfOne() async {
    await messagingTemplate.convertAndSend(
      'streams/import',
      const Note('milk'),
    );
    expect(journal.entries, ['board: milk']);
  }

  @Test()
  Future<void> aStreamParameterWithoutAPayloadFailsTheMessage() async {
    await expectLater(
      messagingTemplate.convertAndSend('streams/import', null),
      throwsA(
        isA<MessageHandlingException>().having(
          (exception) => exception.message,
          'message',
          'No payload for parameter notes',
        ),
      ),
    );
  }

  @Test()
  Future<void> aListParameterWaitsForEveryElement() async {
    final count = await messagingTemplate.convertSendAndReceive<String>(
      'streams/count',
      Stream.fromIterable(const [Note('milk'), '{"text": "bread"}']),
      headers: {'author': 'Ann'},
    );
    expect(count, '2 notes by Ann');
  }

  @Test()
  Future<void> aMessageOfAListWaitsForEveryElementToo() async {
    final reply = await messagingTemplate.convertSendAndReceive<String>(
      'streams/batch',
      Stream.fromIterable(const [Note('milk'), Note('bread')]),
    );
    expect(reply, '2 notes to streams/batch');
  }

  @Test()
  Future<void> anIterableParameterTakesTheElementsAsTheyCame() async {
    final size = await messagingTemplate.convertSendAndReceive<int>(
      'streams/size',
      Stream.fromIterable(const [
        'milk',
        2,
        Note('bread'),
      ]),
    );
    expect(size, 3);
  }

  @Test()
  Future<void> aStreamForAParameterOfOneValueFailsTheMessage() async {
    await expectLater(
      messagingTemplate.convertSendAndReceive<String>(
        'arguments/unannotated',
        Stream.fromIterable(const [Note('milk')]),
      ),
      throwsA(
        isA<MessageConversionException>().having(
          (exception) => exception.message,
          'message',
          'Cannot convert the payload to Note for parameter note',
        ),
      ),
    );
  }

  @Test()
  Future<void> aRequestForOneReplyGetsEveryElementAsAList() async {
    final all = await messagingTemplate.convertSendAndReceive<List<String>>(
      'streams/all',
      null,
      targetType: const ListType(ClassType<String>()),
    );
    expect(all, ['milk', 'bread']);
  }

  @Test()
  Future<void> aStreamRequestGetsEachElementThenTheEnd() async {
    final all = await messagingTemplate
        .convertSendAndReceiveStream<String>('streams/all', null)
        .toList();
    expect(all, ['milk', 'bread']);
  }

  @Test()
  Future<void> theFailureOfAStreamIsTheErrorOfItsReplies() async {
    await expectLater(
      messagingTemplate.convertSendAndReceiveStream<String>(
        'streams/failing',
        null,
      ),
      emitsInOrder([
        'milk',
        emitsError(
          isA<MessageDeliveryException>().having(
            (exception) => exception.cause,
            'cause',
            isStateError,
          ),
        ),
        emitsDone,
      ]),
    );
  }

  @Test()
  Future<void> cancellingTheRepliesStopsTheStreamOfTheHandler() async {
    final firstThree = await messagingTemplate
        .convertSendAndReceiveStream<int>('streams/endless', null)
        .take(3)
        .toList();
    expect(firstThree, [
      0,
      1,
      2,
    ]);
    await pumpEventQueue();
    expect(journal.entries, ['endless stopped']);
  }
}

void main() => runSpringTests();
