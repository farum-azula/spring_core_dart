/// The beans the AI starter adds to an application, as modules: the
/// starter's own (the `ChatClientBuilder`, the tools of `@Tool` methods),
/// one per provider and kind of model, each in the build only when its
/// `spring.ai.model.*` key names it (`spring.ai.model.chat: anthropic`,
/// `spring.ai.model.embedding: openai`), and the features a property
/// switches on (sessions, tool search, the MCP server and client, the
/// logging observation handlers, a tokenizer's data). A module left out
/// is no code at all in the application.
///
/// The generator finds this library in every dependency that has one and
/// registers its modules (they are marked `@AutoConfigurationModule()`),
/// so listing the starter in `pubspec.yaml` is enough; Spring Boot finds
/// its auto-configurations through `AutoConfiguration.imports` the same
/// way. Applications do not import it; a test that builds a context by
/// hand may name the modules.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_actions.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_agent.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_catalog_documents.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_catalog_schema.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_component_schema.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_function.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_function_methods.dart';
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_properties.dart';
import 'package:spring_boot_starter_ai/src/a2ui_protocol/a2ui_protocol.dart';
import 'package:spring_boot_starter_ai/src/a2ui_remote/a2ui_remote.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/autoconfigure.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client.dart'
    show ChatClientBuilder;
import 'package:spring_boot_starter_ai/src/chat_client_completion_logging/chat_client_completion_logging.dart';
import 'package:spring_boot_starter_ai/src/chat_client_prompt_logging/chat_client_prompt_logging.dart';
import 'package:spring_boot_starter_ai/src/chat_completion_logging/chat_completion_logging.dart';
import 'package:spring_boot_starter_ai/src/chat_prompt_logging/chat_prompt_logging.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek.dart';
import 'package:spring_boot_starter_ai/src/error_logging/error_logging.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_embedding.dart';
import 'package:spring_boot_starter_ai/src/google_genai_image/google_genai_image.dart';
import 'package:spring_boot_starter_ai/src/google_genai_transcription/google_genai_transcription.dart';
import 'package:spring_boot_starter_ai/src/google_genai_tts/google_genai_tts.dart';
import 'package:spring_boot_starter_ai/src/mcp/annotation/mcp_annotation_post_processor.dart';
import 'package:spring_boot_starter_ai/src/mcp_client_autoconfigure/mcp_client_autoconfigure.dart';
import 'package:spring_boot_starter_ai/src/mcp_server_autoconfigure/mcp_server_autoconfigure.dart';
import 'package:spring_boot_starter_ai/src/mcp_server_browser/mcp_server_in_browser.dart';
import 'package:spring_boot_starter_ai/src/mcp_server_stdio/mcp_server_stdio.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_ocr/mistral_ai_ocr.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama.dart';
import 'package:spring_boot_starter_ai/src/ollama_decision/ollama_decision.dart';
import 'package:spring_boot_starter_ai/src/ollama_embedding/ollama_embedding.dart';
import 'package:spring_boot_starter_ai/src/openai/openai.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription.dart';
import 'package:spring_boot_starter_ai/src/openai_completions/openai_completions.dart';
import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision.dart';
import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation.dart';
import 'package:spring_boot_starter_ai/src/openai_responses/openai_responses.dart';
import 'package:spring_boot_starter_ai/src/session/session_service.dart'
    show SessionService;
import 'package:spring_boot_starter_ai/src/session_autoconfigure/session_autoconfigure.dart';
import 'package:spring_boot_starter_ai/src/session_jdbc/session_jdbc.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_embedding.dart';
import 'package:spring_boot_starter_ai/src/systemone_decision/systemone_decision.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/bert_base_uncased/bert_base_uncased.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/cl100k/cl100k.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/o200k/o200k.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_methods.dart';
import 'package:spring_boot_starter_ai/src/toolsearch_autoconfigure/toolsearch_autoconfigure.dart';
import 'package:spring_boot_starter_ai/src/toolsearch_decision/toolsearch_decision.dart';
import 'package:spring_boot_starter_ai/src/toolsearch_lucene/toolsearch_lucene.dart';
import 'package:spring_boot_starter_ai/src/vectorstore_response_logging/vectorstore_response_logging.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show AllowedAddressesContributor, HttpTransport;

