# Spring AI

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `mcp-spring-webflux` | out (differs), proposed: The reactive transports. |  |  |  |  |  |
| `mcp-spring-webmvc` | in | 3 / 3 | 0 | 0 | 17 / 17 | 0 / 0 |
| `spring-ai-anthropic` | in | 18 / 19 | 1 | 0 | 32 / 139 | 0 / 0 |
| `spring-ai-autoconfigure-mcp-client-common` | in | 11 / 11 | 0 | 0 | 14 / 53 | 13 / 13 |
| `spring-ai-autoconfigure-mcp-client-httpclient` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-autoconfigure-mcp-client-webflux` | out (differs), proposed: The reactive transports. |  |  |  |  |  |
| `spring-ai-autoconfigure-mcp-server-common` | in | 7 / 7 | 0 | 0 | 13 / 78 | 33 / 33 |
| `spring-ai-autoconfigure-mcp-server-webflux` | out (differs), proposed: The reactive transports. |  |  |  |  |  |
| `spring-ai-autoconfigure-mcp-server-webmvc` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-autoconfigure-model-anthropic` | in | 3 / 3 | 0 | 0 | 36 / 53 | 17 / 18 |
| `spring-ai-autoconfigure-model-audio-observation` | in | 0 / 2 | 2 | 0 | 0 / 0 | 0 / 2 |
| `spring-ai-autoconfigure-model-bedrock-ai` | in | 0 / 5 | 5 | 0 | 0 / 0 | 0 / 23 |
| `spring-ai-autoconfigure-model-chat-client` | in | 1 / 1 | 0 | 0 | 0 / 1 | 12 / 12 |
| `spring-ai-autoconfigure-model-chat-memory` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-memory-redis` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-memory-repository-cassandra` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-memory-repository-jdbc` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-memory-repository-mongodb` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-memory-repository-neo4j` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-memory-repository-redis` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-chat-observation` | in | 0 / 0 | 0 | 0 | 0 / 0 | 3 / 3 |
| `spring-ai-autoconfigure-model-decision-observation` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-autoconfigure-model-deepseek` | in | 2 / 2 | 0 | 0 | 37 / 37 | 18 / 18 |
| `spring-ai-autoconfigure-model-elevenlabs` | out (integration), proposed: ElevenLabs, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-embedding-observation` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-autoconfigure-model-google-genai` | in | 10 / 10 | 0 | 0 | 110 / 191 | 62 / 81 |
| `spring-ai-autoconfigure-model-image-observation` | in | 0 / 1 | 1 | 0 | 0 / 0 | 0 / 1 |
| `spring-ai-autoconfigure-model-mistral-ai` | in | 5 / 5 | 0 | 0 | 39 / 63 | 34 / 34 |
| `spring-ai-autoconfigure-model-ollama` | in | 6 / 7 | 1 | 0 | 86 / 103 | 48 / 48 |
| `spring-ai-autoconfigure-model-openai` | in | 16 / 16 | 0 | 0 | 76 / 217 | 167 / 191 |
| `spring-ai-autoconfigure-model-postgresml-embedding` | out (integration), proposed: PostgresML, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-session` | in | 1 / 1 | 0 | 0 | 0 / 1 | 2 / 2 |
| `spring-ai-autoconfigure-model-session-jdbc` | in | 0 / 0 | 0 | 0 | 0 / 0 | 5 / 5 |
| `spring-ai-autoconfigure-model-stability-ai` | out (integration), proposed: Stability AI, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-systemone` | in | 3 / 3 | 0 | 0 | 3 / 23 | 9 / 9 |
| `spring-ai-autoconfigure-model-tool` | in | 0 / 0 | 0 | 0 | 0 / 0 | 10 / 10 |
| `spring-ai-autoconfigure-model-transformers` | out (jvm), proposed: Local ONNX models of the JVM. |  |  |  |  |  |
| `spring-ai-autoconfigure-model-vertex-ai` | out (integration), proposed: Vertex AI embeddings, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-autoconfigure-retry` | in | 0 / 0 | 0 | 0 | 0 / 0 | 7 / 7 |
| `spring-ai-autoconfigure-tool-search-advisor` | in | 0 / 0 | 0 | 0 | 0 / 0 | 12 / 12 |
| `spring-ai-autoconfigure-vector-store-azure` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-bedrock-knowledgebase` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-cassandra` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-chroma` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-couchbase` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-elasticsearch` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-gemfire` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-mariadb` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-milvus` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-mongodb-atlas` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-neo4j` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-observation` | in | 0 / 0 | 0 | 0 | 0 / 0 | 1 / 1 |
| `spring-ai-autoconfigure-vector-store-opensearch` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-oracle` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-pgvector` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-pinecone` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-qdrant` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-redis` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-redis-semantic-cache` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-s3` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-typesense` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-autoconfigure-vector-store-weaviate` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-azure-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-bedrock` | out (integration), proposed: Amazon Bedrock's older per-model APIs; Bedrock Converse is the one planned. |  |  |  |  |  |
| `spring-ai-bedrock-converse` | in | 0 / 14 | 14 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-bedrock-knowledgebase-store` | out (integration), proposed: Amazon Bedrock's older per-model APIs; Bedrock Converse is the one planned. |  |  |  |  |  |
| `spring-ai-cassandra-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-chroma-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-client-chat` | in | 44 / 44 | 0 | 0 | 51 / 189 | 0 / 0 |
| `spring-ai-coherence-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-commons` | in | 41 / 41 | 0 | 0 | 29 / 197 | 0 / 0 |
| `spring-ai-couchbase-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-deepseek` | in | 18 / 18 | 0 | 0 | 21 / 107 | 0 / 0 |
| `spring-ai-elasticsearch-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-elevenlabs` | out (integration), proposed: ElevenLabs, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-gemfire-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-google-genai` | in | 9 / 10 | 1 | 0 | 32 / 76 | 0 / 0 |
| `spring-ai-google-genai-embedding` | in | 3 / 3 | 0 | 0 | 4 / 19 | 0 / 0 |
| `spring-ai-google-genai-image` | in | 4 / 4 | 0 | 0 | 3 / 31 | 0 / 0 |
| `spring-ai-google-genai-transcription` | in | 2 / 2 | 0 | 0 | 6 / 21 | 0 / 0 |
| `spring-ai-google-genai-tts` | in | 6 / 6 | 0 | 0 | 7 / 39 | 0 / 0 |
| `spring-ai-jsoup-document-reader` | in | 0 / 2 | 2 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-mariadb-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-markdown-document-reader` | in | 2 / 2 | 0 | 0 | 3 / 7 | 0 / 0 |
| `spring-ai-mcp` | in | 20 / 20 | 0 | 0 | 51 / 79 | 0 / 0 |
| `spring-ai-mcp-annotations` | in | 23 / 25 | 2 | 0 | 60 / 128 | 0 / 0 |
| `spring-ai-milvus-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-mistral-ai` | in | 39 / 42 | 3 | 0 | 42 / 195 | 0 / 0 |
| `spring-ai-model` | in | 193 / 198 | 5 | 0 | 242 / 725 | 0 / 0 |
| `spring-ai-model-chat-memory-repository-cassandra` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-model-chat-memory-repository-jdbc` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-model-chat-memory-repository-mongodb` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-model-chat-memory-repository-neo4j` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-model-chat-memory-repository-redis` | out (differs), decided (roadmap/spring_ai.md): The deprecated ChatMemory and its repositories; sessions replace them. |  |  |  |  |  |
| `spring-ai-mongodb-atlas-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-neo4j-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-ollama` | in | 25 / 29 | 4 | 0 | 31 / 170 | 0 / 0 |
| `spring-ai-openai` | in | 29 / 29 | 0 | 0 | 99 / 240 | 0 / 0 |
| `spring-ai-opensearch-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-oracle-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-pdf-document-reader` | out (integration), decided (roadmap/spring_ai.md): PDFBox, a Java PDF library; no PDF reader of the port's own, DocumentReader is the extension point. |  |  |  |  |  |
| `spring-ai-pgvector-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-pinecone-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-postgresml` | out (integration), proposed: PostgresML, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-qdrant-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-rag` | in | 19 / 19 | 0 | 0 | 26 / 63 | 0 / 0 |
| `spring-ai-redis-semantic-cache` | out (integration), decided (roadmap/spring_ai.md): The Redis semantic cache; Redis is after 1.0. |  |  |  |  |  |
| `spring-ai-redis-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-retry` | in | 3 / 3 | 0 | 0 | 0 / 4 | 0 / 0 |
| `spring-ai-s3-vector-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-session` | in | 33 / 33 | 0 | 0 | 14 / 205 | 0 / 0 |
| `spring-ai-session-advisor` | in | 4 / 4 | 0 | 0 | 6 / 24 | 0 / 0 |
| `spring-ai-session-jdbc` | in | 3 / 3 | 0 | 0 | 4 / 23 | 0 / 0 |
| `spring-ai-spring-boot-docker-compose` | out (integration), proposed: Docker Compose services in development. |  |  |  |  |  |
| `spring-ai-spring-boot-testcontainers` | out (integration), proposed: Testcontainers, a Java library. |  |  |  |  |  |
| `spring-ai-stability-ai` | out (integration), proposed: Stability AI, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-starter-mcp-client` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-mcp-client-webflux` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-mcp-server` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-mcp-server-webflux` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-mcp-server-webmvc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-anthropic` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-bedrock` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-bedrock-converse` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-chat-memory` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-chat-memory-repository-cassandra` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-chat-memory-repository-jdbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-chat-memory-repository-mongodb` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-chat-memory-repository-neo4j` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-chat-memory-repository-redis` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-deepseek` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-elevenlabs` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-google-genai` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-google-genai-embedding` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-google-genai-image` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-google-genai-transcription` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-google-genai-tts` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-mistral-ai` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-ollama` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-openai` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-postgresml-embedding` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-session-jdbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-stability-ai` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-systemone` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-transformers` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-model-vertex-ai-embedding` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-tool-search-advisor` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-aws-opensearch` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-azure` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-bedrock-knowledgebase` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-cassandra` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-chroma` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-couchbase` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-elasticsearch` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-gemfire` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-mariadb` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-milvus` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-mongodb-atlas` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-neo4j` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-opensearch` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-oracle` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-pgvector` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-pinecone` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-qdrant` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-redis` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-s3` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-typesense` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-starter-vector-store-weaviate` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-ai-systemone` | in | 19 / 19 | 0 | 0 | 46 / 91 | 0 / 0 |
| `spring-ai-template-st` | in | 1 / 1 | 0 | 0 | 2 / 2 | 0 / 0 |
| `spring-ai-test` | in | 0 / 6 | 6 | 0 | 0 / 0 | 0 / 0 |
| `spring-ai-tika-document-reader` | out (jvm), proposed: Apache Tika, a Java library. |  |  |  |  |  |
| `spring-ai-tool-search-advisor` | in | 1 / 1 | 0 | 0 | 1 / 7 | 0 / 0 |
| `spring-ai-tool-search-tool` | in | 16 / 16 | 0 | 0 | 19 / 71 | 0 / 0 |
| `spring-ai-tool-search-tool-advisor` | in (no classes) |  |  |  |  |  |
| `spring-ai-tool-search-tool-lucene` | in (no classes) |  |  |  |  |  |
| `spring-ai-tool-search-tool-vectorstore` | in (no classes) |  |  |  |  |  |
| `spring-ai-transformers` | out (jvm), proposed: Local ONNX models of the JVM. |  |  |  |  |  |
| `spring-ai-typesense-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |
| `spring-ai-vector-store` | in | 23 / 23 | 0 | 0 | 57 / 149 | 0 / 0 |
| `spring-ai-vector-store-advisor` | in | 1 / 3 | 2 | 0 | 7 / 8 | 0 / 0 |
| `spring-ai-vertex-ai-embedding` | out (integration), proposed: Vertex AI embeddings, a provider the AI starter does not have. |  |  |  |  |  |
| `spring-ai-weaviate-store` | out (integration), decided (roadmap/spring_ai.md): An external vector store; 1.0 has the vector store API and SimpleVectorStore. |  |  |  |  |  |

## mcp-spring-webmvc

### Found types with members missing (3)

- `org.springframework.ai.mcp.server.webmvc.transport.WebMvcModernServerTransport` (Dart `McpHttpServerTransport`), 3 of 3: `builder`, `closeGracefully`, `getRouterFunction`
- `org.springframework.ai.mcp.server.webmvc.transport.WebMvcStatelessServerTransport` (Dart `McpHttpServerTransport`), 4 of 4: `builder`, `closeGracefully`, `getRouterFunction`, `setMcpHandler`
- `org.springframework.ai.mcp.server.webmvc.transport.WebMvcStreamableServerTransportProvider` (Dart `McpHttpServerTransport`), 10 of 10: `DEFAULT_BASE_URL`, `ENDPOINT_EVENT_TYPE`, `MESSAGE_EVENT_TYPE`, `builder`, `closeGracefully`, `getRouterFunction`, `notifyClient`, `notifyClients`, `protocolVersions`, `setSessionFactory`

### Left out

- **differs** (5)
  - `org.springframework.ai.mcp.server.webmvc.transport.*$Builder` (3, proposed): A builder of the HTTP transport; McpHttpServerTransport takes the server and its limits as named parameters.
  - `org.springframework.ai.mcp.*Sse*` (2, decided (framework/starters/spring_boot_starter_ai/README.md)): The HTTP+SSE transport, deprecated; the port has Streamable HTTP, stateless and 2026-07-28 HTTP, and stdio.

## spring-ai-anthropic

### Gap `org.springframework.ai.anthropic.AnthropicSkillsResponseHelper`, planned in unplanned: Reading a skill's files from an answer (file ids, the container) and downloading them with the Files API. (1)

- `org.springframework.ai.anthropic`: `AnthropicSkillsResponseHelper`

### Found types with members missing (10)

- `org.springframework.ai.anthropic.AnthropicCacheOptions`, 2 of 8: `builder`, `getContentLengthFunction`
- `org.springframework.ai.anthropic.AnthropicCacheTtl`, 1 of 3: `getSdkTtl`
- `org.springframework.ai.anthropic.AnthropicChatModel`, 10 of 12: `ANTHROPIC_PROVIDER`, `PAYLOAD_REDACTED_THINKING`, `PAYLOAD_SIGNATURE`, `builder`, `getAnthropicClient`, `getAnthropicClientAsync`, `getOptions`, `internalCall`, `internalStream`, `setObservationConvention`
- `org.springframework.ai.anthropic.AnthropicChatOptions`, 8 of 31: `DEFAULT_MAX_TOKENS`, `DEFAULT_MODEL`, `getApiKey`, `getBaseUrl`, `getCustomHeaders`, `getMaxRetries`, `getProxy`, `getTimeout`
- `org.springframework.ai.anthropic.AnthropicCitationDocument`, 2 of 3: `builder`, `toDocumentBlockParam`
- `org.springframework.ai.anthropic.AnthropicSkillContainer`, 1 of 3: `builder`
- `org.springframework.ai.anthropic.AnthropicSkillRecord`, 2 of 5: `builder`, `toJsonMap`
- `org.springframework.ai.anthropic.AnthropicWebSearchTool`, 1 of 9: `builder`
- `org.springframework.ai.anthropic.CacheEligibilityResolver` (Dart `AnthropicCacheEligibilityResolver`), 1 of 6: `from`
- `org.springframework.ai.anthropic.Citation` (Dart `AnthropicCitation`), 4 of 16: `ofCharLocation`, `ofContentBlockLocation`, `ofPageLocation`, `ofWebSearchResultLocation`

### Left out

- **differs** (13)
  - `org.springframework.ai.anthropic.*$Builder` (8, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.*Options$AbstractBuilder` (1, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).
  - `org.springframework.ai.anthropic.AnthropicServiceTier` (1, proposed): An enum of the service tiers; service-tier is a String (auto, standard_only).
  - `org.springframework.ai.anthropic.AnthropicSetup` (1, decided (roadmap/spring_ai.md)): The setup of Anthropic's Java SDK client; AnthropicApi is an @HttpExchange interface on the anthropic HTTP service group.
  - `org.springframework.ai.anthropic.http.okhttp` (2, decided (roadmap/spring_ai.md)): The OkHttp client of Anthropic's Java SDK and its customizer; AnthropicApi is an @HttpExchange interface on the anthropic HTTP service group, changed with the group's properties or a RestClientHttpServiceGroupConfigurer.

## spring-ai-autoconfigure-mcp-client-common

### Found types with members missing (8)

- `org.springframework.ai.mcp.client.common.autoconfigure.annotations.McpClientAnnotationScannerProperties`, 1 of 3: `CONFIG_PREFIX`
- `org.springframework.ai.mcp.client.common.autoconfigure.configurer.McpAsyncClientConfigurer` (Dart `McpClientCustomizer`), 1 of 1: `configure`
- `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpClientCommonProperties` (Dart `McpClientProperties`), 3 of 17: `CONFIG_PREFIX`, `getType`, `setType`
- `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpClientModernProperties`, 1 of 5: `CONFIG_PREFIX`
- `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpStdioClientProperties`, 2 of 5: `CONFIG_PREFIX`, `toServerParameters`
- `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpStdioClientProperties$Parameters` (Dart `McpStdioConnection`), 1 of 4: `toServerParameters`
- `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpStreamableHttpClientProperties`, 1 of 2: `CONFIG_PREFIX`
- `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpStreamableHttpClientProperties$ConnectionParameters` (Dart `McpStreamableHttpConnection`), 4 of 9: `isCustomClientScope`, `isListening`, `isModern`, `isSharedClient`

### Defaults that differ (1)

| Property | Spring | Port | Why |
|---|---|---|---|
| `spring.ai.mcp.client.enabled` | `true` | `false` | The MCP client is off unless enabled. (decided (framework/starters/spring_boot_starter_ai/README.md)) |

### Auto-configurations (5), compared by their beans and properties

`StdioTransportAutoConfiguration`, `McpClientAutoConfiguration`, `McpToolCallbackAutoConfiguration`, `McpClientAnnotationScannerAutoConfiguration`, `McpClientModernAutoConfiguration`

### Left out

- **differs** (9)
  - `org.springframework.ai.mcp.client.common.autoconfigure.Mcp*ToolsChangeEventEmmiter` (2, proposed): Publishes McpToolsChangedEvent; a legacy server's tools are listed again, and @McpToolListChanged methods and McpClientSpec's change consumers are told.
  - `org.springframework.ai.mcp.*Sse*` (4, decided (framework/starters/spring_boot_starter_ai/README.md)): The HTTP+SSE transport, deprecated; the port has Streamable HTTP, stateless and 2026-07-28 HTTP, and stdio.
  - `org.springframework.ai.mcp.client.common.autoconfigure.configurer.McpSyncClientConfigurer` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The synchronous client configurer; the port is asynchronous everywhere (McpClientCustomizer).
  - `org.springframework.ai.mcp.client.common.autoconfigure.properties.McpClientCommonProperties$ClientType` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The sync or async choice of spring.ai.mcp.client.type; the client is asynchronous, with no type.
  - `spring.ai.mcp.client.type` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The sync or async choice; the client is asynchronous, with no type.
- **internal** (5)
  - `org.springframework.ai.mcp.client.common.autoconfigure.McpClientAutoConfiguration$Closeable*` (2, proposed): The list of clients closed with the context; McpClients holds the clients and closes them.
  - `org.springframework.ai.*Condition` (1, proposed): A condition of an auto-configuration; the port's are build switches (AutoConfigurationBuild) and its own conditions.
  - `org.springframework.ai.mcp.client.common.autoconfigure.Named*McpTransport` (2, proposed): A connection's name with its transport; an McpClient has its name and transport.
- **generator** (3)
  - `org.springframework.ai.*AotProcessor` (1, proposed): Ahead-of-time scanning of annotated beans; the generator finds the annotated methods at build time.
  - `org.springframework.ai.*McpAnnotatedBeans` (1, proposed): The registry of beans with MCP annotations, filled by scanning; the generator lists the annotated methods (McpAnnotatedSpecifications).
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.

