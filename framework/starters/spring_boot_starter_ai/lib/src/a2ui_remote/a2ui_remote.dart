import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/a2ui_remote/a2ui_remote.spring.dart';

/// The client of an A2UI agent on a server, scanned in this folder: the
/// `A2uiAgentClient` of the group `a2ui`. In the build only when
/// `spring.ai.a2ui.remote-agent.enabled` is true.
@ComponentScan()
final BeanModule a2uiRemoteBeans = $a2uiRemoteBeans;
