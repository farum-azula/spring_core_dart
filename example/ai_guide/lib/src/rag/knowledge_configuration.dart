import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Declarative: the vector store, filled once at startup (HandbookLoader).
@Configuration()
@Profile(['rag'])
class KnowledgeConfiguration {
  @Bean()
  VectorStore handbookStore(EmbeddingModel embeddingModel) =>
      SimpleVectorStore(embeddingModel);
}