// What the Flutter AI starter's A2UI module shares with this starter's:
// the beans of the spring.ai.a2ui.* properties, and the functions of the
// beans' @A2uiFunctionMapping methods.
export 'package:spring_boot_starter_ai/src/a2ui/a2ui.dart' show a2uiBeans;
export 'package:spring_boot_starter_ai/src/a2ui/a2ui_function_methods.dart'
    show a2uiFunctionMethods;
// The auto-configurations this starter builds on (the RestClient
// starter's, and through it logging and spring_boot_dart's), so a test of
// an application that lists only this starter can name them.
export 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';

const _source = 'package:spring_boot_starter_ai/spring_auto_configuration.dart';

/// The starter's module of every build: the `ChatClientBuilderConfigurer`,
/// the `ChatClientBuilder` (a new one per injection, on the main
/// `ChatModel`), and `toolMethodPostProcessor`, which makes the tools of
/// every bean with `@Tool` methods.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
)
final BeanModule springBootStarterAiAutoConfiguration = BeanModule(
  'springBootStarterAiAutoConfiguration',
  [
    BeanDefinition<ToolMethodPostProcessor>(
      name: 'toolMethodPostProcessor',
      types: const [
        ToolMethodPostProcessor,
        BeanPostProcessor,
        BeanFactoryAware,
      ],
      source: _source,
      create: (r) => ToolMethodPostProcessor(),
    ),
  ],
  imports: [aiBeans],
);

/// Anthropic's module: the `AnthropicApi` client of the group `anthropic`
/// and the `anthropicChatModel` bean. In the build only when
/// `spring.ai.model.chat` names `anthropic` (one value, or one item of a
/// list); otherwise none of its code is in the application.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.chat',
    'anthropic',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiAnthropicAutoConfiguration = BeanModule(
  'springBootStarterAiAnthropicAutoConfiguration',
  const [],
  imports: [anthropicBeans],
);

/// OpenAI's module: the `OpenAiApi` client of the group `openai` (OpenAI's
/// API or a compatible server's). In the build only when
/// `spring.ai.model.chat` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: _openAi,
)
final BeanModule springBootStarterAiOpenAiAutoConfiguration = BeanModule(
  'springBootStarterAiOpenAiAutoConfiguration',
  const [],
  imports: [openAiBeans],
);

/// The chat model on OpenAI's Chat Completions, `openAiChatModel`. In the
/// build with OpenAI's module unless `spring.ai.openai.chat.api` is
/// `responses`.
@AutoConfigurationModule(
  after: ['springBootStarterAiOpenAiAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.openai.chat.api',
    'chat-completions',
    whenMissing: BuildInclusion.always,
    parents: [_openAi],
  ),
)
final BeanModule springBootStarterAiOpenAiCompletionsAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiCompletionsAutoConfiguration',
      const [],
      imports: [openAiCompletionsBeans],
    );

/// The chat model on OpenAI's Responses API, `openAiResponsesChatModel`.
/// In the build with OpenAI's module only when `spring.ai.openai.chat.api`
/// is `responses`.
@AutoConfigurationModule(
  after: ['springBootStarterAiOpenAiAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.openai.chat.api',
    'responses',
    whenMissing: BuildInclusion.never,
    parents: [_openAi],
  ),
)
final BeanModule springBootStarterAiOpenAiResponsesAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiResponsesAutoConfiguration',
      const [],
      imports: [openAiResponsesBeans],
    );

