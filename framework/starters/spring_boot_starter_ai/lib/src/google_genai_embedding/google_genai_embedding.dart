import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/google_genai_embedding/google_genai_embedding.spring.dart';

/// Google GenAI's embedding module, scanned in this folder: in the build
/// only when `spring.ai.model.embedding.text` names `google-genai`.
@ComponentScan()
final BeanModule googleGenAiEmbeddingBeans = $googleGenAiEmbeddingBeans;
