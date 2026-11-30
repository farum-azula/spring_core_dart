import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_image/openai_image.spring.dart';

/// OpenAI's image module, scanned in this folder: in the build only when
/// `spring.ai.model.image` names `openai`.
@ComponentScan()
final BeanModule openAiImageBeans = $openAiImageBeans;
