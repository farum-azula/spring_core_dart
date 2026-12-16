/// The attributes of the AI observations: the `gen_ai.*` names of
/// OpenTelemetry's semantic conventions for generative AI, as Spring AI
/// 2.1 has them, and Spring AI's own.
///
/// Spring AI (Java): `AiObservationAttributes`.
enum AiObservationAttributes {
  /// The operation: `chat`, `embedding`, `framework`, `execute_tool`.
  aiOperationType('gen_ai.operation.name'),

  /// The provider of the model, such as `anthropic`.
  aiProvider('gen_ai.system'),

  /// The model the request asks for.
  requestModel('gen_ai.request.model'),

  /// The request's frequency penalty.
  requestFrequencyPenalty('gen_ai.request.frequency_penalty'),

  /// The request's most tokens of an answer.
  requestMaxTokens('gen_ai.request.max_tokens'),

  /// The request's presence penalty.
  requestPresencePenalty('gen_ai.request.presence_penalty'),

  /// The request's stop sequences.
  requestStopSequences('gen_ai.request.stop_sequences'),

  /// Whether the answer is streamed.
  requestStream('gen_ai.request.stream'),

  /// The request's temperature.
  requestTemperature('gen_ai.request.temperature'),

  /// The names of the request's tools.
  requestToolNames('spring.ai.model.request.tool.names'),

  /// The request's top K.
  requestTopK('gen_ai.request.top_k'),

  /// The request's top P.
  requestTopP('gen_ai.request.top_p'),

  /// The length of the vectors an embedding request asks for.
  requestEmbeddingDimensions('gen_ai.request.embedding.dimensions'),

  /// The format of the images an image request asks for.
  requestImageResponseFormat('gen_ai.request.image.response_format'),

  /// The size of the images an image request asks for.
  requestImageSize('gen_ai.request.image.size'),

  /// The style of the images an image request asks for.
  requestImageStyle('gen_ai.request.image.style'),

  /// The voice a speech request asks for.
  requestAudioVoice('gen_ai.request.audio.voice'),

  /// The format of the audio a speech request asks for.
  requestAudioResponseFormat('gen_ai.request.audio.response_format'),

  /// The speed a speech request asks for.
  requestAudioSpeed('gen_ai.request.audio.speed'),

  /// Why each generation of the answer ended.
  responseFinishReasons('gen_ai.response.finish_reasons'),

  /// The provider's id of the answer.
  responseId('gen_ai.response.id'),

  /// The model that answered.
  responseModel('gen_ai.response.model'),

  /// The prompt tokens written to the provider's cache.
  usageCacheWriteInputTokens('gen_ai.usage.cache_creation.input_tokens'),

  /// The prompt tokens read from the provider's cache.
  usageCacheReadInputTokens('gen_ai.usage.cache_read.input_tokens'),

  /// The tokens of the prompt.
  usageInputTokens('gen_ai.usage.input_tokens'),

  /// The tokens of the answer.
  usageOutputTokens('gen_ai.usage.output_tokens'),

  /// All the tokens.
  usageTotalTokens('gen_ai.usage.total_tokens');

  AiObservationAttributes(this.value);

  /// The attribute's name.
  final String value;
}

/// The names of the AI metrics.
///
/// Spring AI (Java): `AiObservationMetricNames`.
enum AiObservationMetricNames {
  /// How long the operations take.
  operationDuration('gen_ai.client.operation.duration'),

  /// The tokens the operations used, by `gen_ai.token.type`.
  tokenUsage('gen_ai.client.token.usage');

  AiObservationMetricNames(this.value);

  /// The metric's name.
  final String value;
}

/// The tags of the AI metrics besides the observations' own.
///
/// Spring AI (Java): `AiObservationMetricAttributes`.
enum AiObservationMetricAttributes {
  /// The kind of tokens counted ([AiTokenType]).
  tokenType('gen_ai.token.type');

  AiObservationMetricAttributes(this.value);

  /// The tag's name.
  final String value;
}

/// The kinds of tokens a token usage counts.
///
/// Spring AI (Java): `AiTokenType`.
enum AiTokenType {
  /// The prompt's tokens.
  input('input'),

  /// The answer's tokens.
  output('output'),

  /// All the tokens.
  total('total');

  AiTokenType(this.value);

  /// The tag's value.
  final String value;
}

/// The operations of the AI observations (`gen_ai.operation.name`).
///
/// Spring AI (Java): `AiOperationType`.
enum AiOperationType {
  /// A chat model's call or stream.
  chat('chat'),

  /// A decision model's call.
  decision('decision'),

  /// An embedding model's call.
  embedding('embedding'),

  /// A tool call.
  executeTool('execute_tool'),

  /// Spring AI's own work: the `ChatClient`, an advisor.
  framework('framework'),

  /// An image model's call.
  image('image'),

  /// A text completion.
  textCompletion('text_completion'),

  /// A speech model's call.
  textToSpeech('text_to_speech'),

  /// A transcription model's call.
  transcription('transcription');

  AiOperationType(this.value);

  /// The operation's name.
  final String value;
}

