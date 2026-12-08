import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_moderation/openai_moderation.spring.dart';

/// OpenAI's moderation module, scanned in this folder: in the build only
/// when `spring.ai.model.moderation` names `openai`.
@ComponentScan()
final BeanModule openAiModerationBeans = $openAiModerationBeans;
