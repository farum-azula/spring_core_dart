import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/toolsearch_decision/toolsearch_decision.spring.dart';

/// The `decision` tool index's module, scanned in this folder: in the
/// build only with tool search and when
/// `spring.ai.chat.client.tool-search-advisor.tool-index-type` is
/// `decision`.
@ComponentScan()
final BeanModule toolSearchDecisionBeans = $toolSearchDecisionBeans;
