import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/systemone_decision/systemone_decision.spring.dart';

/// System One's decision module, scanned in this folder: in the build only
/// when `spring.ai.model.decision` names `systemone`.
@ComponentScan()
final BeanModule systemOneDecisionBeans = $systemOneDecisionBeans;