/// The `Tokenizer` and `TokenCountEstimator` beans of OpenAI's
/// `cl100k_base` encoding (Spring AI's default). In the build only when
/// `spring.ai.tokenizer.encoding` is `cl100k_base`: the encoding's data
/// (about 1 MB) is in no other build.
@AutoConfigurationModule(
  build: AutoConfigurationBuild.named(
    'spring.ai.tokenizer.encoding',
    'cl100k_base',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiCl100kTokenizerAutoConfiguration =
    BeanModule(
      'springBootStarterAiCl100kTokenizerAutoConfiguration',
      const [],
      imports: [cl100kTokenizerBeans],
    );

/// The `Tokenizer` and `TokenCountEstimator` beans of OpenAI's
/// `o200k_base` encoding. In the build only when
/// `spring.ai.tokenizer.encoding` is `o200k_base`: the encoding's data
/// (about 2 MB) is in no other build.
@AutoConfigurationModule(
  build: AutoConfigurationBuild.named(
    'spring.ai.tokenizer.encoding',
    'o200k_base',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiO200kTokenizerAutoConfiguration =
    BeanModule(
      'springBootStarterAiO200kTokenizerAutoConfiguration',
      const [],
      imports: [o200kTokenizerBeans],
    );

/// The `Tokenizer` and `TokenCountEstimator` beans of BERT's uncased
/// WordPiece encoding, which gte-small (the Supabase Edge Runtime's
/// embedding model) reads. In the build only when
/// `spring.ai.tokenizer.encoding` is `bert_base_uncased`: the encoding's
/// data (about 340 KB) is in no other build, unless the Supabase
/// embedding model counts with it.
@AutoConfigurationModule(
  build: AutoConfigurationBuild.named(
    'spring.ai.tokenizer.encoding',
    'bert_base_uncased',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiBertBaseUncasedTokenizerAutoConfiguration =
    BeanModule(
      'springBootStarterAiBertBaseUncasedTokenizerAutoConfiguration',
      const [],
      imports: [bertBaseUncasedTokenizerBeans],
    );

/// The `SessionService` bean on the application's `SessionRepository`. In
/// the build only when `spring.ai.session.enabled` is `true`.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: _sessions,
)
final BeanModule springBootStarterAiSessionAutoConfiguration = BeanModule(
  'springBootStarterAiSessionAutoConfiguration',
  const [],
  imports: [sessionBeans],
);

/// The `jdbcSessionRepository` bean: the sessions on the application's
/// single `DataSource` (PostgreSQL or SQLite, from the Data starter), its
/// tables created by `jdbcSessionRepositorySchemaInitializer`. In the
/// build only when `spring.ai.session.enabled` and
/// `spring.ai.session.repository.jdbc.enabled` are `true`; registered
/// before the sessions' module, whose `SessionService` it serves.
@AutoConfigurationModule(
  after: [
    'springBootStarterAiAutoConfiguration',
    'springBootStarterDataAutoConfiguration',
  ],
  before: ['springBootStarterAiSessionAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.session.repository.jdbc.enabled',
    whenMissing: BuildInclusion.never,
    parents: [_sessions],
  ),
)
final BeanModule springBootStarterAiSessionJdbcAutoConfiguration = BeanModule(
  'springBootStarterAiSessionJdbcAutoConfiguration',
  const [],
  imports: [sessionJdbcBeans],
);

const _sessions = AutoConfigurationBuild(
  'spring.ai.session.enabled',
  whenMissing: BuildInclusion.never,
);

/// The clients' tool loop with tool search (`ToolSearchToolCallingAdvisor`
/// on a `ToolIndex`). In the build only when
/// `spring.ai.chat.client.tool-search-advisor.enabled` is `true`.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: _toolSearch,
)
final BeanModule springBootStarterAiToolSearchAutoConfiguration = BeanModule(
  'springBootStarterAiToolSearchAutoConfiguration',
  const [],
  imports: [toolSearchBeans],
);

const _toolSearch = AutoConfigurationBuild(
  'spring.ai.chat.client.tool-search-advisor.enabled',
  whenMissing: BuildInclusion.never,
);

/// Tool search's `LuceneToolIndex`. In the build with tool search only
/// when `spring.ai.chat.client.tool-search-advisor.tool-index-type` is
/// `lucene`; registered before tool search's module, whose advisor it
/// serves.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  before: ['springBootStarterAiToolSearchAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.chat.client.tool-search-advisor.tool-index-type',
    'lucene',
    whenMissing: BuildInclusion.never,
    parents: [_toolSearch],
  ),
)
final BeanModule springBootStarterAiToolSearchLuceneAutoConfiguration =
    BeanModule(
      'springBootStarterAiToolSearchLuceneAutoConfiguration',
      const [],
      imports: [toolSearchLuceneBeans],
    );

/// Tool search's `DecisionToolIndex` on the application's `DecisionModel`.
/// In the build with tool search only when
/// `spring.ai.chat.client.tool-search-advisor.tool-index-type` is
/// `decision`: no other build sends the tools and the requests to a
/// decision model. Registered before tool search's module, whose advisor
/// it serves.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  before: ['springBootStarterAiToolSearchAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.chat.client.tool-search-advisor.tool-index-type',
    'decision',
    whenMissing: BuildInclusion.never,
    parents: [_toolSearch],
  ),
)
final BeanModule springBootStarterAiToolSearchDecisionAutoConfiguration =
    BeanModule(
      'springBootStarterAiToolSearchDecisionAutoConfiguration',
      const [],
      imports: [toolSearchDecisionBeans],
    );

