import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai/openai.spring.dart';

/// OpenAI's module, scanned in this folder: in the build only when
/// `spring.ai.model.chat` names `openai`.
@ComponentScan()
final BeanModule openAiBeans = $openAiBeans;
