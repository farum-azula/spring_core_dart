import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../app/journal.dart';
import '../app/moderation.dart';
import '../spring_gen/handler/final_controller.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class FinalControllerTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late Moderation moderation;

  @Autowired()
  late Journal journal;

  @Test()
  Future<void>
  aHandlerItsProxyDoesNotAdviseIsCalledOnTheControllerItself() async {
    final reply = await messagingTemplate.convertSendAndReceive<String>(
      'moderation/pending',
      null,
    );
    expect(reply, 'nothing pending');
  }

  @Test()
  Future<void>
  aHandlerNoInterfaceDeclaresIsCalledOnTheControllerItself() async {
    final reply = await messagingTemplate.convertSendAndReceive<String>(
      'moderation/hours',
      null,
    );
    expect(reply, 'open until six');
  }

  @Test()
  Future<void> aHandlerItsProxyAdvisesIsNotCalledPastThatAdvice() async {
    Object? failure;
    try {
      await messagingTemplate.convertSendAndReceive<String>(
        'moderation/notes/7/remove',
        null,
      );
    } on MessageDeliveryException catch (exception) {
      failure = exception.cause;
    }
    expect(
      failure,
      isA<AopConfigException>().having(
        (exception) => exception.message,
        'message',
        'Cannot call ModerationController.remove past its proxy '
            r'_$ModerationControllerProxy: the proxy is only the interfaces '
            'of the bean and advises remove, so a call of the bean itself '
            'would skip that advice. Let the proxy take the call (declare '
            'the class without final or sealed, and build without '
            'aop_proxies: interfaces), or move the advised work to a bean '
            'this one calls.',
      ),
    );
    expect(journal.entries, isNot(contains('removed 7')));
  }

  @Test()
  void theSameMethodCalledThroughTheInterfaceRunsItsAdvice() {
    expect(moderation.remove(8), 'removed 8');
    expect(
      journal.entries,
      containsAllInOrder(['journaled remove', 'removed 8']),
    );
  }
}

void main() => runSpringTests();