/// The `chatModelPromptContentObservationHandler`, which logs the prompts
/// of the chat model calls. In the build only when
/// `spring.ai.chat.observations.log-prompt` is `true`: no other build has
/// the code that logs what users wrote.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.chat.observations.log-prompt',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiChatPromptLoggingAutoConfiguration =
    BeanModule(
      'springBootStarterAiChatPromptLoggingAutoConfiguration',
      const [],
      imports: [chatPromptLoggingBeans],
    );

/// The `chatModelCompletionObservationHandler`, which logs the answers of
/// the chat model calls. In the build only when
/// `spring.ai.chat.observations.log-completion` is `true`: no other build
/// has the code that logs what the models answered.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.chat.observations.log-completion',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiChatCompletionLoggingAutoConfiguration =
    BeanModule(
      'springBootStarterAiChatCompletionLoggingAutoConfiguration',
      const [],
      imports: [chatCompletionLoggingBeans],
    );

/// The `errorLoggingObservationHandler`, which logs the failures of the AI
/// observations at the error level. In the build only when
/// `spring.ai.chat.observations.include-error-logging` is `true`.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.chat.observations.include-error-logging',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiErrorLoggingAutoConfiguration = BeanModule(
  'springBootStarterAiErrorLoggingAutoConfiguration',
  const [],
  imports: [errorLoggingBeans],
);

/// The `chatClientPromptContentObservationHandler`, which logs the prompts
/// of the `ChatClient` calls. In the build only when
/// `spring.ai.chat.client.observations.log-prompt` is `true`: no other
/// build has the code that logs what users wrote.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.chat.client.observations.log-prompt',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiChatClientPromptLoggingAutoConfiguration =
    BeanModule(
      'springBootStarterAiChatClientPromptLoggingAutoConfiguration',
      const [],
      imports: [chatClientPromptLoggingBeans],
    );

/// The `chatClientCompletionObservationHandler`, which logs the answers of
/// the `ChatClient` calls. In the build only when
/// `spring.ai.chat.client.observations.log-completion` is `true`: no other
/// build has the code that logs what the models answered.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.chat.client.observations.log-completion',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule
springBootStarterAiChatClientCompletionLoggingAutoConfiguration = BeanModule(
  'springBootStarterAiChatClientCompletionLoggingAutoConfiguration',
  const [],
  imports: [chatClientCompletionLoggingBeans],
);

/// The `vectorStoreQueryResponseObservationHandler`, which logs the
/// documents the vector store searches found. In the build only when
/// `spring.ai.vectorstore.observations.log-query-response` is `true`: no
/// other build has the code that logs them.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.vectorstore.observations.log-query-response',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule
springBootStarterAiVectorStoreResponseLoggingAutoConfiguration = BeanModule(
  'springBootStarterAiVectorStoreResponseLoggingAutoConfiguration',
  const [],
  imports: [vectorStoreResponseLoggingBeans],
);

const _openAi = AutoConfigurationBuild.named(
  'spring.ai.model.chat',
  'openai',
  whenMissing: BuildInclusion.never,
);

/// OpenAI's embedding module: the `OpenAiEmbeddingApi` client of the
/// group `openai-embedding` and the `openAiEmbeddingModel` bean. In the
/// build only when `spring.ai.model.embedding` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.embedding',
    'openai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOpenAiEmbeddingAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiEmbeddingAutoConfiguration',
      const [],
      imports: [openAiEmbeddingBeans],
    );

/// Google GenAI's chat module: the `GoogleGenAiApi` client of the group
/// `google-genai` and the `googleGenAiChatModel` bean, on the Interactions
/// API. In the build only when `spring.ai.model.chat` names
/// `google-genai`; otherwise none of its code is in the application.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.chat',
    'google-genai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiGoogleGenAiAutoConfiguration = BeanModule(
  'springBootStarterAiGoogleGenAiAutoConfiguration',
  const [],
  imports: [googleGenAiBeans],
);

/// Google GenAI's embedding module: the `GoogleGenAiEmbeddingApi` client
/// of the group `google-genai-embedding` and the
/// `googleGenAiTextEmbedding` bean. In the build only when
/// `spring.ai.model.embedding.text` names `google-genai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.embedding.text',
    'google-genai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiGoogleGenAiEmbeddingAutoConfiguration =
    BeanModule(
      'springBootStarterAiGoogleGenAiEmbeddingAutoConfiguration',
      const [],
      imports: [googleGenAiEmbeddingBeans],
    );

