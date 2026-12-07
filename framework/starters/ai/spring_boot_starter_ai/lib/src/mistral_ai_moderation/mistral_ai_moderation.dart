import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mistral_ai_moderation/mistral_ai_moderation.spring.dart';

/// Mistral AI's moderation module, scanned in this folder: in the build
/// only when `spring.ai.model.moderation` names `mistral`.
@ComponentScan()
final BeanModule mistralAiModerationBeans = $mistralAiModerationBeans;
