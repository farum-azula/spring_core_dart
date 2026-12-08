import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/google_genai_image/google_genai_image.spring.dart';

/// Google GenAI's image module, scanned in this folder: in the build only
/// when `spring.ai.model.image` names `google-genai`.
@ComponentScan()
final BeanModule googleGenAiImageBeans = $googleGenAiImageBeans;