/// The providers of the AI observations (`gen_ai.system`).
///
/// Spring AI (Java): `AiProvider`.
enum AiProvider {
  /// Anthropic.
  anthropic('anthropic'),

  /// Amazon Bedrock's Converse API.
  bedrockConverse('bedrock_converse'),

  /// DeepSeek.
  deepseek('deepseek'),

  /// ElevenLabs.
  elevenlabs('elevenlabs'),

  /// Google GenAI (the Gemini API).
  googleGenAi('google_genai'),

  /// Mistral AI.
  mistralAi('mistral_ai'),

  /// Ollama.
  ollama('ollama'),

  /// ONNX models.
  onnx('onnx'),

  /// OpenAI.
  openai('openai'),

  /// Spring AI itself: the `ChatClient`, the advisors, the tools.
  springAi('spring_ai'),

  /// Stability AI.
  stabilityAi('stability_ai'),

  /// Supabase's Edge Runtime (`Supabase.ai`).
  supabase('supabase'),

  /// SystemOne.
  systemone('systemone'),

  /// Google's Vertex AI.
  vertexAi('vertex_ai');

  AiProvider(this.value);

  /// The provider's name.
  final String value;
}

/// The kinds of Spring AI's own observations (`spring.ai.kind`).
///
/// Spring AI (Java): `SpringAiKind`.
enum SpringAiKind {
  /// An advisor of a `ChatClient` call.
  advisor('advisor'),

  /// A `ChatClient` call.
  chatClient('chat_client'),

  /// A tool call.
  toolCall('tool_call'),

  /// A vector store operation.
  vectorStore('vector_store');

  SpringAiKind(this.value);

  /// The kind's name.
  final String value;
}

/// The attributes of the vector store observations: the `db.*` names of
/// OpenTelemetry's semantic conventions for databases.
///
/// Spring AI (Java): `VectorStoreObservationAttributes`.
enum VectorStoreObservationAttributes {
  /// The collection (or table, or index) of the store.
  dbCollectionName('db.collection.name'),

  /// The namespace (the database, the schema) of the store.
  dbNamespace('db.namespace'),

  /// The operation: `add`, `upsert`, `delete`, `query`.
  dbOperationName('db.operation.name'),

  /// The id of a record.
  dbRecordId('db.record.id'),

  /// The store, such as `simple` or `pg_vector`.
  dbSystem('db.system'),

  /// How closeness is measured.
  dbSearchSimilarityMetric('db.search.similarity_metric'),

  /// The length of the vectors.
  dbVectorDimensionCount('db.vector.dimension_count'),

  /// The field the vectors are in.
  dbVectorFieldName('db.vector.field_name'),

  /// The text of a query.
  dbVectorQueryContent('db.vector.query.content'),

  /// The metadata filter of a query.
  dbVectorQueryFilter('db.vector.query.filter'),

  /// The documents a query found.
  dbVectorQueryResponseDocuments('db.vector.query.response.documents'),

  /// The lowest score a query keeps.
  dbVectorQuerySimilarityThreshold('db.vector.query.similarity_threshold'),

  /// The most documents a query returns.
  dbVectorQueryTopK('db.vector.query.top_k');

  VectorStoreObservationAttributes(this.value);

  /// The attribute's name.
  final String value;
}

/// The vector stores of the observations (`db.system`).
///
/// Spring AI (Java): `VectorStoreProvider`.
enum VectorStoreProvider {
  /// Azure AI Search.
  azure('azure'),

  /// Apache Cassandra.
  cassandra('cassandra'),

  /// Chroma.
  chroma('chroma'),

  /// Couchbase.
  couchbase('couchbase'),

  /// Elasticsearch.
  elasticsearch('elasticsearch'),

  /// GemFire.
  gemfire('gemfire'),

  /// MariaDB.
  mariadb('mariadb'),

  /// Milvus.
  milvus('milvus'),

  /// MongoDB.
  mongodb('mongodb'),

  /// Neo4j.
  neo4j('neo4j'),

  /// OpenSearch.
  opensearch('opensearch'),

  /// Oracle.
  oracle('oracle'),

  /// PostgreSQL with pgvector.
  pgVector('pg_vector'),

  /// Pinecone.
  pinecone('pinecone'),

  /// Qdrant.
  qdrant('qdrant'),

  /// Redis.
  redis('redis'),

  /// Amazon S3 Vectors.
  s3Vector('s3_vector'),

  /// The store in memory, `SimpleVectorStore`.
  simple('simple'),

  /// Typesense.
  typesense('typesense'),

  /// Weaviate.
  weaviate('weaviate');

  VectorStoreProvider(this.value);

  /// The store's name.
  final String value;
}

/// How a vector store measures closeness.
///
/// Spring AI (Java): `VectorStoreSimilarityMetric`.
enum VectorStoreSimilarityMetric {
  /// The cosine of the angle between the vectors.
  cosine('cosine'),

  /// The dot product.
  dot('dot'),

  /// The straight-line distance.
  euclidean('euclidean'),

  /// The sum of the differences.
  manhattan('manhattan');

  VectorStoreSimilarityMetric(this.value);

  /// The metric's name.
  final String value;
}