## spring-ai-autoconfigure-mcp-client-httpclient

### Auto-configurations (2), compared by their beans and properties

`SseHttpClientTransportAutoConfiguration`, `StreamableHttpHttpClientTransportAutoConfiguration`

### Left out

- **differs** (1)
  - `org.springframework.ai.mcp.*Sse*` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The HTTP+SSE transport, deprecated; the port has Streamable HTTP, stateless and 2026-07-28 HTTP, and stdio.
- **generator** (1)
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.

## spring-ai-autoconfigure-mcp-server-common

### Found types with members missing (6)

- `org.springframework.ai.mcp.server.common.autoconfigure.annotations.McpServerAnnotationScannerProperties`, 1 of 3: `CONFIG_PREFIX`
- `org.springframework.ai.mcp.server.common.autoconfigure.properties.McpServerChangeNotificationProperties` (Dart `McpServerProperties`), 1 of 7: `CONFIG_PREFIX`
- `org.springframework.ai.mcp.server.common.autoconfigure.properties.McpServerModernProperties`, 6 of 28: `CONFIG_PREFIX`, `effectiveKeepAliveInterval`, `getMaxRequestSize`, `isResourceSubscribe`, `setMaxRequestSize`, `setResourceSubscribe`
- `org.springframework.ai.mcp.server.common.autoconfigure.properties.McpServerProperties`, 3 of 21: `CONFIG_PREFIX`, `getType`, `setType`
- `org.springframework.ai.mcp.server.common.autoconfigure.properties.McpServerProperties$ServerProtocol` (Dart `McpHttpProtocol`), 1 of 4: `SSE`
- `org.springframework.ai.mcp.server.common.autoconfigure.properties.McpServerStreamableHttpProperties`, 1 of 7: `CONFIG_PREFIX`

### Properties the port names otherwise (2)

- `spring.ai.mcp.server.modern.max-request-size`: `spring.ai.mcp.server.modern.max-request-size` is `spring.ai.mcp.server.max-request-size` (proposed): One largest body for every protocol, in bytes.
- `spring.ai.mcp.server.modern.resource-subscribe`: `spring.ai.mcp.server.modern.resource-subscribe` is `spring.ai.mcp.server.capabilities.resource-subscribe` (proposed): One resource-subscription switch for every protocol, with the other capabilities.

### Defaults that differ (1)