/// Google GenAI's image module: the `GoogleGenAiImageApi` client of the
/// group `google-genai-image` and the `googleGenAiImageModel` bean, on
/// `generateContent`. In the build only when `spring.ai.model.image`
/// names `google-genai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.image',
    'google-genai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiGoogleGenAiImageAutoConfiguration =
    BeanModule(
      'springBootStarterAiGoogleGenAiImageAutoConfiguration',
      const [],
      imports: [googleGenAiImageBeans],
    );

/// Google GenAI's transcription module: the `GoogleGenAiTranscriptionApi`
/// client of the group `google-genai-transcription` and the
/// `googleGenAiTranscriptionModel` bean, on `generateContent`. In the
/// build only when `spring.ai.model.audio.transcription` names
/// `google-genai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.audio.transcription',
    'google-genai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiGoogleGenAiTranscriptionAutoConfiguration =
    BeanModule(
      'springBootStarterAiGoogleGenAiTranscriptionAutoConfiguration',
      const [],
      imports: [googleGenAiTranscriptionBeans],
    );

/// Google GenAI's speech module (Gemini-TTS): the
/// `GoogleGenAiTextToSpeechApi` client of the group `google-genai-tts` and
/// the `googleGenAiTextToSpeechModel` bean, on `generateContent`. In the
/// build only when `spring.ai.model.audio.speech` names `google-genai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.audio.speech',
    'google-genai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration =
    BeanModule(
      'springBootStarterAiGoogleGenAiTextToSpeechAutoConfiguration',
      const [],
      imports: [googleGenAiTextToSpeechBeans],
    );

/// Ollama's chat module: the `OllamaApi` client of the group `ollama` and
/// the `ollamaChatModel` bean. In the build only when
/// `spring.ai.model.chat` names `ollama`; otherwise none of its code is in
/// the application.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.chat',
    'ollama',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOllamaAutoConfiguration = BeanModule(
  'springBootStarterAiOllamaAutoConfiguration',
  const [],
  imports: [ollamaBeans],
);

/// Ollama's embedding module: the `OllamaEmbeddingApi` client of the group
/// `ollama-embedding` and the `ollamaEmbeddingModel` bean. In the build
/// only when `spring.ai.model.embedding` names `ollama`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.embedding',
    'ollama',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOllamaEmbeddingAutoConfiguration =
    BeanModule(
      'springBootStarterAiOllamaEmbeddingAutoConfiguration',
      const [],
      imports: [ollamaEmbeddingBeans],
    );

/// The Supabase Edge Runtime's embedding module: the
/// `supabaseEmbeddingModel` bean, gte-small run by `Supabase.ai`. In the
/// build only when `spring.ai.model.embedding` names `supabase`; the bean
/// runs only on Supabase (`@RequiresCloudPlatform`), so the build of a
/// function for another platform stops, naming the property.
@AutoConfigurationModule(
  build: AutoConfigurationBuild.named(
    'spring.ai.model.embedding',
    'supabase',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiSupabaseEmbeddingAutoConfiguration =
    BeanModule(
      'springBootStarterAiSupabaseEmbeddingAutoConfiguration',
      const [],
      imports: [supabaseEmbeddingBeans],
    );

/// Mistral AI's chat module: the `MistralAiApi` client of the group
/// `mistral-ai` and the `mistralAiChatModel` bean. In the build only when
/// `spring.ai.model.chat` names `mistral`; otherwise none of its code is
/// in the application.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.chat',
    'mistral',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiMistralAiAutoConfiguration = BeanModule(
  'springBootStarterAiMistralAiAutoConfiguration',
  const [],
  imports: [mistralAiBeans],
);

/// Mistral AI's embedding module: the `MistralAiEmbeddingApi` client of
/// the group `mistral-ai-embedding` and the `mistralAiEmbeddingModel`
/// bean. In the build only when `spring.ai.model.embedding` names
/// `mistral`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.embedding',
    'mistral',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiMistralAiEmbeddingAutoConfiguration =
    BeanModule(
      'springBootStarterAiMistralAiEmbeddingAutoConfiguration',
      const [],
      imports: [mistralAiEmbeddingBeans],
    );

/// DeepSeek's module: the `DeepSeekApi` client of the group `deepseek` and
/// the `deepSeekChatModel` bean. In the build only when
/// `spring.ai.model.chat` names `deepseek`; otherwise none of its code is
/// in the application. DeepSeek has no embedding model.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.chat',
    'deepseek',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiDeepSeekAutoConfiguration = BeanModule(
  'springBootStarterAiDeepSeekAutoConfiguration',
  const [],
  imports: [deepSeekBeans],
);

/// OpenAI's image module: the `OpenAiImageApi` client of the group
/// `openai-image` and the `openAiImageModel` bean. In the build only when
/// `spring.ai.model.image` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.image',
    'openai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOpenAiImageAutoConfiguration = BeanModule(
  'springBootStarterAiOpenAiImageAutoConfiguration',
  const [],
  imports: [openAiImageBeans],
);

/// OpenAI's transcription module: the `OpenAiAudioTranscriptionApi`
/// client of the group `openai-audio-transcription` and the
/// `openAiSdkAudioTranscriptionModel` bean. In the build only when
/// `spring.ai.model.audio.transcription` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.audio.transcription',
    'openai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiAudioTranscriptionAutoConfiguration',
      const [],
      imports: [openAiAudioTranscriptionBeans],
    );

