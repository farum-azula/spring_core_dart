import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/a2ui_protocol/a2ui_protocol.spring.dart';

/// What an A2UI agent and its client send each other, scanned in this
/// folder: the JSON of `A2uiClientMessage` and `A2uiAgentEvent`. Imported
/// by the agent's module and by its client's.
@ComponentScan()
final BeanModule a2uiProtocolBeans = $a2uiProtocolBeans;