| Property | Spring | Port | Why |
|---|---|---|---|
| `spring.ai.mcp.server.enabled` | `true` | `false` | The MCP server is off unless enabled (Spring AI's starter serves as soon as it is a dependency), and a browser build has none of its code. (decided (framework/starters/spring_boot_starter_ai/README.md)) |

### Auto-configurations (11), compared by their beans and properties

`McpServerAutoConfiguration`, `McpServerJsonMapperAutoConfiguration`, `ToolCallbackConverterAutoConfiguration`, `McpServerStatelessAutoConfiguration`, `StatelessToolCallbackConverterAutoConfiguration`, `McpServerSpecificationFactoryAutoConfiguration`, `StatelessServerSpecificationFactoryAutoConfiguration`, `McpServerAnnotationScannerAutoConfiguration`, `McpServerModernAutoConfiguration`, `ModernToolCallbackConverterAutoConfiguration`, `ModernServerSpecificationFactoryAutoConfiguration`

### Left out

- **internal** (9)
  - `org.springframework.ai.*Condition` (8, proposed): A condition of an auto-configuration; the port's are build switches (AutoConfigurationBuild) and its own conditions.
  - `org.springframework.ai.mcp.server.common.autoconfigure.McpServerModernAutoConfiguration$StdioMcpTransportLifecycle` (1, proposed): Starts and stops the stdio transport; the auto-configuration runs McpStdioServerTransport.
- **generator** (2)
  - `org.springframework.ai.*AotProcessor` (1, proposed): Ahead-of-time scanning of annotated beans; the generator finds the annotated methods at build time.
  - `org.springframework.ai.*McpAnnotatedBeans` (1, proposed): The registry of beans with MCP annotations, filled by scanning; the generator lists the annotated methods (McpAnnotatedSpecifications).
- **differs** (3)
  - `org.springframework.ai.mcp.server.common.autoconfigure.properties.McpServerProperties$ApiType` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The sync or async choice of spring.ai.mcp.server.type; every server is asynchronous, with no type.
  - `org.springframework.ai.mcp.*Sse*` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The HTTP+SSE transport, deprecated; the port has Streamable HTTP, stateless and 2026-07-28 HTTP, and stdio.
  - `spring.ai.mcp.server.type` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The sync or async choice; every server is asynchronous, with no type.

## spring-ai-autoconfigure-mcp-server-webmvc

### Auto-configurations (4), compared by their beans and properties

`McpServerSseWebMvcAutoConfiguration`, `McpServerStreamableHttpWebMvcAutoConfiguration`, `McpServerStatelessWebMvcAutoConfiguration`, `McpServerModernWebMvcAutoConfiguration`

### Left out

- **differs** (1)
  - `org.springframework.ai.mcp.*Sse*` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The HTTP+SSE transport, deprecated; the port has Streamable HTTP, stateless and 2026-07-28 HTTP, and stdio.

## spring-ai-autoconfigure-model-anthropic

### Found types with members missing (2)

- `org.springframework.ai.model.anthropic.autoconfigure.AnthropicChatProperties` (Dart `AnthropicProperties`), 31 of 31: `CONFIG_PREFIX`, `getCacheOptions`, `getDisableParallelToolUse`, `getHttpHeaders`, `getInferenceGeo`, `getMaxTokens`, `getMetadata`, `getModel`, `getOutputConfig`, `getServiceTier`, `getStopSequences`, `getThinking`, `getToolChoice`, `getWebSearchTool`, `isConnectionPoolMetricsEnabled`, `setCacheOptions`, `setConnectionPoolMetricsEnabled`, `setDisableParallelToolUse`, `setHttpHeaders`, `setInferenceGeo`, `setMaxTokens`, `setMetadata`, `setModel`, `setOptions`, `setOutputConfig`, `setServiceTier`, `setStopSequences`, `setThinking`, `setToolChoice`, `setWebSearchTool`, `toOptions`
- `org.springframework.ai.model.anthropic.autoconfigure.AnthropicConnectionProperties` (Dart `AnthropicProperties`), 5 of 13: `CONFIG_PREFIX`, `getMaxRetries`, `getProxy`, `setMaxRetries`, `setProxy`

### Property gaps (1)

- `spring.ai.anthropic.proxy` (Proxy), planned in unplanned

### Properties the port names otherwise (6)

- `spring.ai.anthropic.chat.cache-options`: `spring.ai.anthropic.chat.cache-options` is `spring.ai.anthropic.chat.cache-options.strategy` (proposed): The same object; the port's metadata lists its fields (strategy, message-type-ttl, cache-tool-results and the others).
- `spring.ai.anthropic.chat.metadata`: `spring.ai.anthropic.chat.metadata` is `spring.ai.anthropic.chat.metadata.user-id` (proposed): The same object (an SDK type in Spring); the port's metadata lists its field.
- `spring.ai.anthropic.chat.output-config`: `spring.ai.anthropic.chat.output-config` is `spring.ai.anthropic.chat.output-config.effort` (proposed): The same object (an SDK type in Spring); the port's metadata lists its fields (effort, format).
- `spring.ai.anthropic.chat.thinking`: `spring.ai.anthropic.chat.thinking` is `spring.ai.anthropic.chat.thinking.type` (proposed): The same object (an SDK type in Spring); the port's metadata lists its fields (type, budget-tokens, display).
- `spring.ai.anthropic.chat.tool-choice`: `spring.ai.anthropic.chat.tool-choice` is `spring.ai.anthropic.chat.tool-choice.type` (proposed): The same object (an SDK type in Spring); the port's metadata lists its fields (type, name, disable-parallel-tool-use).
- `spring.ai.anthropic.chat.web-search-tool`: `spring.ai.anthropic.chat.web-search-tool` is `spring.ai.anthropic.chat.web-search-tool.max-uses` (proposed): The same object; the port's metadata lists its fields (allowed-callers, max-uses, the domains, user-location).

### Auto-configurations (1), compared by their beans and properties

`AnthropicChatAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.ai.model.*Properties$Options` (1, proposed): The holder of a model's options under its properties; the keys are compared on their own.
- **jvm** (1)
  - `spring.ai.*connection-pool-metrics-enabled` (1, decided (roadmap/spring_ai.md)): Metrics of the OkHttp connection pool of the vendor's Java SDK; the port has no vendor SDK.
- **differs** (1)
  - `spring.ai.anthropic.max-retries` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The SDK's retries; every model retries with spring.ai.retry.*.

## spring-ai-autoconfigure-model-audio-observation

### Gap `org.springframework.ai.model.audio.observation.autoconfigure.*`, planned in unplanned: The switches that put the text given to a speech model and a transcription's text in the observations (spring.ai.audio.*.observations.*). (2)

- `org.springframework.ai.model.audio.observation.autoconfigure`: `AudioSpeechObservationProperties`, `AudioTranscriptionObservationProperties`

### Property gaps (2)

- `spring.ai.audio.speech.observations.log-text` (Boolean, default `false`), planned in unplanned
- `spring.ai.audio.transcription.observations.log-transcript` (Boolean, default `false`), planned in unplanned

### Auto-configurations (1), compared by their beans and properties

`AudioObservationAutoConfiguration`

## spring-ai-autoconfigure-model-bedrock-ai

### Gap `org.springframework.ai.model.bedrock.autoconfigure`, planned in roadmap/spring_ai.md: Bedrock's AWS connection (region, credentials, profile), with Bedrock Converse. (3)

- `org.springframework.ai.model.bedrock.autoconfigure`: `BedrockAwsConnectionConfiguration`, `BedrockAwsConnectionProperties`, `ProfileProperties`

### Gap `org.springframework.ai.model.bedrock.converse`, planned in roadmap/spring_ai.md: Bedrock Converse's properties. (2)

- `org.springframework.ai.model.bedrock.converse.autoconfigure`: `BedrockCacheProperties`, `BedrockConverseProxyChatProperties`

### Property gaps (23)

- `spring.ai.bedrock.aws.access-key` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.async-read-timeout` (Duration, default `30s`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.connection-acquisition-timeout` (Duration, default `30s`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.connection-timeout` (Duration, default `5s`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.profile.configuration-path` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.profile.credentials-path` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.profile.name` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.region` (String, default `us-east-1`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.secret-key` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.session-token` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.socket-timeout` (Duration, default `90s`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.aws.timeout` (Duration, default `5m`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.cache-options` (BedrockCacheProperties), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.enabled` (Boolean, default `false`), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.frequency-penalty` (Double), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.max-tokens` (Integer), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.model` (String), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.presence-penalty` (Double), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.request-parameters` (Map<String,Object>), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.stop-sequences` (List<String>), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.temperature` (Double), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.top-k` (Integer), planned in roadmap/spring_ai.md
- `spring.ai.bedrock.converse.chat.top-p` (Double), planned in roadmap/spring_ai.md

### Auto-configurations (3), compared by their beans and properties

`BedrockCohereEmbeddingAutoConfiguration`, `BedrockTitanEmbeddingAutoConfiguration`, `BedrockConverseProxyChatAutoConfiguration`

### Left out

- **integration** (12)
  - `org.springframework.ai.model.bedrock.cohere` (2, proposed): Bedrock's older per-model embedding API (Cohere); Bedrock Converse is the one planned.
  - `org.springframework.ai.model.bedrock.titan` (2, proposed): Bedrock's older per-model embedding API (Titan); Bedrock Converse is the one planned.
  - `spring.ai.bedrock.cohere` (6, proposed): Bedrock's older per-model embedding API (Cohere).
  - `spring.ai.bedrock.titan` (2, proposed): Bedrock's older per-model embedding API (Titan).
- **internal** (2)
  - `org.springframework.ai.model.*Properties$Options` (2, proposed): The holder of a model's options under its properties; the keys are compared on their own.

## spring-ai-autoconfigure-model-chat-client

### Auto-configurations (1), compared by their beans and properties

`ChatClientAutoConfiguration`

### Left out

- **internal** (3)
  - `org.springframework.ai.model.chat.client.autoconfigure.ChatClientBuilderProperties*` (3, proposed): The holder of spring.ai.chat.client.*; the keys are compared on their own.
- **integration** (1)
  - `spring.ai.model.embedding.multimodal` (1, proposed): The selector of a multimodal embedding model; Spring AI's only one is Vertex AI's, a provider the AI starter does not have.

## spring-ai-autoconfigure-model-chat-observation

### Auto-configurations (1), compared by their beans and properties

`ChatObservationAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.ai.model.chat.observation.autoconfigure.ChatObservationProperties` (1, proposed): The holder of spring.ai.chat.observations.*; the keys are compared on their own.

## spring-ai-autoconfigure-model-decision-observation

### Auto-configurations (1), compared by their beans and properties

`DecisionObservationAutoConfiguration`

## spring-ai-autoconfigure-model-deepseek

### Found types with members missing (2)

- `org.springframework.ai.model.deepseek.autoconfigure.DeepSeekChatProperties` (Dart `DeepSeekProperties`), 35 of 35: `CONFIG_PREFIX`, `DEFAULT_BETA_PREFIX_PATH`, `DEFAULT_COMPLETIONS_PATH`, `getBetaPrefixPath`, `getCompletionsPath`, `getFrequencyPenalty`, `getLogprobs`, `getMaxTokens`, `getModel`, `getPresencePenalty`, `getReasoningEffort`, `getResponseFormat`, `getStop`, `getTemperature`, `getThinking`, `getTopLogprobs`, `getTopP`, `isEnabled`, `setBetaPrefixPath`, `setCompletionsPath`, `setEnabled`, `setFrequencyPenalty`, `setLogprobs`, `setMaxTokens`, `setModel`, `setOptions`, `setPresencePenalty`, `setReasoningEffort`, `setResponseFormat`, `setStop`, `setTemperature`, `setThinking`, `setTopLogprobs`, `setTopP`, `toOptions`
- `org.springframework.ai.model.deepseek.autoconfigure.DeepSeekConnectionProperties` (Dart `DeepSeekProperties`), 2 of 2: `CONFIG_PREFIX`, `DEFAULT_BASE_URL`

### Properties the port names otherwise (2)

- `spring.ai.deepseek.chat.response-format`: `spring.ai.deepseek.chat.response-format` is `spring.ai.deepseek.chat.response-format.type` (proposed): The same object; the port's metadata lists its field.
- `spring.ai.deepseek.chat.thinking`: `spring.ai.deepseek.chat.thinking` is `spring.ai.deepseek.chat.thinking.type` (proposed): The same object; the port's metadata lists its field.

### Auto-configurations (1), compared by their beans and properties

`DeepSeekChatAutoConfiguration`

### Left out

- **internal** (2)
  - `org.springframework.ai.model.*Properties$Options` (1, proposed): The holder of a model's options under its properties; the keys are compared on their own.
  - `org.springframework.ai.model.deepseek.autoconfigure.DeepSeekParentProperties` (1, proposed): The base of DeepSeek's properties holders; the keys are compared on their own.
- **differs** (1)
  - `spring.ai.deepseek.chat.enabled` (1, proposed): A switch of DeepSeek's chat model; spring.ai.model.chat names the providers in the build, as for every provider.

## spring-ai-autoconfigure-model-embedding-observation

### Auto-configurations (1), compared by their beans and properties

`EmbeddingObservationAutoConfiguration`

## spring-ai-autoconfigure-model-google-genai

### Found types with members missing (10)

- `org.springframework.ai.model.google.genai.autoconfigure.chat.GoogleGenAiChatProperties` (Dart `GoogleGenAiProperties`), 53 of 53: `CONFIG_PREFIX`, `getAutoCacheThreshold`, `getAutoCacheTtl`, `getCachedContentName`, `getCandidateCount`, `getFrequencyPenalty`, `getGoogleSearchRetrieval`, `getIncludeExtendedUsageMetadata`, `getIncludeServerSideToolInvocations`, `getIncludeThoughts`, `getLabels`, `getMaxOutputTokens`, `getModel`, `getPresencePenalty`, `getResponseMimeType`, `getResponseSchema`, `getSafetySettings`, `getServiceTier`, `getStopSequences`, `getTemperature`, `getThinkingBudget`, `getThinkingLevel`, `getToolChoice`, `getTopK`, `getTopP`, `getUseCachedContent`, `setAutoCacheThreshold`, `setAutoCacheTtl`, `setCachedContentName`, `setCandidateCount`, `setFrequencyPenalty`, `setGoogleSearchRetrieval`, `setIncludeExtendedUsageMetadata`, `setIncludeServerSideToolInvocations`, `setIncludeThoughts`, `setLabels`, `setMaxOutputTokens`, `setModel`, `setOptions`, `setPresencePenalty`, `setResponseMimeType`, `setResponseSchema`, `setSafetySettings`, `setServiceTier`, `setStopSequences`, `setTemperature`, `setThinkingBudget`, `setThinkingLevel`, `setToolChoice`, `setTopK`, `setTopP`, `setUseCachedContent`, `toOptions`
- `org.springframework.ai.model.google.genai.autoconfigure.chat.GoogleGenAiConnectionProperties` (Dart `GoogleGenAiProperties`), 9 of 11: `CONFIG_PREFIX`, `getCredentialsUri`, `getLocation`, `getProjectId`, `isVertexAi`, `setCredentialsUri`, `setLocation`, `setProjectId`, `setVertexAi`
- `org.springframework.ai.model.google.genai.autoconfigure.embedding.GoogleGenAiEmbeddingConnectionProperties` (Dart `GoogleGenAiEmbeddingProperties`), 9 of 11: `CONFIG_PREFIX`, `getCredentialsUri`, `getLocation`, `getProjectId`, `isVertexAi`, `setCredentialsUri`, `setLocation`, `setProjectId`, `setVertexAi`
- `org.springframework.ai.model.google.genai.autoconfigure.embedding.GoogleGenAiTextEmbeddingProperties` (Dart `GoogleGenAiEmbeddingProperties`), 11 of 11: `CONFIG_PREFIX`, `getDimensions`, `getModel`, `getTaskType`, `getTitle`, `setDimensions`, `setModel`, `setOptions`, `setTaskType`, `setTitle`, `toOptions`
- `org.springframework.ai.model.google.genai.autoconfigure.image.GoogleGenAiImageConnectionProperties` (Dart `GoogleGenAiImageProperties`), 9 of 11: `CONFIG_PREFIX`, `getCredentialsUri`, `getLocation`, `getProjectId`, `isVertexAi`, `setCredentialsUri`, `setLocation`, `setProjectId`, `setVertexAi`
- `org.springframework.ai.model.google.genai.autoconfigure.image.GoogleGenAiImageProperties`, 1 of 30: `CONFIG_PREFIX`
- `org.springframework.ai.model.google.genai.autoconfigure.transcription.GoogleGenAiTranscriptionConnectionProperties` (Dart `GoogleGenAiTranscriptionProperties`), 9 of 11: `CONFIG_PREFIX`, `getCredentialsUri`, `getLocation`, `getProjectId`, `isVertexAi`, `setCredentialsUri`, `setLocation`, `setProjectId`, `setVertexAi`
- `org.springframework.ai.model.google.genai.autoconfigure.transcription.GoogleGenAiTranscriptionProperties`, 1 of 28: `CONFIG_PREFIX`
- `org.springframework.ai.model.google.genai.autoconfigure.tts.GoogleGenAiTextToSpeechConnectionProperties` (Dart `GoogleGenAiTextToSpeechProperties`), 7 of 9: `CONFIG_PREFIX`, `getCredentialsUri`, `getLocation`, `getProjectId`, `setCredentialsUri`, `setLocation`, `setProjectId`
- `org.springframework.ai.model.google.genai.autoconfigure.tts.GoogleGenAiTextToSpeechProperties`, 1 of 16: `CONFIG_PREFIX`

### Property gaps (19)

- `spring.ai.google.genai.credentials-uri` (Resource), planned in unplanned
- `spring.ai.google.genai.credentials-uri` (Resource), planned in unplanned
- `spring.ai.google.genai.credentials-uri` (Resource), planned in unplanned
- `spring.ai.google.genai.embedding.credentials-uri` (Resource), planned in unplanned
- `spring.ai.google.genai.embedding.location` (String), planned in unplanned
- `spring.ai.google.genai.embedding.project-id` (String), planned in unplanned
- `spring.ai.google.genai.embedding.vertex-ai` (Boolean, default `false`), planned in unplanned
- `spring.ai.google.genai.location` (String), planned in unplanned
- `spring.ai.google.genai.location` (String), planned in unplanned
- `spring.ai.google.genai.location` (String, default `global`), planned in unplanned
- `spring.ai.google.genai.project-id` (String), planned in unplanned
- `spring.ai.google.genai.project-id` (String), planned in unplanned
- `spring.ai.google.genai.project-id` (String), planned in unplanned
- `spring.ai.google.genai.transcription.credentials-uri` (Resource), planned in unplanned
- `spring.ai.google.genai.transcription.location` (String, default `global`), planned in unplanned
- `spring.ai.google.genai.transcription.project-id` (String), planned in unplanned
- `spring.ai.google.genai.transcription.vertex-ai` (Boolean, default `false`), planned in unplanned
- `spring.ai.google.genai.vertex-ai` (Boolean, default `false`), planned in unplanned
- `spring.ai.google.genai.vertex-ai` (Boolean, default `false`), planned in unplanned

### Properties the port names otherwise (3)

- `spring.ai.google.genai.chat.safety-settings`: `spring.ai.google.genai.chat.safety-settings` is `spring.ai.google.genai.chat.safety-settings.category` (proposed): The same list; the port's metadata lists its items' fields (category, threshold, method).
- `spring.ai.google.genai.tts.multi-speaker-turns`: `spring.ai.google.genai.tts.multi-speaker-turns` is `spring.ai.google.genai.tts.multi-speaker-turns.speaker` (proposed): The same list; the port's metadata lists its items' fields (speaker, text).
- `spring.ai.google.genai.tts.speaker-voice-configs`: `spring.ai.google.genai.tts.speaker-voice-configs` is `spring.ai.google.genai.tts.speaker-voice-configs.speaker` (proposed): The same list; the port's metadata lists its items' fields (speaker, voice-name).

### Auto-configurations (9), compared by their beans and properties

`GoogleGenAiChatAutoConfiguration`, `GoogleGenAiEmbeddingConnectionAutoConfiguration`, `GoogleGenAiTextEmbeddingAutoConfiguration`, `GoogleGenAiImageConnectionAutoConfiguration`, `GoogleGenAiImageAutoConfiguration`, `GoogleGenAiTextToSpeechConnectionAutoConfiguration`, `GoogleGenAiTextToSpeechAutoConfiguration`, `GoogleGenAiTranscriptionConnectionAutoConfiguration`, `GoogleGenAiTranscriptionAutoConfiguration`

### Left out

- **internal** (4)
  - `org.springframework.ai.*Condition` (1, proposed): A condition of an auto-configuration; the port's are build switches (AutoConfigurationBuild) and its own conditions.
  - `org.springframework.ai.model.*Properties$Options` (2, proposed): The holder of a model's options under its properties; the keys are compared on their own.
  - `org.springframework.ai.model.google.genai.autoconfigure.chat.GoogleGenAiChatProperties$ToolChoiceProperties` (1, proposed): The holder of spring.ai.google.genai.chat.tool-choice.*; the keys are compared on their own.
- **differs** (7)
  - `spring.ai.google.genai.chat.auto-cache-threshold` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Gemini's explicit context cache; the Interactions API has none.
  - `spring.ai.google.genai.chat.auto-cache-ttl` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Gemini's explicit context cache; the Interactions API has none.
  - `spring.ai.google.genai.chat.cached-content-name` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Gemini's explicit context cache; the Interactions API has none.
  - `spring.ai.google.genai.chat.candidate-count` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Several candidates of generateContent; the Interactions API has no counterpart.
  - `spring.ai.google.genai.chat.include-server-side-tool-invocations` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The server-side tools' steps on request; on the Interactions API they always come (serverSideToolInvocations).
  - `spring.ai.google.genai.chat.thinking-budget` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): generateContent's thinking budget; the Interactions API has thinking-level.
  - `spring.ai.google.genai.chat.use-cached-content` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Gemini's explicit context cache; the Interactions API has none.

## spring-ai-autoconfigure-model-image-observation

### Gap `org.springframework.ai.model.image.observation.autoconfigure.ImageObservationProperties`, planned in unplanned: The switch that puts an image prompt in the observations (spring.ai.image.observations.log-prompt). (1)

- `org.springframework.ai.model.image.observation.autoconfigure`: `ImageObservationProperties`

### Property gaps (1)

- `spring.ai.image.observations.log-prompt` (Boolean, default `false`), planned in unplanned

### Auto-configurations (1), compared by their beans and properties

`ImageObservationAutoConfiguration`

## spring-ai-autoconfigure-model-mistral-ai

### Found types with members missing (5)

- `org.springframework.ai.model.mistralai.autoconfigure.MistralAiChatProperties` (Dart `MistralAiProperties`), 31 of 31: `CONFIG_PREFIX`, `getFrequencyPenalty`, `getMaxTokens`, `getModel`, `getN`, `getPresencePenalty`, `getRandomSeed`, `getReasoningEffort`, `getResponseFormat`, `getSafePrompt`, `getStop`, `getTemperature`, `getToolChoice`, `getTools`, `getTopP`, `setFrequencyPenalty`, `setMaxTokens`, `setModel`, `setN`, `setOptions`, `setPresencePenalty`, `setRandomSeed`, `setReasoningEffort`, `setResponseFormat`, `setSafePrompt`, `setStop`, `setTemperature`, `setToolChoice`, `setTools`, `setTopP`, `toOptions`
- `org.springframework.ai.model.mistralai.autoconfigure.MistralAiCommonProperties` (Dart `MistralAiProperties`), 2 of 2: `CONFIG_PREFIX`, `DEFAULT_BASE_URL`
- `org.springframework.ai.model.mistralai.autoconfigure.MistralAiEmbeddingProperties`, 2 of 10: `CONFIG_PREFIX`, `setOptions`
- `org.springframework.ai.model.mistralai.autoconfigure.MistralAiModerationProperties`, 2 of 5: `CONFIG_PREFIX`, `setOptions`
- `org.springframework.ai.model.mistralai.autoconfigure.MistralAiOcrProperties`, 2 of 15: `CONFIG_PREFIX`, `setOptions`

### Properties the port names otherwise (2)

- `spring.ai.mistralai.chat.response-format`: `spring.ai.mistralai.chat.response-format` is `spring.ai.mistralai.chat.response-format.type` (proposed): The same object; the port's metadata lists its fields (type, schema).
- `spring.ai.mistralai.chat.tools`: `spring.ai.mistralai.chat.tools` is `spring.ai.mistralai.chat.tools.type` (proposed): The same list; the port's metadata lists its items' fields.

### Auto-configurations (4), compared by their beans and properties

`MistralAiChatAutoConfiguration`, `MistralAiEmbeddingAutoConfiguration`, `MistralAiModerationAutoConfiguration`, `MistralAiOcrAutoConfiguration`

### Left out

- **internal** (5)
  - `org.springframework.ai.model.*Properties$Options` (4, proposed): The holder of a model's options under its properties; the keys are compared on their own.
  - `org.springframework.ai.model.mistralai.autoconfigure.MistralAiParentProperties` (1, proposed): The base of Mistral AI's properties holders; the keys are compared on their own.

## spring-ai-autoconfigure-model-ollama

### Gap `org.springframework.ai.model.ollama.autoconfigure.OllamaConnectionDetails`, planned in unplanned: An OllamaConnectionDetails bean giving the base URL before spring.ai.ollama.base-url, as OpenAiConnectionDetails does for OpenAI. (1)

- `org.springframework.ai.model.ollama.autoconfigure`: `OllamaConnectionDetails`

### Found types with members missing (5)

- `org.springframework.ai.model.ollama.autoconfigure.OllamaChatProperties` (Dart `OllamaProperties`), 73 of 73: `CONFIG_PREFIX`, `getF16KV`, `getFormat`, `getFrequencyPenalty`, `getKeepAlive`, `getLogitsAll`, `getLowVRAM`, `getMainGPU`, `getMinP`, `getMirostat`, `getMirostatEta`, `getMirostatTau`, `getModel`, `getNumBatch`, `getNumCtx`, `getNumGPU`, `getNumKeep`, `getNumPredict`, `getNumThread`, `getPenalizeNewline`, `getPresencePenalty`, `getRepeatLastN`, `getRepeatPenalty`, `getSeed`, `getStop`, `getTemperature`, `getTfsZ`, `getThink`, `getTopK`, `getTopP`, `getTruncate`, `getTypicalP`, `getUseMLock`, `getUseMMap`, `getUseNUMA`, `getVocabOnly`, `setF16KV`, `setFormat`, `setFrequencyPenalty`, `setKeepAlive`, `setLogitsAll`, `setLowVRAM`, `setMainGPU`, `setMinP`, `setMirostat`, `setMirostatEta`, `setMirostatTau`, `setModel`, `setNumBatch`, `setNumCtx`, `setNumGPU`, `setNumKeep`, `setNumPredict`, `setNumThread`, `setOptions`, `setPenalizeNewline`, `setPresencePenalty`, `setRepeatLastN`, `setRepeatPenalty`, `setSeed`, `setStop`, `setTemperature`, `setTfsZ`, `setThink`, `setTopK`, `setTopP`, `setTruncate`, `setTypicalP`, `setUseMLock`, `setUseMMap`, `setUseNUMA`, `setVocabOnly`, `toOptions`
- `org.springframework.ai.model.ollama.autoconfigure.OllamaConnectionProperties` (Dart `OllamaProperties`), 1 of 3: `CONFIG_PREFIX`
- `org.springframework.ai.model.ollama.autoconfigure.OllamaDecisionProperties`, 1 of 4: `CONFIG_PREFIX`
- `org.springframework.ai.model.ollama.autoconfigure.OllamaEmbeddingProperties`, 2 of 9: `CONFIG_PREFIX`, `setOptions`
- `org.springframework.ai.model.ollama.autoconfigure.OllamaInitializationProperties` (Dart `OllamaProperties`), 9 of 10: `CONFIG_PREFIX`, `getDecision`, `getEmbedding`, `getMaxRetries`, `getPullModelStrategy`, `getTimeout`, `setMaxRetries`, `setPullModelStrategy`, `setTimeout`

### Properties the port names otherwise (7)

- `spring.ai.ollama.chat.f16-k-v`: `spring.ai.ollama.chat.f16-k-v` is `spring.ai.ollama.chat.f16-kv` (proposed): The same key under relaxed binding.
- `spring.ai.ollama.chat.low-v-r-a-m`: `spring.ai.ollama.chat.low-v-r-a-m` is `spring.ai.ollama.chat.low-vram` (proposed): The same key under relaxed binding.
- `spring.ai.ollama.chat.main-g-p-u`: `spring.ai.ollama.chat.main-g-p-u` is `spring.ai.ollama.chat.main-gpu` (proposed): The same key under relaxed binding.
- `spring.ai.ollama.chat.num-g-p-u`: `spring.ai.ollama.chat.num-g-p-u` is `spring.ai.ollama.chat.num-gpu` (proposed): The same key under relaxed binding.
- `spring.ai.ollama.chat.use-m-lock`: `spring.ai.ollama.chat.use-m-lock` is `spring.ai.ollama.chat.use-mlock` (proposed): The same key under relaxed binding.
- `spring.ai.ollama.chat.use-m-map`: `spring.ai.ollama.chat.use-m-map` is `spring.ai.ollama.chat.use-mmap` (proposed): The same key under relaxed binding.
- `spring.ai.ollama.chat.use-n-u-m-a`: `spring.ai.ollama.chat.use-n-u-m-a` is `spring.ai.ollama.chat.use-numa` (proposed): The same key under relaxed binding.

### Auto-configurations (4), compared by their beans and properties

`OllamaApiAutoConfiguration`, `OllamaChatAutoConfiguration`, `OllamaEmbeddingAutoConfiguration`, `OllamaDecisionAutoConfiguration`

### Left out

- **internal** (3)
  - `org.springframework.ai.model.*Properties$Options` (2, proposed): The holder of a model's options under its properties; the keys are compared on their own.
  - `org.springframework.ai.model.ollama.autoconfigure.OllamaThinkProperties` (1, proposed): The holder of spring.ai.ollama.chat.think; the key is compared on its own.

## spring-ai-autoconfigure-model-openai

### Found types with members missing (9)

- `org.springframework.ai.model.openai.autoconfigure.OpenAiAudioSpeechProperties`, 2 of 15: `CONFIG_PREFIX`, `setOptions`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiAudioTranscriptionProperties`, 4 of 23: `CONFIG_PREFIX`, `getDiarizedJsonWorkaroundEnabled`, `setDiarizedJsonWorkaroundEnabled`, `setOptions`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiChatProperties` (Dart `OpenAiProperties`), 59 of 61: `CONFIG_PREFIX`, `getApi`, `getExtraBody`, `getFrequencyPenalty`, `getLogitBias`, `getLogprobs`, `getMaxCompletionTokens`, `getMaxTokens`, `getMetadata`, `getN`, `getOutputAudio`, `getOutputModalities`, `getParallelToolCalls`, `getPresencePenalty`, `getPromptCacheKey`, `getReasoningEffort`, `getReplayReasoningContent`, `getResponseFormat`, `getSeed`, `getServiceTier`, `getStop`, `getStore`, `getStreamOptions`, `getTemperature`, `getToolChoice`, `getTopLogprobs`, `getTopP`, `getUser`, `getVerbosity`, `setApi`, `setExtraBody`, `setFrequencyPenalty`, `setLogitBias`, `setLogprobs`, `setMaxCompletionTokens`, `setMaxTokens`, `setMetadata`, `setN`, `setOptions`, `setOutputAudio`, `setOutputModalities`, `setParallelToolCalls`, `setPresencePenalty`, `setPromptCacheKey`, `setReasoningEffort`, `setReplayReasoningContent`, `setResponseFormat`, `setSeed`, `setServiceTier`, `setStop`, `setStore`, `setStreamOptions`, `setTemperature`, `setToolChoice`, `setTopLogprobs`, `setTopP`, `setUser`, `setVerbosity`, `toOptions`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiCommonProperties` (Dart `OpenAiProperties`), 1 of 1: `CONFIG_PREFIX`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiDecisionProperties`, 1 of 4: `CONFIG_PREFIX`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiEmbeddingProperties`, 4 of 15: `CONFIG_PREFIX`, `getExtraBody`, `setExtraBody`, `setOptions`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiImageProperties`, 2 of 21: `CONFIG_PREFIX`, `setOptions`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiModerationProperties`, 2 of 5: `CONFIG_PREFIX`, `setOptions`
- `org.springframework.ai.model.openai.autoconfigure.OpenAiResponsesChatProperties` (Dart `OpenAiResponsesProperties`), 1 of 40: `CONFIG_PREFIX`

### Property gaps (24)

- `spring.ai.openai.audio.speech.custom-headers` (Map<String,String>), planned in unplanned
- `spring.ai.openai.audio.speech.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.audio.speech.timeout` (Duration), planned in unplanned
- `spring.ai.openai.audio.transcription.custom-headers` (Map<String,String>), planned in unplanned
- `spring.ai.openai.audio.transcription.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.audio.transcription.timeout` (Duration), planned in unplanned
- `spring.ai.openai.chat.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.chat.response-format` (OpenAiChatModel$ResponseFormat), planned in unplanned
- `spring.ai.openai.decision.custom-headers` (Map<String,String>), planned in unplanned
- `spring.ai.openai.decision.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.decision.timeout` (Duration), planned in unplanned
- `spring.ai.openai.embedding.custom-headers` (Map<String,String>), planned in unplanned
- `spring.ai.openai.embedding.extra-body` (Map<String,Object>), planned in unplanned
- `spring.ai.openai.embedding.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.embedding.timeout` (Duration), planned in unplanned
- `spring.ai.openai.image.custom-headers` (Map<String,String>), planned in unplanned
- `spring.ai.openai.image.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.image.timeout` (Duration), planned in unplanned
- `spring.ai.openai.moderation.custom-headers` (Map<String,String>), planned in unplanned
- `spring.ai.openai.moderation.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.moderation.timeout` (Duration), planned in unplanned
- `spring.ai.openai.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.responses.proxy` (Proxy), planned in unplanned
- `spring.ai.openai.responses.response-format` (OpenAiChatModel$ResponseFormat), planned in unplanned

### Properties the port names otherwise (11)

- `spring.ai.openai.audio.speech.deployment-name`: `spring.ai.openai.audio.speech.deployment-name` is `spring.ai.openai.audio.speech.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.audio.transcription.deployment-name`: `spring.ai.openai.audio.transcription.deployment-name` is `spring.ai.openai.audio.transcription.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.chat.deployment-name`: `spring.ai.openai.chat.deployment-name` is `spring.ai.openai.chat.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.chat.output-audio`: `spring.ai.openai.chat.output-audio` is `spring.ai.openai.chat.output-audio.voice` (proposed): The same object; the port's metadata lists its fields (voice, format).
- `spring.ai.openai.chat.stream-options`: `spring.ai.openai.chat.stream-options` is `spring.ai.openai.chat.stream-options.include-usage` (proposed): The same object; the port's metadata lists its fields.
- `spring.ai.openai.decision.deployment-name`: `spring.ai.openai.decision.deployment-name` is `spring.ai.openai.decision.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.deployment-name`: `spring.ai.openai.deployment-name` is `spring.ai.openai.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.embedding.deployment-name`: `spring.ai.openai.embedding.deployment-name` is `spring.ai.openai.embedding.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.image.deployment-name`: `spring.ai.openai.image.deployment-name` is `spring.ai.openai.image.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.moderation.deployment-name`: `spring.ai.openai.moderation.deployment-name` is `spring.ai.openai.moderation.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.
- `spring.ai.openai.responses.deployment-name`: `spring.ai.openai.responses.deployment-name` is `spring.ai.openai.responses.microsoft-deployment-name` (proposed): Spring AI's other name of microsoft-deployment-name.

### Auto-configurations (8), compared by their beans and properties

`OpenAiChatAutoConfiguration`, `OpenAiResponsesChatAutoConfiguration`, `OpenAiEmbeddingAutoConfiguration`, `OpenAiImageAutoConfiguration`, `OpenAiAudioSpeechAutoConfiguration`, `OpenAiAudioTranscriptionAutoConfiguration`, `OpenAiModerationAutoConfiguration`, `OpenAiDecisionAutoConfiguration`

### Left out

- **internal** (9)
  - `org.springframework.ai.model.openai.autoconfigure.AbstractOpenAiProperties` (1, proposed): The base of OpenAI's properties holders; the keys are compared on their own.
  - `org.springframework.ai.model.*Properties$Options` (6, proposed): The holder of a model's options under its properties; the keys are compared on their own.
  - `org.springframework.ai.model.openai.autoconfigure.OpenAiAutoConfigurationUtil*` (2, proposed): Resolves a model's connection from the common properties; OpenAiConnection does it.
- **jvm** (9)
  - `spring.ai.*connection-pool-metrics-enabled` (9, decided (roadmap/spring_ai.md)): Metrics of the OkHttp connection pool of the vendor's Java SDK; the port has no vendor SDK.
- **integration** (10)
  - `spring.ai.openai.*credential` (10, decided (framework/starters/spring_boot_starter_ai/README.md)): Azure's TokenCredential (Microsoft Entra ID) for Microsoft Foundry; a key or the openAiApiKey bean only.
- **differs** (11)
  - `spring.ai.openai.*max-retries` (10, decided (framework/starters/spring_boot_starter_ai/README.md)): The SDK's retries; every model retries with spring.ai.retry.*.
  - `spring.ai.openai.audio.transcription.diarized-json-workaround-enabled` (1, proposed): A workaround for OpenAI's Java SDK, which cannot read diarized_json; the port's client reads it.

## spring-ai-autoconfigure-model-session

### Auto-configurations (1), compared by their beans and properties

`SessionServiceAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.ai.model.session.autoconfigure.SessionServiceProperties` (1, proposed): The holder of spring.ai.session.*; the keys are compared on their own.

## spring-ai-autoconfigure-model-session-jdbc

### Auto-configurations (1), compared by their beans and properties

`JdbcSessionRepositoryAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.ai.model.session.jdbc.autoconfigure.JdbcSessionRepositoryProperties` (1, proposed): The holder of spring.ai.session.repository.jdbc.*; the keys are compared on their own.

## spring-ai-autoconfigure-model-systemone

### Found types with members missing (3)

- `org.springframework.ai.model.systemone.autoconfigure.SystemOneConnectionProperties`, 1 of 8: `CONFIG_PREFIX`
- `org.springframework.ai.model.systemone.autoconfigure.SystemOneConnectionProperties$Retry` (Dart `SystemOneRetryProperties`), 1 of 9: `toRetryPolicy`
- `org.springframework.ai.model.systemone.autoconfigure.SystemOneDecisionProperties`, 1 of 6: `CONFIG_PREFIX`

### Auto-configurations (1), compared by their beans and properties

`SystemOneDecisionAutoConfiguration`

## spring-ai-autoconfigure-model-tool

### Auto-configurations (1), compared by their beans and properties

`ToolCallingAutoConfiguration`

### Left out

- **internal** (6)
  - `org.springframework.ai.model.tool.autoconfigure.ToolCallingProperties*` (6, proposed): The holder of spring.ai.tools.*; the keys are compared on their own.

## spring-ai-autoconfigure-retry

### Auto-configurations (1), compared by their beans and properties

`SpringAiRetryAutoConfiguration`

### Left out

- **internal** (2)
  - `org.springframework.ai.retry.autoconfigure.SpringAiRetryProperties*` (2, proposed): The holder of spring.ai.retry.*; the keys are compared on their own.

## spring-ai-autoconfigure-tool-search-advisor

### Auto-configurations (1), compared by their beans and properties

`ToolSearchAdvisorAutoConfiguration`

### Left out

- **internal** (4)
  - `org.springframework.ai.chat.client.advisor.toolsearch.autoconfigure.ToolSearchAdvisorProperties*` (4, proposed): The holder of spring.ai.chat.client.tool-search-advisor.*; the keys are compared on their own.

## spring-ai-autoconfigure-vector-store-observation

### Auto-configurations (1), compared by their beans and properties

`VectorStoreObservationAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.ai.vectorstore.observation.autoconfigure.VectorStoreObservationProperties` (1, proposed): The holder of spring.ai.vectorstore.observations.*; the keys are compared on their own.

## spring-ai-bedrock-converse

### Gap `org.springframework.ai.bedrock.converse`, planned in roadmap/spring_ai.md: Amazon Bedrock Converse (its own SigV4 signing), planned for later. (14)

- `org.springframework.ai.bedrock.converse`: `BedrockChatOptions`, `BedrockChatOptions.Builder`, `BedrockProxyChatModel`, `BedrockProxyChatModel.Builder`
- `org.springframework.ai.bedrock.converse.api`: `BedrockCacheOptions`, `BedrockCacheOptions.Builder`, `BedrockCacheStrategy`, `BedrockCacheTtl`, `BedrockMediaFormat`, `ConverseApiUtils`, `ConverseChatResponseStream`, `MediaFetcher`, `StreamingToolCallBuilder`, `URLValidator`

### Left out

- **differs** (1)
  - `org.springframework.ai.*Options$AbstractBuilder` (1, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).

## spring-ai-client-chat

### Found types with members missing (26)

- `org.springframework.ai.chat.client.ChatClient$ChatClientRequestSpec` (Dart `ChatClientRequestSpec`), 1 of 11: `mutate`
- `org.springframework.ai.chat.client.ChatClientAttributes`, 1 of 5: `getKey`
- `org.springframework.ai.chat.client.ChatClientRequest`, 3 of 5: `builder`, `copy`, `mutate`
- `org.springframework.ai.chat.client.ChatClientResponse`, 3 of 5: `builder`, `copy`, `mutate`
- `org.springframework.ai.chat.client.ContentFilteredException`, 1 of 3: `getChatClientResponse`
- `org.springframework.ai.chat.client.GuardrailRefusalException`, 1 of 1: `getRefusal`
- `org.springframework.ai.chat.client.advisor.AdvisorUtils` (Dart `BaseAdvisor`), 1 of 1: `onFinishReason`
- `org.springframework.ai.chat.client.advisor.ChatModelCallAdvisor`, 1 of 4: `builder`
- `org.springframework.ai.chat.client.advisor.ChatModelStreamAdvisor`, 1 of 4: `builder`
- `org.springframework.ai.chat.client.advisor.DefaultAroundAdvisorChain` (Dart `DefaultCallAdvisorChain`), 5 of 9: `DEFAULT_OBSERVATION_CONVENTION`, `builder`, `getStreamAdvisors`, `mutate`, `nextStream`
- `org.springframework.ai.chat.client.advisor.SafeGuardAdvisor`, 1 of 5: `builder`
- `org.springframework.ai.chat.client.advisor.SimpleLoggerAdvisor`, 3 of 9: `builder`, `logRequest`, `logResponse`
- `org.springframework.ai.chat.client.advisor.StructuredOutputValidationAdvisor`, 1 of 5: `builder`
- `org.springframework.ai.chat.client.advisor.ToolCallingAdvisor`, 3 of 18: `DEFAULT_TOOL_EXECUTION_ELIGIBILITY_CHECKER`, `builder`, `toolCallingManager`
- `org.springframework.ai.chat.client.advisor.api.Advisor`, 1 of 2: `DEFAULT_CHAT_MEMORY_PRECEDENCE_ORDER`
- `org.springframework.ai.chat.client.advisor.api.AdvisorChain`, 1 of 1: `getObservationRegistry`
- `org.springframework.ai.chat.client.advisor.api.BaseAdvisor`, 2 of 7: `DEFAULT_SCHEDULER`, `getScheduler`
- `org.springframework.ai.chat.client.advisor.api.MemoryAdvisor`, 2 of 2: `CONVERSATION_ID`, `getConversationId`
- `org.springframework.ai.chat.client.advisor.observation.AdvisorObservationContext`, 1 of 6: `builder`
- `org.springframework.ai.chat.client.advisor.observation.AdvisorObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.chat.client.advisor.observation.DefaultAdvisorObservationConvention`, 5 of 10: `advisorName`, `advisorOrder`, `aiOperationType`, `aiProvider`, `springAiKind`
- `org.springframework.ai.chat.client.observation.ChatClientObservationContext`, 2 of 8: `builder`, `getFormat`
- `org.springframework.ai.chat.client.observation.ChatClientObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.chat.client.observation.DefaultChatClientObservationConvention`, 7 of 12: `advisors`, `aiOperationType`, `aiProvider`, `conversationId`, `springAiKind`, `stream`, `tools`
- `org.springframework.ai.chat.evaluation.FactCheckingEvaluator`, 1 of 3: `builder`
- `org.springframework.ai.chat.evaluation.RelevancyEvaluator`, 1 of 2: `builder`

### Left out

- **differs** (28)
  - `org.springframework.ai.chat.client.ChatClient$AdvisorSpec` (1, proposed): The Consumer of an advisor spec; advisors(list, params:) takes the advisors and their parameters.
  - `org.springframework.ai.chat.client.ChatClient$EntityParamSpec` (1, proposed): The Consumer of entity's options; entity<T>(validateSchema:, useProviderStructuredOutput:) takes them as named parameters.
  - `org.springframework.ai.chat.client.ChatClient$Prompt*Spec` (2, decided (framework/starters/spring_boot_starter_ai/README.md)): The Consumer of a system or user spec; Dart has no overloads, so system(text, params:) and user(text, params:, media:) take them as named parameters.
  - `org.springframework.ai.chat.client.ChatClientMessageAggregator` (1, proposed): Aggregates a Flux of ChatClientResponse for a consumer; MessageAggregator.aggregating reads a Stream of ChatResponse as it passes.
  - `org.springframework.ai.chat.client.ChatClientRe*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.client.advisor.*$Builder` (9, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.client.advisor.LastMaxTokenSizeContentPurger` (1, proposed): Trims a message history to a token budget for the chat memory advisors; a session's WindowCompactionStrategy with CompactionWindow.tokenBudget keeps a history within a budget.
  - `org.springframework.ai.chat.client.advisor.MessageChatMemoryAdvisor*` (2, decided (framework/starters/spring_boot_starter_ai/README.md)): An advisor of the deprecated ChatMemory; SessionMemoryAdvisor replaces it.
  - `org.springframework.ai.chat.client.advisor.UsageAccumulator` (1, proposed): Adds up the usage of a tool loop's rounds; Usage has +, and ToolCallingAdvisor adds every round's usage to its answer.
  - `org.springframework.ai.chat.client.advisor.api.BaseAdvisorChain*` (2, proposed): One chain for calls and streams; DefaultCallAdvisorChain and DefaultStreamAdvisorChain are two chains made by the client.
  - `org.springframework.ai.chat.client.advisor.api.BaseChatMemoryAdvisor` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The base of the deprecated ChatMemory's advisors; the session advisors replace them.
  - `org.springframework.ai.chat.client.advisor.observation.AdvisorObservationDocumentation` (1, proposed): The observation's documentation enum; its name is DefaultAdvisorObservationConvention's, its keys AdvisorLowCardinalityKeyNames and AdvisorHighCardinalityKeyNames.
  - `org.springframework.ai.chat.client.observation.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.client.observation.ChatClientObservationDocumentation` (1, proposed): The observation's documentation enum; its name is DefaultChatClientObservationConvention's, its keys ChatClientLowCardinalityKeyNames and ChatClientHighCardinalityKeyNames.
  - `org.springframework.ai.chat.evaluation.*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
- **jvm** (1)
  - `org.springframework.ai.chat.client.ChatClientExtensionsKt` (1, proposed): Kotlin extensions.
- **internal** (9)
  - `org.springframework.ai.chat.client.DefaultChatClient*` (9, proposed): ChatClient's implementation; ChatClientBuilder, ChatClientRequestSpec, CallResponseSpec and StreamResponseSpec are concrete classes.

## spring-ai-commons

### Found types with members missing (17)

- `org.springframework.ai.content.Media`, 3 of 6: `builder`, `getData`, `getDataAsByteArray`
- `org.springframework.ai.document.DefaultContentFormatter`, 2 of 8: `builder`, `defaultConfig`
- `org.springframework.ai.document.Document`, 2 of 12: `builder`, `mutate`
- `org.springframework.ai.document.DocumentMetadata`, 1 of 3: `value`
- `org.springframework.ai.evaluation.Evaluator`, 1 of 2: `doGetSupportingData`
- `org.springframework.ai.observation.AiOperationMetadata`, 1 of 3: `builder`
- `org.springframework.ai.observation.conventions.AiProvider`, 1 of 14: `GOOGLE_GENAI_AI`
- `org.springframework.ai.reader.ExtractedTextFormatter`, 1 of 7: `builder`
- `org.springframework.ai.reader.JsonReader`, 1 of 1: `get`
- `org.springframework.ai.reader.TextReader`, 4 of 7: `get`, `getCharset`, `getResourceIdentifier`, `setCharset`
- `org.springframework.ai.template.NoOpTemplateRenderer`, 1 of 1: `apply`
- `org.springframework.ai.template.TemplateRenderer`, 1 of 1: `apply`
- `org.springframework.ai.template.ValidationMode` (Dart `TemplateValidation`), 3 of 3: `NONE`, `THROW`, `WARN`
- `org.springframework.ai.transformer.ContentFormatTransformer`, 1 of 1: `apply`
- `org.springframework.ai.transformer.splitter.TextSplitter`, 2 of 5: `apply`, `split`
- `org.springframework.ai.transformer.splitter.TokenTextSplitter`, 3 of 4: `builder`, `doSplit`, `getLastPunctuationIndex`
- `org.springframework.ai.writer.FileDocumentWriter`, 1 of 3: `accept`

### Left out

- **differs** (9)
  - `org.springframework.ai.content.Content` (1, proposed): The interface of a text with metadata shared by messages and documents; Message has its parts, Document its text and metadata, with no common interface.
  - `org.springframework.ai.content.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.content.Media$Format` (1, proposed): Constants of MIME types; Media.png, Media.jpeg and Media.pdf, and MediaType's constants (image/png and the others).
  - `org.springframework.ai.content.MediaContent` (1, proposed): The interface of a content with media; a message's media are its MediaParts.
  - `org.springframework.ai.document.*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.observation.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.reader.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.transformer.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
- **integration** (1)
  - `org.springframework.ai.observation.TracingAwareLoggingObservationHandler` (1, proposed): Logs observations with Micrometer Tracing's trace ids; the port has no tracer.
- **jvm** (1)
  - `org.springframework.ai.util.JacksonUtils` (1, proposed): Jackson's modules of Spring AI's JSON mapper.
- **internal** (3)
  - `org.springframework.ai.util.JsonHelper` (1, proposed): Spring AI's JSON conversion helpers; the ObjectMapper does that.
  - `org.springframework.ai.util.ParsingUtils` (1, proposed): Camel-case splitting helpers.
  - `org.springframework.ai.util.ResourceUtils` (1, proposed): Reads a resource's text; Resource does that.

## spring-ai-deepseek

### Found types with members missing (8)

- `org.springframework.ai.deepseek.DeepSeekChatModel`, 3 of 7: `builder`, `getOptions`, `setObservationConvention`
- `org.springframework.ai.deepseek.DeepSeekChatOptions`, 1 of 20: `getStop`
- `org.springframework.ai.deepseek.api.DeepSeekApi`, 5 of 5: `DEFAULT_CHAT_MODEL`, `builder`, `chatCompletionEntity`, `chatCompletionStream`, `chatCompletionStreamRaw`
- `org.springframework.ai.deepseek.api.DeepSeekApi$ChatCompletion` (Dart `OpenAiChatCompletion`), 3 of 7: `created`, `object`, `systemFingerprint`
- `org.springframework.ai.deepseek.api.DeepSeekApi$ChatCompletionChunk` (Dart `OpenAiChatCompletionChunk`), 4 of 8: `created`, `object`, `serviceTier`, `systemFingerprint`
- `org.springframework.ai.deepseek.api.DeepSeekApi$ChatCompletionChunk$ChunkChoice` (Dart `OpenAiChunkChoice`), 1 of 4: `logprobs`
- `org.springframework.ai.deepseek.api.DeepSeekApi$ChatCompletionRequest` (Dart `DeepSeekChatRequest`), 3 of 17: `builder`, `frequencyPenalty`, `presencePenalty`
- `org.springframework.ai.deepseek.api.ResponseFormat` (Dart `OpenAiResponseFormat`), 1 of 3: `builder`

### Left out

- **differs** (18)
  - `org.springframework.ai.deepseek.DeepSeekAssistantMessage$*Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.deepseek.*$Builder` (4, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.*Options$AbstractBuilder` (1, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).
  - `org.springframework.ai.*Api$Builder` (1, proposed): A builder of a provider's API client; the API is an @HttpExchange interface on its HTTP service group (spring.http.serviceclient.<group>.*), made by the framework.
  - `org.springframework.ai.*FinishReason` (1, proposed): An enum of a provider's finish reasons; the DTO holds the reason as a String (FinishReasonCategory classifies it).
  - `org.springframework.ai.*$Role` (1, proposed): An enum of a provider's message roles; the DTO holds the role as a String.
  - `org.springframework.ai.*$ReasoningEffort` (1, proposed): An enum of the reasoning efforts; the option is a String.
  - `org.springframework.ai.*$Type` (3, proposed): An enum of a wire value of a provider's DTO; the DTO holds it as a String.
  - `org.springframework.ai.deepseek.api.DeepSeekApi$ChatModel` (1, proposed): An enum of DeepSeek's model names; a model is a String (spring.ai.deepseek.chat.model).
  - `org.springframework.ai.deepseek.api.DeepSeekApi$LogProbs*` (3, proposed): Typed log probabilities; DeepSeek's answers are read into OpenAI's DTOs, which keep them as their JSON (OpenAiChoice.logprobs).
- **generator** (1)
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.
- **internal** (2)
  - `org.springframework.ai.deepseek.api.DeepSeekStreamFunctionCallingHelper` (1, proposed): Joins a stream's tool call chunks; the stream decoder and MessageAggregator do that.
  - `org.springframework.ai.deepseek.api.common.DeepSeekConstants` (1, proposed): Constants of the provider's name and default URL.

## spring-ai-google-genai

### Gap `org.springframework.ai.google.genai.metadata.GoogleGenAiTrafficType`, planned in unplanned: Vertex AI's traffic type in the usage (on demand, provisioned throughput); Vertex AI is not possible yet (roadmap/spring_ai.md). (1)

- `org.springframework.ai.google.genai.metadata`: `GoogleGenAiTrafficType`

### Found types with members missing (7)

- `org.springframework.ai.google.genai.GoogleGenAiChatModel`, 8 of 10: `GOOGLE_PROVIDER`, `PAYLOAD_THOUGHT_SIGNATURE`, `builder`, `destroy`, `getCachedContentService`, `getOptions`, `responseCandidateToGeneration`, `setObservationConvention`
- `org.springframework.ai.google.genai.GoogleGenAiChatOptions`, 9 of 31: `getAutoCacheThreshold`, `getAutoCacheTtl`, `getCachedContentName`, `getCandidateCount`, `getIncludeServerSideToolInvocations`, `getMaxOutputTokens`, `getResponseSchema`, `getThinkingBudget`, `getUseCachedContent`
- `org.springframework.ai.google.genai.GoogleGenAiChatOptions$ToolChoice` (Dart `GoogleGenAiToolChoice`), 1 of 3: `builder`
- `org.springframework.ai.google.genai.common.GoogleGenAiServiceTier`, 1 of 4: `getValue`
- `org.springframework.ai.google.genai.common.GoogleGenAiThinkingLevel`, 1 of 5: `THINKING_LEVEL_UNSPECIFIED`
- `org.springframework.ai.google.genai.metadata.GoogleGenAiModalityTokenCount` (Dart `GoogleGenAiModalityTokens`), 2 of 3: `from`, `getTokenCount`
- `org.springframework.ai.google.genai.metadata.GoogleGenAiUsage`, 10 of 10: `from`, `getCacheReadInputTokens`, `getCacheTokensDetails`, `getCachedContentTokenCount`, `getCandidatesTokensDetails`, `getPromptTokensDetails`, `getThoughtsTokenCount`, `getToolUsePromptTokenCount`, `getToolUsePromptTokensDetails`, `getTrafficType`

### Left out

- **differs** (20)
  - `org.springframework.ai.google.*$Builder` (4, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.google.genai.GoogleGenAiChatModel$ChatModel` (1, proposed): An enum of Gemini's model names; a model is a String (spring.ai.google.genai.chat.model).
  - `org.springframework.ai.google.genai.GoogleGenAiChatModel$Gemini*` (2, decided (framework/starters/spring_boot_starter_ai/README.md)): The request of Google's SDK (generateContent) inside the chat model; the chat model is on the Interactions API.
  - `org.springframework.ai.*Options$AbstractBuilder` (1, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).
  - `org.springframework.ai.google.genai.cache.*` (9, decided (framework/starters/spring_boot_starter_ai/README.md)): Gemini's explicit context cache (GoogleGenAiCachedContentService); the Interactions API has no explicit context caching.
  - `org.springframework.ai.google.genai.common.GoogleGenAiSafetySetting$Harm*` (3, proposed): Enums of the safety categories, thresholds and methods; GoogleGenAiSafetySetting holds them as Strings.
- **internal** (4)
  - `org.springframework.ai.google.genai.MimeTypeDetector` (1, proposed): Guesses a MIME type from a file name for Google's SDK; a Media has its MIME type.
  - `org.springframework.ai.google.genai.common.GoogleGenAiConstants` (1, proposed): Constants of the provider's name and defaults.
  - `org.springframework.ai.google.genai.schema` (2, proposed): Gemini's tool calling manager and the JSON Schema to OpenAPI schema conversion of Google's SDK; the Interactions API takes the JSON Schema as it is.
- **generator** (1)
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.

## spring-ai-google-genai-embedding

### Found types with members missing (2)

- `org.springframework.ai.google.genai.text.GoogleGenAiTextEmbeddingModel`, 2 of 5: `options`, `setObservationConvention`
- `org.springframework.ai.google.genai.text.GoogleGenAiTextEmbeddingOptions`, 2 of 7: `DEFAULT_MODEL_NAME`, `builder`

### Left out

- **differs** (4)
  - `org.springframework.ai.google.genai.*ConnectionDetails*` (2, decided (roadmap/spring_ai.md)): Builds the Google GenAI SDK's client of a model (key, project, location, Vertex AI); each model's API is an @HttpExchange interface on its HTTP service group (base-url, api-key).
  - `org.springframework.ai.google.genai.*ModelName` (1, proposed): An enum of Google's model names; a model is a String.
  - `org.springframework.ai.google.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-google-genai-image

### Found types with members missing (2)

- `org.springframework.ai.google.genai.image.GoogleGenAiImageModel`, 1 of 2: `setObservationConvention`
- `org.springframework.ai.google.genai.image.GoogleGenAiImageOptions`, 2 of 20: `DEFAULT_MODEL_NAME`, `builder`

### Left out

- **differs** (5)
  - `org.springframework.ai.google.genai.*ConnectionDetails*` (2, decided (roadmap/spring_ai.md)): Builds the Google GenAI SDK's client of a model (key, project, location, Vertex AI); each model's API is an @HttpExchange interface on its HTTP service group (base-url, api-key).
  - `org.springframework.ai.google.genai.*Metadata` (1, proposed): Typed metadata of Google's image and transcription answers; the responses carry their metadata as a map.
  - `org.springframework.ai.google.genai.*ModelName` (1, proposed): An enum of Google's model names; a model is a String.
  - `org.springframework.ai.google.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-google-genai-transcription

### Found types with members missing (2)

- `org.springframework.ai.google.genai.transcription.GoogleGenAiAudioTranscriptionOptions`, 4 of 17: `DEFAULT_MODEL_NAME`, `DEFAULT_TRANSCRIPTION_PROMPT`, `LIVE_MODEL_NAME`, `builder`
- `org.springframework.ai.google.genai.transcription.GoogleGenAiTranscriptionModel`, 2 of 4: `builder`, `setObservationConvention`

### Left out

- **differs** (5)
  - `org.springframework.ai.google.genai.*Metadata` (1, proposed): Typed metadata of Google's image and transcription answers; the responses carry their metadata as a map.
  - `org.springframework.ai.google.*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.google.genai.*ConnectionDetails*` (2, decided (roadmap/spring_ai.md)): Builds the Google GenAI SDK's client of a model (key, project, location, Vertex AI); each model's API is an @HttpExchange interface on its HTTP service group (base-url, api-key).

## spring-ai-google-genai-tts

### Found types with members missing (2)

- `org.springframework.ai.google.genai.tts.GoogleGenAiAudioSpeechOptions`, 5 of 24: `DEFAULT_AUDIO_ENCODING`, `DEFAULT_MODEL`, `DEFAULT_VOICE`, `OUTPUT_SAMPLE_RATE_HERTZ`, `builder`
- `org.springframework.ai.google.genai.tts.GoogleGenAiTextToSpeechModel`, 2 of 5: `builder`, `setObservationConvention`

### Left out

- **differs** (4)
  - `org.springframework.ai.google.*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.google.genai.*ConnectionDetails*` (2, decided (roadmap/spring_ai.md)): Builds the Google GenAI SDK's client of a model (key, project, location, Vertex AI); each model's API is an @HttpExchange interface on its HTTP service group (base-url, api-key).

## spring-ai-jsoup-document-reader

### Gap `org.springframework.ai.reader.jsoup`, planned in roadmap/spring_ai.md: An HTML document reader, planned on package:html. (2)

- `org.springframework.ai.reader.jsoup`: `JsoupDocumentReader`
- `org.springframework.ai.reader.jsoup.config`: `JsoupDocumentReaderConfig`

### Left out

- **differs** (1)
  - `org.springframework.ai.reader.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-markdown-document-reader

### Found types with members missing (2)

- `org.springframework.ai.reader.markdown.MarkdownDocumentReader`, 1 of 1: `get`
- `org.springframework.ai.reader.markdown.config.MarkdownDocumentReaderConfig` (Dart `MarkdownDocumentReader`), 2 of 6: `builder`, `defaultConfig`

### Left out

- **differs** (1)
  - `org.springframework.ai.reader.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-mcp

### Found types with members missing (9)

- `org.springframework.ai.mcp.AsyncMcpToolCallback` (Dart `McpToolCallback`), 3 of 4: `builder`, `getOriginalToolName`, `getToolDefinition`
- `org.springframework.ai.mcp.AsyncMcpToolCallbackProvider` (Dart `McpToolCallbackProvider`), 4 of 5: `asyncToolCallbacks`, `builder`, `invalidateCache`, `onApplicationEvent`
- `org.springframework.ai.mcp.McpToolUtils`, 13 of 13: `TOOL_CONTEXT_MCP_EXCHANGE_KEY`, `createToolDefinition`, `format`, `getMcpExchange`, `getToolCallbacksFromAsyncClients`, `getToolCallbacksFromSyncClients`, `prefixedToolName`, `toAsyncToolSpecification`, `toAsyncToolSpecifications`, `toStatelessAsyncToolSpecification`, `toStatelessSyncToolSpecification`, `toSyncToolSpecification`, `toSyncToolSpecifications`
- `org.springframework.ai.mcp.modern.McpModernToolUtils` (Dart `McpToolUtils`), 6 of 6: `TOOL_CONTEXT_MCP_REQUEST_CONTEXT_KEY`, `getMcpRequestContext`, `toAsyncTool`, `toAsyncTools`, `toSyncTool`, `toSyncTools`
- `org.springframework.ai.mcp.modern.client.AsyncModernMcpConnection` (Dart `McpModernConnection`), 6 of 9: `applicationClient`, `clientPerRequest`, `perRequest`, `scoped`, `transportContext`, `withTransportContext`
- `org.springframework.ai.mcp.modern.client.AsyncModernMcpToolCallback` (Dart `McpModernToolCallback`), 3 of 4: `builder`, `getOriginalToolName`, `getToolDefinition`
- `org.springframework.ai.mcp.modern.client.AsyncModernMcpToolCallbackProvider` (Dart `McpModernToolCallbackProvider`), 6 of 7: `builder`, `changed`, `changesMayBeMissed`, `getOrder`, `invalidateToolListing`, `streamEstablished`
- `org.springframework.ai.mcp.modern.client.SyncModernMcpConnection` (Dart `McpModernConnection`), 4 of 7: `applicationClient`, `clientPerRequest`, `perRequest`, `scoped`
- `org.springframework.ai.mcp.modern.client.SyncModernMcpToolCallbackProvider` (Dart `McpModernToolCallbackProvider`), 6 of 7: `builder`, `changed`, `changesMayBeMissed`, `getOrder`, `invalidateToolListing`, `streamEstablished`

### Left out

- **differs** (40)
  - `org.springframework.ai.mcp.Async*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.mcp.McpConnectionInfo*` (2, proposed): The client's capabilities, info and initialize result given to McpToolFilter and McpToolNamePrefixGenerator; they get the McpClient itself.
  - `org.springframework.ai.mcp.McpToolsChangedEvent` (1, proposed): An application event when a server's tools change; a legacy server's tools are listed again, and @McpToolListChanged methods and McpClientSpec's change consumers are told.
  - `org.springframework.ai.mcp.SyncMcpToolCallback*` (4, decided (framework/starters/spring_boot_starter_ai/README.md)): The synchronous MCP tool callback and provider; the port is asynchronous everywhere (McpToolCallback, McpToolCallbackProvider).
  - `org.springframework.ai.mcp.modern.*Registration` (4, proposed): A resource or template with its handler and required capabilities for the repositories; McpResourceSpecification and McpResourceTemplateSpecification serve every revision.
  - `org.springframework.ai.mcp.modern.InMemory*` (12, proposed): The 2026-07-28 server's tool, resource and prompt repositories; one McpServer holds the features of every revision, changed at runtime with addTool, removeTool, addResource, addPrompt and the others.
  - `org.springframework.ai.mcp.modern.McpTransportContexts` (1, proposed): Reads the request's headers from the transport context; McpRequestContext.transport has the headers and the principal.
  - `org.springframework.ai.mcp.modern.client.*ModernMcpChange*` (6, proposed): Listeners of a 2026-07-28 server's change notifications; a connection with listen true passes them to McpClientSpec's change consumers and the @Mcp*ListChanged methods.
  - `org.springframework.ai.mcp.modern.client.*ModernMcpToolCallCustomizer` (2, decided (framework/starters/spring_boot_starter_ai/README.md)): Changes each 2026-07-28 tool call; there is none, a client customizer reads the caller when a per-request client is made, in the request's zone.
  - `org.springframework.ai.mcp.modern.client.Async*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.mcp.modern.client.*ModernMcpTransportContextProvider` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The transportContextProvider of a 2026-07-28 client; there is none, a client customizer reads the caller when a per-request client is made, in the request's zone.
  - `org.springframework.ai.mcp.modern.client.SyncModernMcpToolCallback` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The synchronous 2026-07-28 tool callback; the port is asynchronous everywhere (McpModernToolCallback).
  - `org.springframework.ai.mcp.modern.client.SyncModernMcpToolCallback*$Builder` (2, proposed): A builder of the synchronous 2026-07-28 tool callback or provider; McpModernToolCallback and McpModernToolCallbackProvider take named constructor parameters.
- **generator** (1)
  - `org.springframework.ai.mcp.aot.McpHints` (1, proposed): Native image hints; the generator is the port's AOT.
- **internal** (2)
  - `org.springframework.ai.mcp.modern.McpModernAsyncUtils` (1, proposed): Runs blocking code for Reactor; every handler returns a Future.
  - `org.springframework.ai.mcp.modern.McpSchemaConverter` (1, proposed): Converts between the legacy and the 2026-07-28 schema types; the port's schema types serve both revisions.

## spring-ai-mcp-annotations

### Gap `org.springframework.ai.mcp.annotation.context.StructuredElicitResult*`, planned in roadmap/spring_ai_mcp.md: An elicitation answered as a typed value ("elicitation types as ParameterizedTypeReference's Dart equivalent, the introspected class"); McpRequestContext.elicit returns an McpElicitResult with a content map. (2)

- `org.springframework.ai.mcp.annotation.context`: `StructuredElicitResult`, `StructuredElicitResult.Builder`

### Found types with members missing (8)

- `org.springframework.ai.mcp.annotation.McpMeta`, 1 of 2: `get`
- `org.springframework.ai.mcp.annotation.McpPrompt`, 1 of 6: `metaProvider`
- `org.springframework.ai.mcp.annotation.McpResource`, 1 of 12: `metaProvider`
- `org.springframework.ai.mcp.annotation.McpTool`, 1 of 8: `metaProvider`
- `org.springframework.ai.mcp.annotation.context.McpAsyncRequestContext` (Dart `McpRequestContext`), 9 of 13: `debug`, `elicitEnabled`, `error`, `info`, `roots`, `rootsEnabled`, `sample`, `sampleEnabled`, `warn`
- `org.springframework.ai.mcp.annotation.context.McpModernRequestContext` (Dart `McpRequestContext`), 3 of 11: `context`, `requestMeta`, `transportContext`
- `org.springframework.ai.mcp.annotation.spring.AsyncMcpAnnotationProviders` (Dart `McpAnnotatedSpecifications`), 26 of 26: `completeSpecifications`, `elicitationProvider`, `elicitationSpecifications`, `loggingSpecifications`, `modernPrompts`, `modernResourceTemplates`, `modernResources`, `modernTools`, `progressProvider`, `progressSpecifications`, `promptListChangedProvider`, `promptListChangedSpecifications`, `promptSpecifications`, `resourceListChangedProvider`, `resourceListChangedSpecifications`, `resourceSpecifications`, `resourceTemplateSpecifications`, `samplingSpecifications`, `statelessCompleteSpecifications`, `statelessPromptSpecifications`, `statelessResourceSpecifications`, `statelessResourceTemplateSpecifications`, `statelessToolSpecifications`, `toolListChangedProvider`, `toolListChangedSpecifications`, `toolSpecifications`
- `org.springframework.ai.mcp.annotation.spring.ClientMcpAsyncHandlersRegistry` (Dart `McpClientHandlerRegistry`), 18 of 18: `afterSingletonsInstantiated`, `getCapabilities`, `handleElicitation`, `handleLogging`, `handleModernElicitation`, `handleModernProgress`, `handleModernPromptListChanged`, `handleModernResourceListChanged`, `handleModernToolListChanged`, `handleProgress`, `handlePromptListChanged`, `handleResourceListChanged`, `handleSampling`, `handleToolListChanged`, `isModernFormElicitationMethod`, `isModernListChangedMethod`, `isModernProgressMethod`, `isModernUrlElicitationMethod`

### Left out

- **generator** (154)
  - `org.springframework.ai.mcp.annotation.adapter.*` (3, proposed): Annotations turned into the schema's types at runtime; the generator writes the definitions at build time.
  - `org.springframework.ai.mcp.annotation.method.*` (108, proposed): Calls of annotated methods by reflection (callbacks, argument reading, result conversion); the generator writes each call at build time.
  - `org.springframework.ai.mcp.annotation.provider.*` (40, proposed): Bean scanning for annotated methods; the generator lists them (McpAnnotatedSpecifications).
  - `org.springframework.ai.mcp.annotation.spring.AnnotationProviderUtil` (1, proposed): Finds annotated methods by reflection; the generator lists them.
  - `org.springframework.ai.*AotProcessor` (1, proposed): Ahead-of-time scanning of annotated beans; the generator finds the annotated methods at build time.
  - `org.springframework.ai.*McpAnnotatedBeans` (1, proposed): The registry of beans with MCP annotations, filled by scanning; the generator lists the annotated methods (McpAnnotatedSpecifications).
- **internal** (13)
  - `org.springframework.ai.mcp.annotation.common` (7, proposed): Helpers of the MCP annotation processing (reflection predicates, icons, meta, legacy and modern conversion); the generator and the port's MCP server do that.
  - `org.springframework.ai.mcp.annotation.context.DefaultMcp*RequestContext*` (6, proposed): The request contexts' implementations; McpRequestContext is a concrete class.
- **differs** (43)
  - `org.springframework.ai.mcp.annotation.common.McpRequiredCapabilities` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Warns that requiredCapabilities is ignored by a legacy server; one server answers every revision, and the earlier ones ignore requiredCapabilities without a warning.
  - `org.springframework.ai.mcp.annotation.common.McpResourceCacheHints` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Warns that a resource's cache hints are ignored by a legacy server; one server answers every revision, and the earlier ones ignore the hints without a warning.
  - `org.springframework.ai.mcp.annotation.context.Default*Spec*` (5, proposed): The Consumer specs of a request context's requests; McpRequestContext's methods take the request or named parameters.
  - `org.springframework.ai.mcp.annotation.context.*MetaProvider` (2, proposed): A class whose getMeta() gives a feature's _meta; meta is a constant map on the annotation (meta:).
  - `org.springframework.ai.mcp.annotation.context.Mcp*SyncRequestContext` (2, decided (framework/starters/spring_boot_starter_ai/README.md)): The synchronous request context; the port is asynchronous everywhere, and McpRequestContext serves every handler.
  - `org.springframework.ai.mcp.annotation.context.McpRequestContextTypes*` (6, proposed): The Consumer specs of a request context's requests; McpRequestContext's methods take the request (createMessage(McpCreateMessageRequest), elicit(McpElicitRequest)) or named parameters (progress, log).
  - `org.springframework.ai.mcp.annotation.method.*Specification` (24, proposed): Records of a client handler (its clients and function) made from annotated methods; a client's handlers are set on McpClientSpec (an McpClientCustomizer bean) or are @McpLogging, @McpSampling, @McpElicitation, @McpProgress and @Mcp*ListChanged methods.
  - `org.springframework.ai.mcp.annotation.spring.ClientMcpSyncHandlersRegistry` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The synchronous client handlers' registry; the port is asynchronous everywhere, and McpClientHandlerRegistry serves both.
  - `org.springframework.ai.mcp.annotation.spring.SyncMcpAnnotationProviders` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): The synchronous specifications of annotated methods; the port is asynchronous everywhere, and McpAnnotatedSpecifications serves both.

## spring-ai-mistral-ai

### Gap `org.springframework.ai.mistralai.api.MistralAiApi$LogProbs*`, planned in unplanned: The log probabilities of Mistral AI's answers, which the port does not read. (3)

- `org.springframework.ai.mistralai.api`: `MistralAiApi.LogProbs`, `MistralAiApi.LogProbs.Content`, `MistralAiApi.LogProbs.Content.TopLogProbs`

### Found types with members missing (21)

- `org.springframework.ai.mistralai.MistralAiChatModel`, 7 of 9: `REFERENCE_CONTENT_METADATA`, `REFERENCE_THINKING_CONTENT_METADATA`, `SIGNATURE_PAYLOAD_KIND`, `builder`, `from`, `getOptions`, `setObservationConvention`
- `org.springframework.ai.mistralai.MistralAiChatOptions`, 1 of 21: `getStop`
- `org.springframework.ai.mistralai.MistralAiEmbeddingModel`, 2 of 6: `builder`, `setObservationConvention`
- `org.springframework.ai.mistralai.MistralAiEmbeddingOptions`, 3 of 6: `DEFAULT_EMBEDDING_MODEL`, `DEFAULT_ENCODING_FORMAT`, `builder`
- `org.springframework.ai.mistralai.api.MistralAiApi`, 5 of 5: `PROVIDER_NAME`, `builder`, `chatCompletionEntity`, `chatCompletionStream`, `embeddings`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletion` (Dart `MistralAiChatCompletion`), 1 of 6: `object`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletion$Choice` (Dart `MistralAiChoice`), 1 of 4: `logprobs`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionChunk` (Dart `MistralAiChatCompletionChunk`), 2 of 6: `created`, `object`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionChunk$ChunkChoice` (Dart `MistralAiChunkChoice`), 1 of 4: `logprobs`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionMessage` (Dart `MistralAiMessage`), 4 of 9: `extractReferenceContent`, `extractTextContent`, `extractThinkingReferenceContent`, `extractThinkingTextContent`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionRequest$ResponseFormat` (Dart `MistralAiResponseFormat`), 3 of 10: `builder`, `getSchema`, `setSchema`
- `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionRequest$ResponseFormat$JsonSchema` (Dart `MistralAiJsonSchema`), 1 of 4: `builder`
- `org.springframework.ai.mistralai.api.MistralAiApi$Embedding` (Dart `MistralAiEmbedding`), 1 of 3: `object`
- `org.springframework.ai.mistralai.api.MistralAiApi$EmbeddingList` (Dart `MistralAiEmbeddingList`), 1 of 4: `object`
- `org.springframework.ai.mistralai.api.MistralAiApi$FunctionTool$Function` (Dart `MistralAiFunction`), 2 of 8: `getJsonSchema`, `setJsonSchema`
- `org.springframework.ai.mistralai.api.MistralAiModerationApi`, 1 of 2: `builder`
- `org.springframework.ai.mistralai.api.MistralAiModerationApi$MistralAiModerationRequest` (Dart `MistralAiModerationRequest`), 1 of 2: `prompt`
- `org.springframework.ai.mistralai.moderation.MistralAiModerationModel`, 1 of 2: `builder`
- `org.springframework.ai.mistralai.moderation.MistralAiModerationOptions`, 1 of 2: `builder`
- `org.springframework.ai.mistralai.ocr.MistralAiOcrOptions`, 1 of 7: `builder`
- `org.springframework.ai.mistralai.ocr.MistralOcrApi$OCRResponse` (Dart `MistralOcrResponse`), 2 of 5: `docSizeBytes`, `pagesProcessed`

### Left out

- **differs** (31)
  - `org.springframework.ai.mistralai.*$Builder` (9, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.*Options$AbstractBuilder` (1, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).
  - `org.springframework.ai.*Api$Builder` (2, proposed): A builder of a provider's API client; the API is an @HttpExchange interface on its HTTP service group (spring.http.serviceclient.<group>.*), made by the framework.
  - `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionMessage$*Chunk*` (8, proposed): Typed content chunks (text, image URL, reference, thinking); MistralAiMessage.content is the text or the chunks as JSON, read and written by the mapping.
  - `org.springframework.ai.*$Role` (1, proposed): An enum of a provider's message roles; the DTO holds the role as a String.
  - `org.springframework.ai.*$ReasoningEffort` (1, proposed): An enum of the reasoning efforts; the option is a String.
  - `org.springframework.ai.*$Type` (2, proposed): An enum of a wire value of a provider's DTO; the DTO holds it as a String.
  - `org.springframework.ai.mistralai.api.MistralAiApi$*Model` (2, proposed): An enum of Mistral AI's model names; a model is a String (spring.ai.mistralai.*.model).
  - `org.springframework.ai.*FinishReason` (1, proposed): An enum of a provider's finish reasons; the DTO holds the reason as a String (FinishReasonCategory classifies it).
  - `org.springframework.ai.mistralai.api.MistralAiModerationApi$Categor*` (2, proposed): Typed categories of a moderation; MistralAiModerationResult holds them as maps of flags and scores.
  - `org.springframework.ai.mistralai.api.MistralAiModerationApi$Model` (1, proposed): An enum of Mistral AI's model names; a model is a String (spring.ai.mistralai.moderation.model).
  - `org.springframework.ai.mistralai.ocr.MistralOcrApi$OCRModel` (1, proposed): An enum of Mistral AI's OCR model names; a model is a String (spring.ai.mistralai.ocr.model).
- **generator** (1)
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.
- **jvm** (2)
  - `org.springframework.ai.mistralai.api.MistralAiApi$ChatCompletionMessage$Content*izer` (2, proposed): Jackson serializers of a message's content.
- **internal** (1)
  - `org.springframework.ai.mistralai.api.MistralAiStreamFunctionCallingHelper` (1, proposed): Joins a stream's tool call chunks; the stream decoder and MessageAggregator do that.

## spring-ai-model

### Gap `org.springframework.ai.audio.transcription.observation.TranscriptionModelTranscriptObservationHandler`, planned in unplanned: The handler that logs a transcription's text (spring.ai.audio.transcription.observations.log-transcript). (1)

- `org.springframework.ai.audio.transcription.observation`: `TranscriptionModelTranscriptObservationHandler`

### Gap `org.springframework.ai.audio.tts.observation.TextToSpeechModelTextContentObservationHandler`, planned in unplanned: The handler that logs the text given to a speech model (spring.ai.audio.speech.observations.log-text). (1)

- `org.springframework.ai.audio.tts.observation`: `TextToSpeechModelTextContentObservationHandler`

### Gap `org.springframework.ai.chat.metadata.PromptMetadata*`, planned in unplanned: The prompt's metadata (content filter results per prompt, as Microsoft Foundry sends) in ChatResponseMetadata. (2)

- `org.springframework.ai.chat.metadata`: `PromptMetadata`, `PromptMetadata.PromptFilterMetadata`

### Gap `org.springframework.ai.image.observation.ImageModelPromptContentObservationHandler`, planned in unplanned: The handler that logs an image prompt (spring.ai.image.observations.log-prompt). (1)

- `org.springframework.ai.image.observation`: `ImageModelPromptContentObservationHandler`

### Found types with members missing (109)

- `org.springframework.ai.audio.transcription.AudioTranscription` (Dart `AudioTranscriptionResponse`), 2 of 3: `getOutput`, `withTranscriptionMetadata`
- `org.springframework.ai.audio.transcription.AudioTranscriptionPrompt`, 1 of 2: `getInstructions`
- `org.springframework.ai.audio.transcription.AudioTranscriptionResponse`, 2 of 3: `getResult`, `getResults`
- `org.springframework.ai.audio.transcription.observation.DefaultTranscriptionModelObservationConvention`, 4 of 9: `aiOperationType`, `aiProvider`, `requestModel`, `requestStream`
- `org.springframework.ai.audio.transcription.observation.TranscriptionModelObservationContext`, 2 of 3: `builder`, `getOperationType`
- `org.springframework.ai.audio.transcription.observation.TranscriptionModelObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.audio.transcription.observation.TranscriptionModelObservationDocumentation` (Dart `TranscriptionModelObservations`), 1 of 1: `TRANSCRIPTION_MODEL_OPERATION`
- `org.springframework.ai.audio.tts.Speech` (Dart `TextToSpeechResponse`), 2 of 2: `getMetadata`, `getOutput`
- `org.springframework.ai.audio.tts.TextToSpeechOptions`, 1 of 5: `builder`
- `org.springframework.ai.audio.tts.TextToSpeechPrompt`, 1 of 3: `getInstructions`
- `org.springframework.ai.audio.tts.TextToSpeechResponse`, 3 of 3: `getMetadata`, `getResult`, `getResults`
- `org.springframework.ai.audio.tts.observation.DefaultTextToSpeechModelObservationConvention`, 7 of 12: `aiOperationType`, `aiProvider`, `requestAudioResponseFormat`, `requestAudioSpeed`, `requestAudioVoice`, `requestModel`, `requestStream`
- `org.springframework.ai.audio.tts.observation.TextToSpeechModelObservationContext`, 2 of 3: `builder`, `getOperationType`
- `org.springframework.ai.audio.tts.observation.TextToSpeechModelObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.audio.tts.observation.TextToSpeechModelObservationDocumentation` (Dart `TextToSpeechModelObservations`), 1 of 1: `TEXT_TO_SPEECH_MODEL_OPERATION`
- `org.springframework.ai.chat.messages.AssistantMessage`, 3 of 7: `builder`, `copy`, `mutate`
- `org.springframework.ai.chat.messages.AssistantMessage$ToolCall` (Dart `ToolCallPart`), 1 of 4: `type`
- `org.springframework.ai.chat.messages.MessageType`, 1 of 5: `getValue`
- `org.springframework.ai.chat.messages.SystemMessage`, 3 of 3: `builder`, `copy`, `mutate`
- `org.springframework.ai.chat.messages.ToolResponseMessage`, 3 of 5: `builder`, `getResults`, `mutate`
- `org.springframework.ai.chat.messages.ToolResponseMessage$ToolResponse` (Dart `ToolResultPart`), 1 of 3: `responseData`
- `org.springframework.ai.chat.messages.UserMessage`, 3 of 4: `builder`, `copy`, `mutate`
- `org.springframework.ai.chat.messages.part.MediaPart`, 4 of 5: `attributes`, `of`, `payload`, `withAttributes`
- `org.springframework.ai.chat.messages.part.MessagePart`, 4 of 4: `PROVIDER_ATTRIBUTE`, `attributes`, `payload`, `withAttributes`
- `org.springframework.ai.chat.messages.part.OpaquePayload`, 2 of 3: `data`, `kind`
- `org.springframework.ai.chat.messages.part.ReasoningPart`, 5 of 7: `attributes`, `of`, `replayableTo`, `summary`, `withAttributes`
- `org.springframework.ai.chat.messages.part.TextPart`, 4 of 5: `attributes`, `of`, `payload`, `withAttributes`
- `org.springframework.ai.chat.messages.part.ToolCallPart`, 4 of 5: `attributes`, `of`, `toolCall`, `withAttributes`
- `org.springframework.ai.chat.messages.part.ToolResultPart`, 3 of 9: `of`, `toToolResponse`, `withAttributes`
- `org.springframework.ai.chat.messages.part.UnknownPart`, 6 of 7: `SPRING_AI_PROVIDER`, `attributes`, `kind`, `provider`, `rawJson`, `withAttributes`
- `org.springframework.ai.chat.metadata.ChatGenerationMetadata`, 9 of 11: `NULL`, `builder`, `containsKey`, `entrySet`, `get`, `getContentFilters`, `getFinishReasonCategory`, `getOrDefault`, `keySet`
- `org.springframework.ai.chat.metadata.ChatResponseMetadata`, 2 of 6: `builder`, `getPromptMetadata`
- `org.springframework.ai.chat.model.ChatModel`, 1 of 3: `getOptions`
- `org.springframework.ai.chat.model.ChatResponse`, 2 of 7: `builder`, `hasFinishReasons`
- `org.springframework.ai.chat.model.ToolContext`, 1 of 1: `getContext`
- `org.springframework.ai.chat.observation.ChatModelObservationContext`, 1 of 2: `builder`
- `org.springframework.ai.chat.observation.ChatModelObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.chat.observation.ChatModelObservationDocumentation` (Dart `ChatModelObservations`), 1 of 1: `CHAT_MODEL_OPERATION`
- `org.springframework.ai.chat.observation.DefaultChatModelObservationConvention`, 20 of 25: `aiOperationType`, `aiProvider`, `requestFrequencyPenalty`, `requestMaxTokens`, `requestModel`, `requestPresencePenalty`, `requestStopSequences`, `requestStream`, `requestTemperature`, `requestTools`, `requestTopK`, `requestTopP`, `responseFinishReasons`, `responseId`, `responseModel`, `usageCacheReadInputTokens`, `usageCacheWriteInputTokens`, `usageInputTokens`, `usageOutputTokens`, `usageTotalTokens`
- `org.springframework.ai.chat.prompt.ChatOptions$Builder` (Dart `ChatOptionsBuilder`), 1 of 10: `combineWith`
- `org.springframework.ai.chat.prompt.DefaultChatOptionsBuilder` (Dart `ChatOptions`), 3 of 11: `build`, `combineWith`, `self`
- `org.springframework.ai.chat.prompt.Prompt`, 5 of 13: `builder`, `copy`, `getContents`, `getInstructions`, `mutate`
- `org.springframework.ai.chat.prompt.PromptTemplate`, 3 of 7: `add`, `builder`, `mutate`
- `org.springframework.ai.chat.prompt.SystemPromptTemplate`, 1 of 3: `builder`
- `org.springframework.ai.converter.BeanOutputConverter`, 3 of 6: `generateSchema`, `getJsonMapper`, `getJsonSchemaMap`
- `org.springframework.ai.converter.CompositeResponseTextCleaner`, 1 of 2: `builder`
- `org.springframework.ai.converter.StructuredOutputConverter`, 1 of 2: `NO_JSON_SCHEMA`
- `org.springframework.ai.converter.ThinkingTagCleaner`, 1 of 2: `builder`
- `org.springframework.ai.decision.DecisionOptions`, 2 of 3: `builder`, `mutate`
- `org.springframework.ai.decision.DecisionPrompt`, 3 of 5: `builder`, `getInstructions`, `mutate`
- `org.springframework.ai.decision.DecisionResponse`, 1 of 11: `builder`
- `org.springframework.ai.decision.DecisionResponseMetadata`, 1 of 4: `builder`
- `org.springframework.ai.decision.answer.ChoiceAnswer`, 1 of 6: `builder`
- `org.springframework.ai.decision.answer.RefusalAnswer`, 1 of 2: `builder`
- `org.springframework.ai.decision.answer.ScoreAnswer`, 1 of 6: `builder`
- `org.springframework.ai.decision.answer.YesNoAnswer`, 1 of 4: `builder`
- `org.springframework.ai.decision.input.ConversationInput`, 1 of 2: `parts`
- `org.springframework.ai.decision.observation.DecisionModelObservationContext`, 2 of 2: `builder`, `getOperationType`
- `org.springframework.ai.decision.observation.DecisionModelObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.decision.observation.DecisionModelObservationDocumentation` (Dart `DecisionModelObservations`), 1 of 1: `DECISION_MODEL_OPERATION`
- `org.springframework.ai.decision.observation.DefaultDecisionModelObservationConvention`, 8 of 13: `aiOperationType`, `aiProvider`, `requestModel`, `responseId`, `responseModel`, `usageInputTokens`, `usageOutputTokens`, `usageTotalTokens`
- `org.springframework.ai.decision.question.ChoiceQuestion`, 1 of 5: `builder`
- `org.springframework.ai.decision.question.ScoreLevel`, 1 of 3: `builder`
- `org.springframework.ai.decision.question.ScoreQuestion`, 1 of 5: `builder`
- `org.springframework.ai.decision.question.YesNoQuestion`, 2 of 5: `builder`, `of`
- `org.springframework.ai.embedding.DocumentEmbeddingRequest`, 1 of 2: `getInstructions`
- `org.springframework.ai.embedding.Embedding`, 1 of 3: `getMetadata`
- `org.springframework.ai.embedding.EmbeddingOptions`, 1 of 3: `builder`
- `org.springframework.ai.embedding.EmbeddingRequest`, 1 of 2: `getInstructions`
- `org.springframework.ai.embedding.EmbeddingResponse`, 2 of 3: `getMetadata`, `getResult`
- `org.springframework.ai.embedding.observation.DefaultEmbeddingModelObservationConvention`, 7 of 12: `aiOperationType`, `aiProvider`, `requestEmbeddingDimension`, `requestModel`, `responseModel`, `usageInputTokens`, `usageTotalTokens`
- `org.springframework.ai.embedding.observation.EmbeddingModelObservationContext`, 1 of 1: `builder`
- `org.springframework.ai.embedding.observation.EmbeddingModelObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.embedding.observation.EmbeddingModelObservationDocumentation` (Dart `EmbeddingModelObservations`), 1 of 1: `EMBEDDING_MODEL_OPERATION`
- `org.springframework.ai.image.ImagePrompt`, 1 of 2: `getInstructions`
- `org.springframework.ai.image.observation.DefaultImageModelObservationConvention`, 6 of 11: `aiOperationType`, `aiProvider`, `requestImageFormat`, `requestImageSize`, `requestImageStyle`, `requestModel`
- `org.springframework.ai.image.observation.ImageModelObservationContext`, 2 of 2: `builder`, `getOperationType`
- `org.springframework.ai.image.observation.ImageModelObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.image.observation.ImageModelObservationDocumentation` (Dart `ImageModelObservations`), 1 of 1: `IMAGE_MODEL_OPERATION`
- `org.springframework.ai.model.tool.DefaultToolCallingManager`, 1 of 6: `builder`
- `org.springframework.ai.model.tool.ToolCallDecisions`, 1 of 8: `of`
- `org.springframework.ai.model.tool.ToolCallingChatOptions` (Dart `ChatOptions`), 2 of 7: `mergeToolContext`, `validateToolCallbacks`
- `org.springframework.ai.model.tool.ToolCallingManager`, 1 of 3: `builder`
- `org.springframework.ai.model.tool.ToolExecutionResult`, 1 of 7: `builder`
- `org.springframework.ai.model.transformer.KeywordMetadataEnricher`, 2 of 5: `apply`, `builder`
- `org.springframework.ai.model.transformer.SummaryMetadataEnricher`, 1 of 2: `apply`
- `org.springframework.ai.moderation.Categories` (Dart `ModerationCategories`), 1 of 19: `builder`
- `org.springframework.ai.moderation.CategoryScores` (Dart `ModerationCategories`), 1 of 19: `builder`
- `org.springframework.ai.moderation.Generation`, 1 of 3: `generationMetadata`
- `org.springframework.ai.moderation.Moderation` (Dart `ModerationResponse`), 1 of 4: `builder`
- `org.springframework.ai.moderation.ModerationPrompt`, 1 of 3: `getInstructions`
- `org.springframework.ai.moderation.ModerationResponse`, 2 of 3: `getMetadata`, `getResult`
- `org.springframework.ai.moderation.ModerationResult`, 1 of 7: `builder`
- `org.springframework.ai.tool.ToolCallback`, 3 of 4: `getToolDefinition`, `getToolMetadata`, `logger`
- `org.springframework.ai.tool.ToolCallbackProvider`, 1 of 2: `from`
- `org.springframework.ai.tool.augment.AugmentedToolCallback`, 2 of 3: `getToolDefinition`, `getToolMetadata`
- `org.springframework.ai.tool.augment.AugmentedToolCallbackProvider`, 1 of 2: `builder`
- `org.springframework.ai.tool.augment.ToolInputSchemaAugmenter$AugmentedArgumentType` (Dart `AugmentedArgumentType`), 1 of 4: `type`
- `org.springframework.ai.tool.definition.ToolDefinition`, 1 of 4: `builder`
- `org.springframework.ai.tool.execution.DefaultToolExecutionExceptionProcessor`, 1 of 2: `builder`
- `org.springframework.ai.tool.execution.ToolExecutionException`, 1 of 1: `getToolDefinition`
- `org.springframework.ai.tool.function.FunctionToolCallback`, 3 of 4: `builder`, `getToolDefinition`, `getToolMetadata`
- `org.springframework.ai.tool.metadata.ToolMetadata`, 2 of 4: `builder`, `from`
- `org.springframework.ai.tool.method.MethodToolCallback`, 3 of 4: `builder`, `getToolDefinition`, `getToolMetadata`
- `org.springframework.ai.tool.method.MethodToolCallbackProvider` (Dart `ToolMethodPostProcessor`), 2 of 2: `builder`, `getToolCallbacks`
- `org.springframework.ai.tool.observation.DefaultToolCallingObservationConvention`, 8 of 13: `aiOperationType`, `aiProvider`, `springAiKind`, `toolCallId`, `toolDefinitionDescription`, `toolDefinitionName`, `toolDefinitionSchema`, `toolType`
- `org.springframework.ai.tool.observation.ToolCallingObservationContext`, 1 of 9: `builder`
- `org.springframework.ai.tool.observation.ToolCallingObservationConvention`, 1 of 1: `supportsContext`
- `org.springframework.ai.util.json.schema.JsonSchemaGenerator`, 3 of 3: `convertTypeValuesToUpperCase`, `generateForMethodInput`, `generateForType`

### Left out

- **generator** (9)
  - `org.springframework.ai.*RuntimeHints` (4, proposed): Native image hints; the generator is the port's AOT.
  - `org.springframework.ai.tool.support` (2, proposed): Tool definitions read from methods by reflection (ToolDefinitions, ToolUtils); the generator writes each @Tool's definition and schema at build time.
  - `org.springframework.ai.util.json.schema.*SchemaModule*` (3, proposed): The victools schema generator's modules (@ToolParam, @JsonPropertyDescription, nullability); the generator writes @Tool and @McpTool schemas at build time.
- **differs** (106)
  - `org.springframework.ai.audio.*Metadata` (3, proposed): Typed metadata of a transcription or speech answer; AudioTranscriptionResponse and TextToSpeechResponse carry their metadata as a map.
  - `org.springframework.ai.audio.*$Builder` (4, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.*ModelObservationDocumentation$*CardinalityKeyNames` (12, proposed): A model observation's key names; every model observation's keys are AiObservationAttributes (Spring AI's key names take their values from it too).
  - `org.springframework.ai.chat.memory.*` (5, decided (framework/starters/spring_boot_starter_ai/README.md)): The deprecated ChatMemory and its repositories; sessions (SessionService, SessionAdvisors) replace them.
  - `org.springframework.ai.chat.messages.*$Builder` (4, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.messages.part.StreamingPart*` (2, proposed): The partial-part attributes of a stream; a streamed tool call's pieces are ToolCallParts marked partial, joined by MessageAggregator.
  - `org.springframework.ai.chat.metadata.*Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.model.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.observation.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.prompt.Prompt$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.chat.prompt.*Template$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.converter.*$Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.converter.FormatProvider` (1, proposed): The interface of getFormat(); StructuredOutputConverter has its format.
  - `org.springframework.ai.decision.*$Builder` (14, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.decision.DecisionResultMetadata` (1, proposed): Typed metadata of a decision's result; DecisionResult carries its metadata as a map.
  - `org.springframework.ai.embedding.*Builder` (4, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.embedding.Embedding*Metadata` (2, proposed): Typed metadata of an embedding answer or result; EmbeddingResponse carries its metadata as a map.
  - `org.springframework.ai.embedding.EmbeddingResultMetadata$*` (2, proposed): The modality of an embedding's input (text, image, audio, video); an embedding's metadata is a map.
  - `org.springframework.ai.image.ImageGenerationMetadata` (1, proposed): Typed metadata of a generated image; ImageGeneration carries its metadata as a map.
  - `org.springframework.ai.image.*Builder` (2, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.model.*ResponseMetadata` (3, proposed): The generic response metadata (a map with typed access); the port's responses carry their metadata as a map or ChatResponseMetadata.
  - `org.springframework.ai.model.*ModelDescription` (3, proposed): The interface of the providers' model name enums; a model is a String.
  - `org.springframework.ai.model.Model` (1, proposed): A generic model of request and response types; each model is an interface of its own (ChatModel, EmbeddingModel, ImageModel, TranscriptionModel, TextToSpeechModel, ModerationModel, DecisionModel).
  - `org.springframework.ai.model.Model*` (4, proposed): Generic request, response, result and options interfaces of the models; each model has its own concrete types.
  - `org.springframework.ai.model.ResultMetadata` (1, proposed): The generic result metadata; results carry their metadata as a map or ChatGenerationMetadata.
  - `org.springframework.ai.model.StreamingModel` (1, proposed): A generic streaming model; each model interface streams itself (ChatModel.stream, TranscriptionModel, TextToSpeechModel).
  - `org.springframework.ai.model.*$Builder` (7, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.moderation.*Builder` (5, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.moderation.Moderation*Metadata` (2, proposed): Typed metadata of a moderation answer; ModerationResponse carries its metadata as a map.
  - `org.springframework.ai.support.UsageCalculator` (1, proposed): Adds up the usage of a tool loop's rounds; Usage has +, and ToolCallingAdvisor adds every round's usage to its answer.
  - `org.springframework.ai.tool.StaticToolCallbackProvider` (1, proposed): A provider of a fixed list of callbacks; tools(...) and defaultTools(...) take a list of ToolCallbacks as it is, ToolCallbackProvider.from turns objects into callbacks.
  - `org.springframework.ai.tool.*$Builder` (8, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.tool.observation.ToolCallingObservationDocumentation` (1, proposed): The observation's documentation enum; its name is DefaultToolCallingObservationConvention's, its keys ToolCallingLowCardinalityKeyNames and ToolCallingHighCardinalityKeyNames.
  - `org.springframework.ai.util.json.schema.JsonSchemaGenerator$SchemaOption` (1, proposed): Options of the victools generator; entity<T>() schemas come from core's JsonSchemaGenerator over the introspection, with the ObjectMapper's settings.
  - `org.springframework.ai.util.json.schema.SchemaType` (1, proposed): JSON Schema or OpenAPI schema output; every schema is JSON Schema (draft 2020-12), which every provider of the starter takes.
- **internal** (24)
  - `org.springframework.ai.audio.tts.DefaultTextToSpeechOptions` (1, proposed): TextToSpeechOptions' implementation; TextToSpeechOptions is a concrete class.
  - `org.springframework.ai.chat.messages.AbstractMessage` (1, proposed): The base class of messages; the port's messages are classes of ordered parts on Message.
  - `org.springframework.ai.chat.metadata.DefaultChatGenerationMetadata*` (2, proposed): ChatGenerationMetadata's implementation; ChatGenerationMetadata is a concrete class.
  - `org.springframework.ai.chat.metadata.DefaultUsage` (1, proposed): Usage's implementation; Usage is a concrete class.
  - `org.springframework.ai.chat.metadata.EmptyUsage` (1, proposed): The empty usage; Usage.empty.
  - `org.springframework.ai.chat.model.MessageAggregator$DefaultUsage` (1, proposed): Usage's implementation inside MessageAggregator; Usage is a concrete class.
  - `org.springframework.ai.chat.prompt.DefaultChatOptions` (1, proposed): ChatOptions' implementation; ChatOptions is a concrete class.
  - `org.springframework.ai.converter.Abstract*OutputConverter` (2, proposed): Bases of the output converters on Spring's ConversionService and message converters; the converters read the text with the ObjectMapper.
  - `org.springframework.ai.decision.DefaultDecisionOptions` (1, proposed): DecisionOptions' implementation; DecisionOptions is a concrete class.
  - `org.springframework.ai.embedding.AbstractEmbeddingModel` (1, proposed): The base of the embedding models (known dimensions); EmbeddingModel is an abstract class with those defaults.
  - `org.springframework.ai.embedding.DefaultEmbeddingOptions` (1, proposed): EmbeddingOptions' implementation; EmbeddingOptions is a concrete class.
  - `org.springframework.ai.model.EmbeddingUtils` (1, proposed): Conversions between float lists and arrays; Dart lists are used as they are.
  - `org.springframework.ai.model.ModelOptionsUtils` (1, proposed): Options merged and copied by reflection and JSON; each options class has its own mergedWith and mutate.
  - `org.springframework.ai.model.SpringAIModel*` (2, proposed): The constants of spring.ai.model.* and of the providers' names for the auto-configurations' conditions; the port's build switches read the keys.
  - `org.springframework.ai.model.tool.Default*ChatOptions` (2, proposed): The implementations of the tool calling and structured output options; ChatOptions is a concrete class holding them.
  - `org.springframework.ai.model.tool.DefaultToolExecutionResult` (1, proposed): ToolExecutionResult's implementation; ToolExecutionResult is a concrete class.
  - `org.springframework.ai.model.tool.internal` (1, proposed): The Reactor context of a tool call; the port's tool calls are plain Futures and get their ToolContext as an argument.
  - `org.springframework.ai.tool.definition.DefaultToolDefinition` (1, proposed): ToolDefinition's implementation; ToolDefinition is a concrete class.
  - `org.springframework.ai.tool.metadata.DefaultToolMetadata` (1, proposed): ToolMetadata's implementation; ToolMetadata is a concrete class.
  - `org.springframework.ai.util.json.schema.JsonSchemaUtils` (1, proposed): Schema helpers (OpenAPI conversion, required fields); the generator and core's JsonSchemaGenerator write finished schemas.
- **jvm** (5)
  - `org.springframework.ai.chat.messages.part.MediaPart$*` (3, proposed): Jackson DTOs of a MediaPart; the session codec writes a part's JSON itself.
  - `org.springframework.ai.model.KotlinModule` (1, proposed): Jackson's Kotlin module.
  - `org.springframework.ai.tool.resolution.TypeResolverHelper` (1, proposed): Java generics resolved by reflection for function tools; FunctionToolCallback takes the input type as a TypeInfo.

## spring-ai-ollama

### Gap `org.springframework.ai.ollama.api.OllamaApi$CopyModelRequest`, planned in unplanned: Copying a model (/api/copy); OllamaModelsApi lists, pulls and deletes. (1)

- `org.springframework.ai.ollama.api`: `OllamaApi.CopyModelRequest`

### Gap `org.springframework.ai.ollama.api.OllamaApi$Model$Details`, planned in unplanned: The details of a listed model (format, family, parameter size, quantization); OllamaModelSummary has its name, size and digest. (1)

- `org.springframework.ai.ollama.api`: `OllamaApi.Model.Details`

### Gap `org.springframework.ai.ollama.api.OllamaApi$ShowModel*`, planned in unplanned: A model's details (/api/show); OllamaModelsApi lists, pulls and deletes. (2)

- `org.springframework.ai.ollama.api`: `OllamaApi.ShowModelRequest`, `OllamaApi.ShowModelResponse`

### Found types with members missing (13)

- `org.springframework.ai.ollama.OllamaChatModel`, 3 of 5: `builder`, `getOptions`, `setObservationConvention`
- `org.springframework.ai.ollama.OllamaDecisionModel`, 3 of 4: `DEFAULT_MODEL`, `builder`, `getOptions`
- `org.springframework.ai.ollama.OllamaEmbeddingModel`, 2 of 4: `builder`, `setObservationConvention`
- `org.springframework.ai.ollama.api.OllamaApi`, 6 of 10: `REQUEST_BODY_NULL_ERROR`, `builder`, `copyModel`, `embed`, `showModel`, `streamingChat`
- `org.springframework.ai.ollama.api.OllamaApi$ChatRequest` (Dart `OllamaChatRequest`), 1 of 9: `builder`
- `org.springframework.ai.ollama.api.OllamaApi$Message` (Dart `OllamaMessage`), 1 of 7: `builder`
- `org.springframework.ai.ollama.api.OllamaApi$Model` (Dart `OllamaModelSummary`), 1 of 6: `details`
- `org.springframework.ai.ollama.api.OllamaApi$PullModelRequest` (Dart `OllamaPullModelRequest`), 3 of 5: `insecure`, `password`, `username`
- `org.springframework.ai.ollama.api.OllamaChatOptions`, 4 of 44: `filterNonSupportedFields`, `getNumPredict`, `getStop`, `getThinkOption`
- `org.springframework.ai.ollama.api.OllamaEmbeddingOptions`, 2 of 19: `builder`, `filterNonSupportedFields`
- `org.springframework.ai.ollama.api.ThinkOption` (Dart `OllamaThinkOption`), 1 of 1: `toJsonValue`
- `org.springframework.ai.ollama.decision.OllamaDecisionOptions`, 2 of 2: `builder`, `mutate`
- `org.springframework.ai.ollama.management.ModelManagementOptions`, 2 of 6: `builder`, `defaults`

### Left out

- **differs** (16)
  - `org.springframework.ai.ollama.*$Builder` (9, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.*Api$Builder` (1, proposed): A builder of a provider's API client; the API is an @HttpExchange interface on its HTTP service group (spring.http.serviceclient.<group>.*), made by the framework.
  - `org.springframework.ai.*$Type` (1, proposed): An enum of a wire value of a provider's DTO; the DTO holds it as a String.
  - `org.springframework.ai.*$Role` (1, proposed): An enum of a provider's message roles; the DTO holds the role as a String.
  - `org.springframework.ai.*Options$AbstractBuilder` (1, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).
  - `org.springframework.ai.ollama.api.OllamaModel` (1, proposed): An enum of Ollama's model names; a model is a String (spring.ai.ollama.chat.model).
  - `org.springframework.ai.ollama.api.ThinkOption$*` (2, proposed): The boolean and level kinds of the think option; OllamaThinkOption holds a bool or a level (enabled, disabled, OllamaThinkOption.level).
- **generator** (1)
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.
- **internal** (2)
  - `org.springframework.ai.ollama.api.OllamaApiHelper` (1, proposed): Helpers of the stream's chunks; the stream decoder does that.
  - `org.springframework.ai.ollama.api.common.OllamaApiConstants` (1, proposed): Constants of the provider's name and default URL.
- **jvm** (2)
  - `org.springframework.ai.ollama.api.ThinkOption$ThinkOption*izer` (2, proposed): Jackson serializers of the think option.

## spring-ai-openai

### Found types with members missing (28)

- `org.springframework.ai.openai.OpenAiAudioSpeechModel`, 3 of 6: `builder`, `mutate`, `setObservationConvention`
- `org.springframework.ai.openai.OpenAiAudioSpeechOptions`, 6 of 11: `DEFAULT_RESPONSE_FORMAT`, `DEFAULT_SPEECH_MODEL`, `DEFAULT_SPEED`, `DEFAULT_VOICE`, `builder`, `getResponseFormat`
- `org.springframework.ai.openai.OpenAiAudioTranscriptionModel`, 4 of 6: `builder`, `getOptions`, `mutate`, `setObservationConvention`
- `org.springframework.ai.openai.OpenAiAudioTranscriptionOptions`, 4 of 13: `DEFAULT_RESPONSE_FORMAT`, `DEFAULT_TRANSCRIPTION_MODEL`, `builder`, `isDiarizedJsonWorkaroundEnabled`
- `org.springframework.ai.openai.OpenAiChatModel`, 6 of 8: `CHAT_COMPLETIONS_PROVIDER`, `PAYLOAD_TOOL_CALL_ADDITIONAL_PROPERTIES`, `builder`, `getOptions`, `parseToolChoice`, `setObservationConvention`
- `org.springframework.ai.openai.OpenAiChatModel$ResponseFormat` (Dart `OpenAiResponseFormat`), 3 of 7: `builder`, `getStrict`, `setStrict`
- `org.springframework.ai.openai.OpenAiChatOptions`, 14 of 50: `DEFAULT_CHAT_MODEL`, `getApiKey`, `getBaseUrl`, `getCredential`, `getDeploymentName`, `getMaxRetries`, `getMicrosoftDeploymentName`, `getMicrosoftFoundryServiceVersion`, `getOrganizationId`, `getProxy`, `getStop`, `getTimeout`, `isGitHubModels`, `isMicrosoftFoundry`
- `org.springframework.ai.openai.OpenAiChatOptions$AudioParameters` (Dart `OpenAiAudioParameters`), 1 of 3: `toChatCompletionAudioParam`
- `org.springframework.ai.openai.OpenAiChatOptions$StreamOptions` (Dart `OpenAiStreamOptions`), 1 of 4: `builder`
- `org.springframework.ai.openai.OpenAiDecisionModel`, 3 of 4: `builder`, `getOptions`, `mutate`
- `org.springframework.ai.openai.OpenAiDecisionOptions`, 3 of 4: `DEFAULT_DECISION_MODEL`, `builder`, `mutate`
- `org.springframework.ai.openai.OpenAiEmbeddingModel`, 3 of 6: `builder`, `getOptions`, `setObservationConvention`
- `org.springframework.ai.openai.OpenAiEmbeddingOptions`, 3 of 7: `DEFAULT_EMBEDDING_MODEL`, `builder`, `toOpenAiCreateParams`
- `org.springframework.ai.openai.OpenAiEmbeddingOptions$EncodingFormat` (Dart `OpenAiEmbeddingEncodingFormat`), 1 of 3: `getValue`
- `org.springframework.ai.openai.OpenAiImageModel`, 3 of 4: `builder`, `getOptions`, `setObservationConvention`
- `org.springframework.ai.openai.OpenAiImageOptions`, 3 of 11: `DEFAULT_IMAGE_MODEL`, `builder`, `toOpenAiImageGenerateParams`
- `org.springframework.ai.openai.OpenAiModerationModel`, 3 of 4: `builder`, `getOptions`, `mutate`
- `org.springframework.ai.openai.OpenAiModerationOptions`, 2 of 2: `DEFAULT_MODERATION_MODEL`, `builder`
- `org.springframework.ai.openai.metadata.OpenAiRateLimit`, 6 of 7: `getRequestsLimit`, `getRequestsRemaining`, `getRequestsReset`, `getTokensLimit`, `getTokensRemaining`, `getTokensReset`
- `org.springframework.ai.openai.responses.HostedTool`, 1 of 1: `toTool`
- `org.springframework.ai.openai.responses.HostedTool$CodeInterpreter` (Dart `CodeInterpreterTool`), 2 of 3: `of`, `toTool`
- `org.springframework.ai.openai.responses.HostedTool$FileSearch` (Dart `FileSearchTool`), 2 of 4: `of`, `toTool`
- `org.springframework.ai.openai.responses.HostedTool$ImageGeneration` (Dart `ImageGenerationTool`), 2 of 4: `of`, `toTool`
- `org.springframework.ai.openai.responses.HostedTool$Mcp` (Dart `RemoteMcpTool`), 2 of 8: `of`, `toTool`
- `org.springframework.ai.openai.responses.HostedTool$Raw` (Dart `RawHostedTool`), 1 of 2: `toTool`
- `org.springframework.ai.openai.responses.HostedTool$WebSearch` (Dart `WebSearchTool`), 2 of 4: `of`, `toTool`
- `org.springframework.ai.openai.responses.OpenAiResponsesChatModel`, 3 of 5: `builder`, `getOptions`, `setObservationConvention`
- `org.springframework.ai.openai.responses.OpenAiResponsesChatOptions`, 12 of 43: `DEFAULT_CHAT_MODEL`, `getApiKey`, `getBaseUrl`, `getCredential`, `getDeploymentName`, `getMaxRetries`, `getMicrosoftDeploymentName`, `getMicrosoftFoundryServiceVersion`, `getOrganizationId`, `getProxy`, `getTimeout`, `isMicrosoftFoundry`

### Left out

- **differs** (35)
  - `org.springframework.ai.openai.AbstractOpenAiOptions` (1, proposed): The connection settings in the options of OpenAI's models; a model's connection (base URL, key, Foundry, timeout, headers) is in its properties and OpenAiConnection.
  - `org.springframework.ai.*Options$AbstractBuilder` (4, proposed): A builder; the Dart class takes named constructor parameters (and mutate where Spring has it).
  - `org.springframework.ai.openai.*$Builder` (19, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.openai.OpenAiAudioSpeechOptions$AudioResponseFormat` (1, proposed): An enum of the speech formats; response-format is a String (mp3, opus, aac, flac, wav, pcm).
  - `org.springframework.ai.openai.*$Voice` (2, proposed): An enum of the voices; a voice is a String (alloy, marin and the others).
  - `org.springframework.ai.openai.OpenAiChatModel$ResponseFormat$Type` (1, proposed): An enum of the answer formats; OpenAiResponseFormat's type is a String (text, json_object, json_schema).
  - `org.springframework.ai.openai.http.okhttp` (2, decided (roadmap/spring_ai.md)): The OkHttp client of OpenAI's Java SDK and its customizer; each OpenAI model's API is an @HttpExchange interface on its HTTP service group, changed with the group's properties or a RestClientHttpServiceGroupConfigurer.
  - `org.springframework.ai.openai.metadata.OpenAi*ResponseMetadata` (3, proposed): Typed metadata of OpenAI's image, transcription and speech answers; the responses carry their metadata as a map.
  - `org.springframework.ai.openai.metadata.OpenAiImageGenerationMetadata` (1, proposed): Typed metadata of a generated image (the revised prompt); ImageGeneration carries its metadata as a map.
  - `org.springframework.ai.openai.responses.OpenAiResponsesException` (1, proposed): The error of a failed answer; a failed response or an error event throws the starter's AI exception with OpenAI's code and message.
- **internal** (3)
  - `org.springframework.ai.openai.responses.OpenAiResponsesMetadata` (1, proposed): The keys of the Responses API's metadata; the mapping writes its own keys.
  - `org.springframework.ai.openai.setup` (2, proposed): The setup of OpenAI's Java SDK client (environment variables, provider, base URL); OpenAiConnection resolves a model's connection, as README "OpenAI connection details" says.
- **integration** (1)
  - `org.springframework.ai.openai.setup.AzureOpenAiCredentials` (1, decided (framework/starters/spring_boot_starter_ai/README.md)): Azure's TokenCredential (Microsoft Entra ID) for Microsoft Foundry; a key or the openAiApiKey bean only.

## spring-ai-rag

### Found types with members missing (17)

- `org.springframework.ai.rag.Query` (Dart `RagQuery`), 2 of 5: `builder`, `mutate`
- `org.springframework.ai.rag.advisor.RetrievalAugmentationAdvisor`, 5 of 6: `DOCUMENT_CONTEXT`, `after`, `before`, `builder`, `getScheduler`
- `org.springframework.ai.rag.generation.augmentation.ContextualQueryAugmenter`, 1 of 2: `builder`
- `org.springframework.ai.rag.generation.augmentation.QueryAugmenter`, 1 of 2: `apply`
- `org.springframework.ai.rag.postretrieval.document.DecisionDocumentFilter`, 3 of 11: `PASSAGE_FIELD`, `QUERY_FIELD`, `builder`
- `org.springframework.ai.rag.postretrieval.document.DecisionDocumentFilter$Policy` (Dart `DocumentFilterPolicy`), 1 of 5: `defaults`
- `org.springframework.ai.rag.postretrieval.document.DecisionDocumentReranker`, 3 of 7: `PASSAGE_FIELD`, `QUERY_FIELD`, `builder`
- `org.springframework.ai.rag.postretrieval.document.DocumentPostProcessor`, 1 of 2: `apply`
- `org.springframework.ai.rag.preretrieval.query.expansion.MultiQueryExpander`, 1 of 2: `builder`
- `org.springframework.ai.rag.preretrieval.query.expansion.QueryExpander`, 1 of 2: `apply`
- `org.springframework.ai.rag.preretrieval.query.transformation.CompressionQueryTransformer`, 1 of 2: `builder`
- `org.springframework.ai.rag.preretrieval.query.transformation.QueryTransformer`, 1 of 2: `apply`
- `org.springframework.ai.rag.preretrieval.query.transformation.RewriteQueryTransformer`, 1 of 2: `builder`
- `org.springframework.ai.rag.preretrieval.query.transformation.TranslationQueryTransformer`, 1 of 2: `builder`
- `org.springframework.ai.rag.retrieval.join.DocumentJoiner`, 1 of 2: `apply`
- `org.springframework.ai.rag.retrieval.search.DocumentRetriever`, 1 of 2: `apply`
- `org.springframework.ai.rag.retrieval.search.VectorStoreDocumentRetriever`, 1 of 3: `builder`

### Left out

- **differs** (10)
  - `org.springframework.ai.rag.*$Builder` (10, proposed): A builder; the Dart class takes named constructor parameters.
- **internal** (1)
  - `org.springframework.ai.rag.util.PromptAssert` (1, proposed): Checks that a template has its placeholders; the modules check their templates themselves.

## spring-ai-retry

## spring-ai-session

### Found types with members missing (12)

- `org.springframework.ai.session.CreateSessionRequest`, 1 of 4: `builder`
- `org.springframework.ai.session.DefaultSessionService`, 1 of 12: `builder`
- `org.springframework.ai.session.EventFilter`, 2 of 14: `builder`, `toBuilder`
- `org.springframework.ai.session.EventQuery`, 1 of 18: `builder`
- `org.springframework.ai.session.InMemorySessionRepository`, 1 of 11: `builder`
- `org.springframework.ai.session.Session`, 1 of 5: `builder`
- `org.springframework.ai.session.SessionEvent`, 1 of 16: `builder`
- `org.springframework.ai.session.compaction.ChatModelSummarizer`, 1 of 4: `builder`
- `org.springframework.ai.session.compaction.CompactionWindow`, 1 of 5: `rule`
- `org.springframework.ai.session.compaction.TokenCountTrigger`, 1 of 3: `builder`
- `org.springframework.ai.session.compaction.WindowCompactionStrategy`, 1 of 4: `builder`
- `org.springframework.ai.session.tool.SessionRecallTools`, 2 of 4: `SESSION_ID_CONTEXT_KEY`, `builder`

### Left out

- **differs** (13)
  - `org.springframework.ai.session.*$Builder` (11, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.session.EventFilter$Window$All` (1, proposed): The window of the whole log; EventWindow.all.
  - `org.springframework.ai.session.compaction.CompactionWindow$Rule` (1, proposed): The kind of a compaction window; CompactionWindow is a sealed class of lastEvents, lastTurns and tokenBudget.
- **internal** (1)
  - `org.springframework.ai.session.support.SessionEventCodec$MessageBody` (1, proposed): The JSON body of a message event inside SessionEventCodec.

## spring-ai-session-advisor

### Found types with members missing (3)

- `org.springframework.ai.session.advisor.SessionAdvisors`, 1 of 2: `builder`
- `org.springframework.ai.session.advisor.SessionMemoryAdvisor`, 4 of 12: `after`, `before`, `builder`, `getScheduler`
- `org.springframework.ai.session.advisor.SessionTurnAdvisor`, 1 of 8: `builder`

### Left out

- **differs** (3)
  - `org.springframework.ai.session.*$Builder` (3, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-session-jdbc

### Found types with members missing (1)

- `org.springframework.ai.session.jdbc.JdbcSessionRepository` (Dart `SupabaseSessionRepository`), 4 of 15: `DEFAULT_INDEXED_ATTRIBUTES`, `MAX_INDEXED_VALUE_LENGTH`, `builder`, `getIndexedAttributes`

### Left out

- **jvm** (1)
  - `org.springframework.ai.session.jdbc.H2JdbcSessionRepositoryDialect` (1, proposed): H2, an embedded Java database; the JDBC repository has PostgreSQL and SQLite dialects (the data starter's databases).
- **differs** (1)
  - `org.springframework.ai.session.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
- **integration** (2)
  - `org.springframework.ai.session.jdbc.MysqlJdbcSessionRepositoryDialect` (1, proposed): MySQL, a database the data starter has no driver for; the JDBC repository has PostgreSQL and SQLite dialects.
  - `org.springframework.ai.session.jdbc.SqlServerJdbcSessionRepositoryDialect` (1, proposed): SQL Server, a database the data starter has no driver for; the JDBC repository has PostgreSQL and SQLite dialects.

## spring-ai-systemone

### Found types with members missing (15)

- `org.springframework.ai.systemone.SystemOneDecisionModel`, 3 of 6: `builder`, `getOptions`, `mutate`
- `org.springframework.ai.systemone.SystemOneDecisionOptions`, 2 of 2: `builder`, `mutate`
- `org.springframework.ai.systemone.api.SystemOneApi`, 3 of 5: `DEFAULT_MODELS_PATH`, `DEFAULT_SYSTEM_ONE_PATH`, `builder`
- `org.springframework.ai.systemone.api.SystemOneClient` (Dart `SystemOneApi`), 2 of 4: `builder`, `defaultModel`
- `org.springframework.ai.systemone.api.question.Choice` (Dart `SystemOneQuestion`), 2 of 5: `builder`, `of`
- `org.springframework.ai.systemone.api.question.Noul` (Dart `SystemOneQuestion`), 2 of 5: `builder`, `of`
- `org.springframework.ai.systemone.api.question.Question` (Dart `SystemOneQuestion`), 1 of 3: `typeName`
- `org.springframework.ai.systemone.api.question.Score` (Dart `SystemOneQuestion`), 4 of 7: `builder`, `levelAt`, `maxLevel`, `of`
- `org.springframework.ai.systemone.api.question.SystemOneRequest`, 2 of 5: `builder`, `withModel`
- `org.springframework.ai.systemone.api.response.ChoiceAnswer`, 2 of 6: `optionsAbove`, `type`
- `org.springframework.ai.systemone.api.response.NoulAnswer` (Dart `SystemOneAnswer`), 2 of 3: `isTrue`, `value`
- `org.springframework.ai.systemone.api.response.ScoreAnswer`, 5 of 9: `labelOf`, `legend`, `maxLevel`, `nearestLabel`, `type`
- `org.springframework.ai.systemone.api.response.SystemOneResponse`, 12 of 15: `answer`, `choice`, `choiceValue`, `choices`, `noul`, `noulValue`, `nouls`, `requestId`, `score`, `scoreValue`, `scores`, `withRequestId`
- `org.springframework.ai.systemone.api.response.UnknownAnswer` (Dart `SystemOneAnswer`), 2 of 3: `raw`, `typeName`
- `org.springframework.ai.systemone.api.response.Usage`, 2 of 4: `inputTokens`, `outputTokens`

### Left out

- **differs** (30)
  - `org.springframework.ai.systemone.*$Builder` (6, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.*Api$Builder` (1, proposed): A builder of a provider's API client; the API is an @HttpExchange interface on its HTTP service group (spring.http.serviceclient.<group>.*), made by the framework.
  - `org.springframework.ai.systemone.api.SystemOneClient$Builder` (1, proposed): A builder of the provider's client; SystemOneApi is an @HttpExchange interface on its HTTP service group.
  - `org.springframework.ai.systemone.api.SystemOneModel` (1, proposed): An enum of System One's model names; a model is a String (spring.ai.systemone.decision.model).
  - `org.springframework.ai.systemone.api.SystemOneResponseErrorHandler` (1, proposed): System One's error handler; the starter's AiResponseErrorHandler makes the AI exceptions.
  - `org.springframework.ai.systemone.api.exception.*` (17, proposed): System One's exception hierarchy; a failed call is the starter's TransientAiException or NonTransientAiException, as with every provider.
  - `org.springframework.ai.systemone.api.question.NoulCriteria` (1, proposed): The criteria of a fields question; SystemOneQuestion holds them as JSON.
  - `org.springframework.ai.systemone.api.*Type` (2, proposed): Enums of the question and answer kinds; SystemOneQuestion and SystemOneAnswer hold the kind as a String.
- **generator** (1)
  - `org.springframework.ai.*RuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.
- **internal** (3)
  - `org.springframework.ai.systemone.api.JsonContent` (1, proposed): A JSON body holder of the client.
  - `org.springframework.ai.systemone.api.SystemOneApiConstants` (1, proposed): Constants of the provider's name and default URL.
  - `org.springframework.ai.systemone.api.SystemOneRetryUtils` (1, proposed): System One's retry template; SystemOneDecisionModel retries with spring.ai.systemone.retry.*.

## spring-ai-template-st

### Found types with members missing (1)

- `org.springframework.ai.template.st.StTemplateRenderer`, 2 of 2: `apply`, `builder`

### Left out

- **differs** (1)
  - `org.springframework.ai.template.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-test

### Gap `org.springframework.ai.test.session.AbstractSessionRepositoryContractTests`, planned in unplanned: The contract tests of a session repository of the application's own. (1)

- `org.springframework.ai.test.session`: `AbstractSessionRepositoryContractTests`

### Gap `org.springframework.ai.test.vectorstore.*`, planned in roadmap/spring_ai.md: The contract tests an application runs on its own vector store (section 7, "contract tests an application runs on its own store"); testing.dart has the chat and embedding model contracts only. (5)

- `org.springframework.ai.test.vectorstore`: `AbstractVectorStoreUpsertTests`, `AbstractVectorStoreUpsertTests.CallCountingEmbeddingModel`, `BaseVectorStoreTests`, `FixedDimensionEmbeddingModel`, `ObservationTestUtil`

### Left out

- **internal** (14)
  - `org.springframework.ai.test` (14, proposed): JUnit bases and fixtures of Spring AI's own provider tests (tool calling, confirmation, chat options); the port's providers are tested on recorded answers.
- **jvm** (1)
  - `org.springframework.ai.utils.AudioPlayer` (1, proposed): Plays audio with javax.sound in tests.

## spring-ai-tool-search-advisor

### Found types with members missing (1)

- `org.springframework.ai.chat.client.advisor.toolsearch.ToolSearchToolCallingAdvisor`, 1 of 7: `builder`

### Left out

- **differs** (1)
  - `org.springframework.ai.chat.client.advisor.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-tool-search-tool

### Found types with members missing (11)

- `org.springframework.ai.tool.toolsearch.ToolIndex`, 1 of 4: `indexTool`
- `org.springframework.ai.tool.toolsearch.ToolReference`, 1 of 4: `builder`
- `org.springframework.ai.tool.toolsearch.ToolSearchResponse`, 1 of 4: `builder`
- `org.springframework.ai.tool.toolsearch.ToolSearchResponse$SearchMetadata` (Dart `SearchMetadata`), 1 of 4: `builder`
- `org.springframework.ai.tool.toolsearch.ToolSearchTool`, 2 of 2: `TOOL_SEARCH_TOOL_SESSION_ID_KEY`, `toolSearchTool`
- `org.springframework.ai.tool.toolsearch.eviction.AlwaysEvictStrategy`, 1 of 3: `INSTANCE`
- `org.springframework.ai.tool.toolsearch.eviction.NeverEvictStrategy`, 1 of 3: `INSTANCE`
- `org.springframework.ai.tool.toolsearch.index.decision.DecisionToolIndex`, 2 of 9: `builder`, `indexTool`
- `org.springframework.ai.tool.toolsearch.index.lucene.LuceneToolIndex`, 2 of 10: `commit`, `indexTool`
- `org.springframework.ai.tool.toolsearch.index.regex.RegexToolIndex`, 5 of 9: `close`, `convertQueryToRegexPattern`, `indexTool`, `isValidPattern`, `totalSize`
- `org.springframework.ai.tool.toolsearch.index.vectorstore.VectorToolIndex`, 2 of 7: `close`, `indexTool`

### Left out

- **differs** (4)
  - `org.springframework.ai.tool.*$Builder` (4, proposed): A builder; the Dart class takes named constructor parameters.

## spring-ai-vector-store

### Found types with members missing (15)

- `org.springframework.ai.vectorstore.EmbeddedDocument`, 1 of 2: `embedding`
- `org.springframework.ai.vectorstore.SearchRequest`, 3 of 9: `SIMILARITY_THRESHOLD_ACCEPT_ALL`, `builder`, `from`
- `org.springframework.ai.vectorstore.SimpleVectorStore`, 5 of 8: `builder`, `createObservationContextBuilder`, `doAdd`, `doSimilaritySearch`, `store`
- `org.springframework.ai.vectorstore.VectorStore`, 2 of 6: `accept`, `getNativeClient`
- `org.springframework.ai.vectorstore.filter.Filter$Expression` (Dart `FilterExpression`), 1 of 3: `type`
- `org.springframework.ai.vectorstore.filter.Filter$ExpressionType` (Dart `FilterOperator`), 1 of 13: `NIN`
- `org.springframework.ai.vectorstore.filter.Filter$Group` (Dart `FilterGroup`), 1 of 1: `content`
- `org.springframework.ai.vectorstore.filter.Filter$Key` (Dart `FilterKey`), 1 of 1: `key`
- `org.springframework.ai.vectorstore.filter.FilterExpressionBuilder`, 1 of 14: `nin`
- `org.springframework.ai.vectorstore.filter.FilterExpressionTextParser`, 1 of 2: `clearCache`
- `org.springframework.ai.vectorstore.filter.converter.AbstractFilterExpressionConverter` (Dart `SqlFilterExpressionConverter`), 20 of 20: `ISO_DATE_FORMATTER`, `ISO_DATE_PATTERN`, `convertExpression`, `convertOperand`, `doAddValueRangeSpitter`, `doEndGroup`, `doEndValueRange`, `doExpression`, `doGroup`, `doKey`, `doNot`, `doSingleValue`, `doStartGroup`, `doStartValueRange`, `doValue`, `emitJsonValue`, `emitLuceneString`, `hasOuterQuotes`, `normalizeDateString`, `removeOuterQuotes`
- `org.springframework.ai.vectorstore.observation.AbstractObservationVectorStore` (Dart `AbstractVectorStore`), 6 of 14: `checkDimensions`, `createObservationContextBuilder`, `doAdd`, `doSimilaritySearch`, `supportsQueryEmbeddingSearch`, `supportsUpsert`
- `org.springframework.ai.vectorstore.observation.DefaultVectorStoreObservationConvention`, 12 of 17: `collectionName`, `dbOperationName`, `dbSystem`, `dimensions`, `fieldName`, `metadataFilter`, `namespace`, `queryContent`, `similarityMetric`, `similarityThreshold`, `springAiKind`, `topK`
- `org.springframework.ai.vectorstore.observation.VectorStoreObservationContext`, 1 of 17: `builder`
- `org.springframework.ai.vectorstore.observation.VectorStoreObservationConvention`, 1 of 1: `supportsContext`

### Left out

- **differs** (10)
  - `org.springframework.ai.vectorstore.*VectorStoreBuilder` (2, proposed): A builder of a vector store; the store takes its embedding model, batching strategy and observations as named constructor parameters (AbstractVectorStore).
  - `org.springframework.ai.vectorstore.*$Builder` (3, proposed): A builder; the Dart class takes named constructor parameters.
  - `org.springframework.ai.vectorstore.filter.FilterExpressionBuilder$Op` (1, proposed): The builder's wrapper of an expression; the builder's methods return FilterExpression, combined with and, or and not.
  - `org.springframework.ai.vectorstore.filter.FilterExpressionConverter` (1, proposed): The interface of a store's filter converter; SqlFilterExpressionConverter writes parameterized SQL, and a store of the application reads the FilterExpression tree.
  - `org.springframework.ai.vectorstore.filter.FilterExpressionTextParser$FilterExpressionParseException` (1, proposed): The parser's error; FilterExpressionTextParser throws a FormatException at the first error.
  - `org.springframework.ai.vectorstore.filter.converter.PrintFilterExpressionConverter` (1, proposed): Prints an expression for debugging; a FilterExpression has its toString.
  - `org.springframework.ai.vectorstore.observation.VectorStoreObservationDocumentation` (1, proposed): The observation's documentation enum; its name is DefaultVectorStoreObservationConvention's, its keys VectorStoreLowCardinalityKeyNames and VectorStoreHighCardinalityKeyNames.
- **internal** (33)
  - `org.springframework.ai.vectorstore.SimpleVectorStore$EmbeddingMath` (1, proposed): The similarity helpers of SimpleVectorStore.
  - `org.springframework.ai.vectorstore.filter.FilterExpressionTextParser$*` (2, proposed): The ANTLR visitor and error listener of the parser; FilterExpressionTextParser has its own parser.
  - `org.springframework.ai.vectorstore.filter.FilterHelper` (1, proposed): Helpers that rewrite expressions (negation) for the stores' converters.
  - `org.springframework.ai.vectorstore.filter.antlr4` (29, proposed): The ANTLR parser of the filter text grammar; FilterExpressionTextParser has its own parser of the same grammar.
- **integration** (3)
  - `org.springframework.ai.vectorstore.SpringAIVectorStoreTypes` (1, proposed): The names of the external vector stores for spring.ai.vectorstore.type; the AI starter has SimpleVectorStore only.
  - `org.springframework.ai.vectorstore.filter.converter.PineconeFilterExpressionConverter` (1, proposed): Pinecone's filter format, an external vector store.
  - `org.springframework.ai.vectorstore.properties` (1, proposed): The common properties of the external vector stores (initialize-schema); the AI starter has SimpleVectorStore only.

## spring-ai-vector-store-advisor

### Gap `org.springframework.ai.chat.client.advisor.vectorstore.VectorStoreChatMemoryAdvisor*`, planned in roadmap/spring_ai.md: VectorStoreChatMemoryAdvisor, a conversation's earlier messages retrieved from a vector store; listed with the built-in advisors (section 3). (2)

- `org.springframework.ai.chat.client.advisor.vectorstore`: `VectorStoreChatMemoryAdvisor`, `VectorStoreChatMemoryAdvisor.Builder`

### Found types with members missing (1)

- `org.springframework.ai.chat.client.advisor.vectorstore.QuestionAnswerAdvisor`, 7 of 8: `FILTER_EXPRESSION`, `RETRIEVED_DOCUMENTS`, `after`, `before`, `builder`, `doGetFilterExpression`, `getScheduler`

### Left out

- **differs** (1)
  - `org.springframework.ai.chat.client.advisor.*$Builder` (1, proposed): A builder; the Dart class takes named constructor parameters.