/// OpenAI's speech module: the `OpenAiAudioSpeechApi` client of the
/// group `openai-audio-speech` and the `openAiSdkAudioSpeechModel` bean. In
/// the build only when `spring.ai.model.audio.speech` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.audio.speech',
    'openai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOpenAiAudioSpeechAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiAudioSpeechAutoConfiguration',
      const [],
      imports: [openAiAudioSpeechBeans],
    );

/// OpenAI's moderation module: the `OpenAiModerationApi` client of the
/// group `openai-moderation` and the `openAiSdkModerationModel` bean. In the
/// build only when `spring.ai.model.moderation` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.moderation',
    'openai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOpenAiModerationAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiModerationAutoConfiguration',
      const [],
      imports: [openAiModerationBeans],
    );

/// Mistral AI's moderation module: the `MistralAiModerationApi` client
/// of the group `mistral-ai-moderation` and the
/// `mistralAiModerationModel` bean. In the build only when
/// `spring.ai.model.moderation` names `mistral`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.moderation',
    'mistral',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiMistralAiModerationAutoConfiguration =
    BeanModule(
      'springBootStarterAiMistralAiModerationAutoConfiguration',
      const [],
      imports: [mistralAiModerationBeans],
    );

/// Mistral AI's OCR module: the `MistralOcrApi` client of the group
/// `mistral-ai-ocr` (the bean `mistralOcrApi`) and the
/// `spring.ai.mistralai.ocr.*` properties. In the build only when
/// `spring.ai.model.ocr` names `mistral`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.ocr',
    'mistral',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiMistralAiOcrAutoConfiguration = BeanModule(
  'springBootStarterAiMistralAiOcrAutoConfiguration',
  const [],
  imports: [mistralAiOcrBeans],
);

/// OpenAI's decision module: the `OpenAiDecisionApi` client of the group
/// `openai-decision` and the `openAiDecisionModel` bean. In the build
/// only when `spring.ai.model.decision` names `openai`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.decision',
    'openai',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOpenAiDecisionAutoConfiguration =
    BeanModule(
      'springBootStarterAiOpenAiDecisionAutoConfiguration',
      const [],
      imports: [openAiDecisionBeans],
    );

/// Ollama's decision module: the `OllamaDecisionApi` client of the group
/// `ollama-decision` and the `ollamaDecisionModel` bean, on the System One
/// protocol. In the build only when `spring.ai.model.decision` names
/// `ollama`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.decision',
    'ollama',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiOllamaDecisionAutoConfiguration =
    BeanModule(
      'springBootStarterAiOllamaDecisionAutoConfiguration',
      const [],
      imports: [ollamaDecisionBeans],
    );

