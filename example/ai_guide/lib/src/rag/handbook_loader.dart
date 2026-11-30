import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Reads, splits and stores the handbook (the ETL pipeline).
@Service()
@Profile(['rag'])
@Log()
class HandbookLoader {
  HandbookLoader(
    this.store,
    this.tokenizer,
    @Value('resources:handbook.md') this.handbook,
  );

  final VectorStore store;
  final Tokenizer tokenizer;
  final Resource handbook;

  /// Fills the store with the handbook's chunks.
  Future<void> load() async {
    // Metadata of our own to filter on (the reader adds `source`, the
    // file's name, and `charset`).
    final documents = await TextReader(
      handbook,
      customMetadata: {'collection': 'handbook'},
    ).read();
    final chunks = await TokenTextSplitter(
      tokenizer: tokenizer,
      chunkSize: 60,
      minChunkSizeChars: 50,
    ).transform(documents);
    await store.write(chunks);
    log.info('stored ${chunks.length} chunks of the handbook');
  }
}
