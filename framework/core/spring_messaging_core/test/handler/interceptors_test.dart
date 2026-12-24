import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../app/journal.dart';
import '../spring_gen/handler/interceptors.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class InterceptorsTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late Journal journal;

  @BeforeEach()
  void clearJournal() => journal.entries.clear();

  @Test()
  Future<void> theInterceptorsRunAroundTheHandlerTheFirstOutermost() async {
    await messagingTemplate.convertSendAndReceive<String>(
      'intercepted/add',
      'milk',
    );
    expect(journal.entries, [
      'outer before',
      'inner before',
      'handler',
      'inner after added milk',
      'outer after added milk',
      'inner completed, error: null',
      'outer completed, error: null',
    ]);
  }

  @Test()
  Future<void> anInterceptorThatStopsAMessageKeepsItFromTheHandler() async {
    await messagingTemplate.convertAndSend(
      'intercepted/add',
      'milk',
      headers: {'stopped-by': 'inner'},
    );
    expect(journal.entries, [
      'outer before',
      'inner before',
      'outer completed, error: null',
    ]);
  }

  @Test()
  Future<void> theFailureOfTheHandlerIsToldToEveryInterceptor() async {
    await expectLater(
      messagingTemplate.convertAndSend('intercepted/fail', null),
      throwsA(isA<MessageDeliveryException>()),
    );
    expect(journal.entries, [
      'outer before',
      'inner before',
      'inner completed, error: Bad state: closed',
      'outer completed, error: Bad state: closed',
    ]);
  }
}

void main() => runSpringTests();