/// The MCP server's module: the `mcpServer` bean of
/// `spring.ai.mcp.server.*`, its HTTP transport (a `HandlerMapping` the
/// web starter serves) and `mcpAnnotationPostProcessor`, which makes the
/// `@McpTool`, `@McpResource`, `@McpPrompt` and `@McpComplete` methods of
/// every bean the server's features (unless
/// `spring.ai.mcp.server.annotation-scanner.enabled` is `false`). In the
/// build only when `spring.ai.mcp.server.enabled` is `true`, and only
/// where a server can run ([ModulePlatform.native]): a browser listens on
/// no port and has no stdin, so a browser build has none of it (and its
/// start fails if the property is `true`, see
/// [springBootStarterAiMcpServerBrowserAutoConfiguration]).
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: _mcpServer,
  platform: ModulePlatform.native,
)
final BeanModule springBootStarterAiMcpServerAutoConfiguration = BeanModule(
  'springBootStarterAiMcpServerAutoConfiguration',
  [
    BeanDefinition<McpAnnotationPostProcessor>(
      name: 'mcpAnnotationPostProcessor',
      types: const [
        McpAnnotationPostProcessor,
        BeanPostProcessor,
        BeanFactoryAware,
      ],
      source: _source,
      conditions: const [
        ConditionalOnProperty(
          'spring.ai.mcp.server.annotation-scanner.enabled',
          havingValue: 'true',
          matchIfMissing: true,
        ),
      ],
      create: (r) => McpAnnotationPostProcessor(),
    ),
  ],
  imports: [mcpServerAutoconfigureBeans],
);

/// System One's decision module: the `SystemOneApi` client of the group
/// `systemone` and the `systemOneDecisionModel` bean, on TypeSafe or
/// another server of the protocol. In the build only when
/// `spring.ai.model.decision` names `systemone`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.ai.model.decision',
    'systemone',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiSystemOneDecisionAutoConfiguration =
    BeanModule(
      'springBootStarterAiSystemOneDecisionAutoConfiguration',
      const [],
      imports: [systemOneDecisionBeans],
    );

const _mcpServer = AutoConfigurationBuild(
  'spring.ai.mcp.server.enabled',
  whenMissing: BuildInclusion.never,
);

/// The MCP server on the process's stdin and stdout. In the build with
/// the MCP server's module only when `spring.ai.mcp.server.stdio` is
/// `true`, where a process has them ([ModulePlatform.native]).
@AutoConfigurationModule(
  after: ['springBootStarterAiMcpServerAutoConfiguration'],
  platform: ModulePlatform.native,
  build: AutoConfigurationBuild(
    'spring.ai.mcp.server.stdio',
    whenMissing: BuildInclusion.never,
    parents: [_mcpServer],
  ),
)
final BeanModule springBootStarterAiMcpServerStdioAutoConfiguration =
    BeanModule(
      'springBootStarterAiMcpServerStdioAutoConfiguration',
      const [],
      imports: [mcpServerStdioBeans],
    );

/// A browser build with `spring.ai.mcp.server.enabled: true`: its start
/// fails, naming the property. A browser page listens on no port and has
/// no stdin, so the MCP server's modules are not in a browser's build
/// ([ModulePlatform.native]); without this the property would do nothing
/// there, silently. Only in a browser's build, and only with the
/// property `true`.
@AutoConfigurationModule(platform: ModulePlatform.web, build: _mcpServer)
final BeanModule springBootStarterAiMcpServerBrowserAutoConfiguration =
    BeanModule('springBootStarterAiMcpServerBrowserAutoConfiguration', [
      BeanDefinition<McpServerInBrowser>(
        name: 'mcpServerInBrowser',
        source: _source,
        create: (r) => throw UnsupportedError(McpServerInBrowser.message),
      ),
    ]);

/// The MCP client's module: the `mcpClients` of
/// `spring.ai.mcp.client.streamable-http.connections` and
/// `stdio.connections`, and `mcpToolCallbacks`, the servers' tools as
/// tools of the chat models. In the build only when
/// `spring.ai.mcp.client.enabled` is `true`.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.mcp.client.enabled',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiMcpClientAutoConfiguration = BeanModule(
  'springBootStarterAiMcpClientAutoConfiguration',
  const [],
  imports: [mcpClientAutoconfigureBeans],
);

