import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../spring_gen/handler/routing.test.spring.dart';

@SpringBootTest(application: 'test/app/notes_application.dart')
class RoutingTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late MethodMessageHandler messageHandler;

  Future<String?> _replyFrom(String destination) =>
      messagingTemplate.convertSendAndReceive<String>(destination, null);

  @Test()
  Future<void> aVariableOfThePatternIsConvertedToItsParameter() async {
    final reply = await _replyFrom('routing/notes/12');
    expect(reply, 'note 12');
  }

  @Test()
  Future<void> theMoreLiteralRouteWinsOverTheOneDeclaredFirst() async {
    final reply = await _replyFrom('routing/notes/pinned');
    expect(reply, 'pinned notes');
  }

  @Test()
  Future<void>
  withAsMuchTextTheNarrowerRouteWinsOverTheOnesDeclaredFirst() async {
    final numbered = await _replyFrom('routing/drafts/7');
    final named = await _replyFrom('routing/drafts/list');
    final below = await _replyFrom('routing/drafts/2026/list');
    expect(
      [
        numbered,
        named,
        below,
      ],
      [
        'draft number 7',
        'draft list',
        'drafts below',
      ],
    );
  }

  @Test()
  Future<void> anExpressionNarrowsItsVariable() async {
    final reply = await _replyFrom('routing/notes/12/tags/home');
    expect(reply, 'tag home of note 12');
    final handled = await messageHandler.handleMessage(
      GenericMessage(null, const {
        MessageHeaders.destinationHeader: 'routing/notes/12/tags/HOME',
      }),
    );
    expect(handled, isFalse);
  }

  @Test()
  Future<void> theRestTakesEverySegmentLeft() async {
    final reply = await _replyFrom('routing/files/2026/december/list.txt');
    expect(reply, 'file 2026/december/list.txt');
  }

  @Test()
  Future<void> aMessageNoRouteTakesIsNotHandled() async {
    final handled = await messageHandler.handleMessage(
      GenericMessage(null, const {
        MessageHeaders.destinationHeader: 'routing/nowhere',
      }),
    );
    expect(handled, isFalse);
  }

  @Test()
  Future<void> aControllerOfAnotherScopeIsLookedUpForEveryMessage() async {
    final first = await messagingTemplate.convertSendAndReceive<int>(
      'scoped/calls',
      null,
    );
    final second = await messagingTemplate.convertSendAndReceive<int>(
      'scoped/calls',
      null,
    );
    expect([first, second], [1, 1]);
  }

  @Test()
  void routesAreAskedByTheirTextThenTheNarrowerFirstThenAsDeclared() {
    final routes = [
      for (final mapped in messageHandler.mappedEndpoints)
        if (mapped.endpoint.beanName == 'routingController') '$mapped',
    ];
    expect(routes.join('\n'), _routes);
  }
}

void main() => runSpringTests();

const _routes = r'''
@MessageMapping('routing/notes/pinned') -> RoutingController.pinnedNotes
@MessageMapping('routing/notes/{id}/tags/{tag:[a-z]+}') -> RoutingController.tag
@MessageMapping('routing/drafts/{number:\d+}') -> RoutingController.draftNumbered
@MessageMapping('routing/drafts/{name}') -> RoutingController.draftNamed
@MessageMapping('routing/drafts/*') -> RoutingController.draftsBelow
@MessageMapping('routing/notes/{id}') -> RoutingController.note
@MessageMapping('routing/files/*') -> RoutingController.file''';
