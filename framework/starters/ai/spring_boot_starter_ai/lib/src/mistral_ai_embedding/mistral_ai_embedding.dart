import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/mistral_ai_embedding/mistral_ai_embedding.spring.dart';

/// Mistral AI's embedding module, scanned in this folder: in the build
/// only when `spring.ai.model.embedding` names `mistral`.
@ComponentScan()
final BeanModule mistralAiEmbeddingBeans = $mistralAiEmbeddingBeans;
