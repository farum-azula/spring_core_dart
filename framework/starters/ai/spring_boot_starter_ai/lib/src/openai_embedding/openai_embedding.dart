import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/openai_embedding/openai_embedding.spring.dart';

/// OpenAI's embedding module, scanned in this folder: in the build only
/// when `spring.ai.model.embedding` names `openai`.
@ComponentScan()
final BeanModule openAiEmbeddingBeans = $openAiEmbeddingBeans;
