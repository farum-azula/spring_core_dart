// Retrieval (RAG): the model answers from the application's documents.
//
//   dart run bin/main.dart --spring.profiles.active=rag
//
// ETL: the handbook (lib/resources/handbook.md) is read, split into
// chunks by tokens, embedded by the embedding model and kept in a vector
// store (HandbookLoader). Declarative: the store is a bean
// (KnowledgeConfiguration) and `QuestionAnswerAdvisor` adds the closest
// chunks to every question. Programmatic: a `RetrievalAugmentationAdvisor`
// built in code that rewrites the question first and filters the
// documents by their metadata.
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:ai_guide/src/rag/handbook_loader.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Profile(['rag'])
@Log()
class RagChapter implements ApplicationRunner {
  RagChapter(this.builder, this.store, this.loader);

  final ChatClientBuilder builder;
  final VectorStore store;
  final HandbookLoader loader;

  @override
  Future<void> run(ApplicationArguments args) async {
    await loader.load();
    final chat = builder.build();

    final answer = await chat
        .prompt('How long can I keep a book?')
        .advisors([
          QuestionAnswerAdvisor(
            store,
            searchRequest: const SearchRequest(topK: 2),
          ),
        ])
        .call()
        .chatResponse();
    final used =
        answer!.metadata.values[QuestionAnswerAdvisor.retrievedDocumentsKey]
            as List<Document>?;
    log.info(
      'QuestionAnswerAdvisor, the closest chunks in the question: '
      '${answer.text} (from ${used?.length ?? 0} chunks)',
    );

    // Programmatic: the modular advisor, a rewrite of the question first,
    // and a filter on the documents' metadata.
    final rag = RetrievalAugmentationAdvisor(
      queryTransformers: [RewriteQueryTransformer(builder.build())],
      documentRetriever: VectorStoreDocumentRetriever(
        store,
        topK: 2,
        filterExpression: (_) => const FilterExpressionTextParser().parse(
          "collection == 'handbook'",
        ),
      ),
    );
    final owed = await chat
        .prompt('Hi! I returned a book four days late, what do I owe?')
        .advisors([rag])
        .call()
        .content();
    log.info('RetrievalAugmentationAdvisor, rewritten, filtered: $owed');
  }
}
