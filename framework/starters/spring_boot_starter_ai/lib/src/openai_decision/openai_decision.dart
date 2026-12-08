import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_decision/openai_decision.spring.dart';

/// OpenAI's decision module, scanned in this folder: in the build only
/// when `spring.ai.model.decision` names `openai`.
@ComponentScan()
final BeanModule openAiDecisionBeans = $openAiDecisionBeans;
