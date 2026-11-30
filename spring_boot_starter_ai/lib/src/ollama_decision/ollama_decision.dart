import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/ollama_decision/ollama_decision.spring.dart';

/// Ollama's decision module, scanned in this folder: in the build only
/// when `spring.ai.model.decision` names `ollama`.
@ComponentScan()
final BeanModule ollamaDecisionBeans = $ollamaDecisionBeans;
