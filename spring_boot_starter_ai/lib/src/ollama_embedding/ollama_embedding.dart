import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/ollama_embedding/ollama_embedding.spring.dart';

/// Ollama's embedding module, scanned in this folder: in the build only
/// when `spring.ai.model.embedding` names `ollama`.
@ComponentScan()
final BeanModule ollamaEmbeddingBeans = $ollamaEmbeddingBeans;
