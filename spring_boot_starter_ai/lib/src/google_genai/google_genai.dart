import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/google_genai/google_genai.spring.dart';

/// Google GenAI's chat module, scanned in this folder: in the build only
/// when `spring.ai.model.chat` names `google-genai`.
@ComponentScan()
final BeanModule googleGenAiBeans = $googleGenAiBeans;