/// A2UI's module: `a2uiCatalogSchema`, the catalog of the application's
/// `A2uiComponentSchema`, `A2uiActionHandler` and `A2uiFunction` beans and
/// its beans' `@A2uiFunctionMapping` methods (unless the application has
/// an `A2uiCatalogSchema` bean), `a2uiCatalogDocuments`, the catalogs of
/// `spring.ai.a2ui.catalogs` read at start, and `a2uiAgent`, the agent a
/// controller of the application streams the replies of (made at its
/// first use, unless the application has an `A2uiAgent` bean). In the
/// build only when `spring.ai.a2ui.enabled` is `true`; the Flutter AI
/// starter's apps have their catalog without it.
@AutoConfigurationModule(
  after: ['springBootStarterAiAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.a2ui.enabled',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiA2uiAutoConfiguration = BeanModule(
  'springBootStarterAiA2uiAutoConfiguration',
  [
    BeanDefinition<A2uiCatalogSchema>(
      name: 'a2uiCatalogSchema',
      source: _source,
      conditions: const [
        ConditionGroup('$_source.a2uiCatalogSchema', [
          ConditionalOnMissingBean(A2uiCatalogSchema),
        ]),
      ],
      create: (r) => A2uiCatalogSchema(
        r.optionalDependencyList<A2uiComponentSchema<Object>>() ?? const [],
        r.dependency<ObjectMapper>(),
        handlers:
            r.optionalDependencyList<A2uiActionHandler<Object>>() ?? const [],
        functions: [
          ...?r.optionalDependencyList<A2uiFunction<Object, Object?>>(),
          ...a2uiFunctionMethods(r),
        ],
        validator: r.optionalDependency<BeanValidator>(),
        id: r.dependency<A2uiProperties>().catalogIdOf(
          r.dependency<Environment>().getProperty('spring.application.name'),
        ),
        allowedMediaOrigins: r.dependency<A2uiMediaProperties>().allowedOrigins,
        allowedLinkOrigins: r.dependency<A2uiLinkProperties>().allowedOrigins,
      ),
    ),
    BeanDefinition<A2uiCatalogDocuments>(
      name: 'a2uiCatalogDocuments',
      types: const [A2uiCatalogDocuments, InitializingBean],
      source: _source,
      create: (r) {
        final remote = r.dependency<A2uiRemoteCatalogProperties>();
        return A2uiCatalogDocuments(
          r.dependency<A2uiProperties>().catalogs,
          transport: r.optionalDependency<HttpTransport>(),
          allowedOrigins: remote.allowedOrigins,
          maxBytes: remote.maxSize.toBytes(),
        );
      },
    ),
    BeanDefinition<AllowedAddressesContributor>(
      name: 'a2uiCatalogAddresses',
      source: _source,
      create: (r) => AllowedAddressesContributor.of(
        r.dependency<A2uiRemoteCatalogProperties>().allowedOrigins,
      ),
    ),
    BeanDefinition<A2uiAgent>(
      name: 'a2uiAgent',
      source: _source,
      lazy: true,
      conditions: const [
        ConditionGroup('$_source.a2uiAgent', [
          ConditionalOnMissingBean(A2uiAgent),
        ]),
      ],
      create: (r) {
        final a2ui = r.dependency<A2uiProperties>();
        final clients = r.dependency<A2uiClientCatalogProperties>();
        final memory = r.dependency<A2uiMemoryProperties>();
        return A2uiAgent(
          r.dependency<ChatClientBuilder>().build(),
          r.dependency<A2uiCatalogSchema>(),
          catalogs: r.dependency<A2uiCatalogDocuments>().catalogs,
          sessions: r.optionalDependency<SessionService>(),
          clientCatalogs: clients.enabled,
          clientCatalogMaxBytes: clients.maxSize.toBytes(),
          clientCatalogMaxTotalBytes: clients.maxTotalSize.toBytes(),
          maxMessageBytes: a2ui.maxMessageSize.toBytes(),
          maxHistoryTurns: a2ui.maxHistoryTurns,
          maxConversations: memory.maxConversations,
          maxConversationTurns: memory.maxTurns,
        );
      },
    ),
  ],
  imports: [a2uiBeans, a2uiProtocolBeans],
);

/// The client of an A2UI agent on a server: `A2uiAgentClient`, an HTTP
/// service of the group `a2ui` (`spring.http.serviceclient.a2ui.*`). In
/// the build only when `spring.ai.a2ui.remote-agent.enabled` is `true`.
@AutoConfigurationModule(
  after: ['springBootStarterRestclientAutoConfiguration'],
  build: AutoConfigurationBuild(
    'spring.ai.a2ui.remote-agent.enabled',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule springBootStarterAiA2uiRemoteAgentAutoConfiguration =
    BeanModule(
      'springBootStarterAiA2uiRemoteAgentAutoConfiguration',
      const [],
      imports: [a2uiRemoteBeans, a2uiProtocolBeans],
    );
