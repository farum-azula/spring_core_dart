import 'package:spring_boot_starter_ai/src/a2ui_remote/a2ui_agent_client.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The client of an A2UI agent on a server: the `A2uiAgentClient` of the
/// group `a2ui`, with `spring.ai.a2ui.remote-agent.enabled: true`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.a2ui.remote-agent.enabled',
  havingValue: 'true',
)
@ImportHttpServices(group: 'a2ui', types: [A2uiAgentClient])
class A2uiRemoteAgentConfiguration {}
