/// Spring AI for spring_boot_dart: `ChatClient` and its advisors, chat
/// models and messages, tools, and every provider's model on an HTTP
/// service client of a group of its own.
///
/// Spring AI 2.1's API; see the README.
library;

// A2UI (spring.ai.a2ui.*): of the A2UI packages, the types this
// package's API takes and returns, so an application lists this package
// alone. A2UI's `Catalog` itself is not exported (a common name): its
// typedef `CatalogApi` is.
export 'package:a2ui_agent/a2ui_agent.dart'
    show
        CatalogConfig,
        DirectJsonFormatFactory,
        ExpressFormatFactory,
        InferenceFormatFactory;
export 'package:a2ui_core/a2ui_core.dart'
    show
        A2uiError,
        A2uiErrorDetail,
        A2uiRendererAction,
        A2uiRendererError,
        A2uiReturnType,
        A2uiValidationError,
        AllowedCallers,
        CatalogApi,
        ComponentApi,
        ComponentNode,
        FunctionImplementation,
        MessageProcessor,
        OpenUrlCallback,
        RendererToAgentMessage,
        SurfaceModel,
        ValidationResult;
// The core's AOP `Advisor` is hidden: `Advisor` here is Spring AI's, of
// the ChatClient (an application that uses both imports one with a prefix).
export 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    hide Advisor;

export 'src/a2ui/a2ui_actions.dart';
export 'src/a2ui/a2ui_agent.dart';
export 'src/a2ui/a2ui_catalog_documents.dart';
export 'src/a2ui/a2ui_catalog_schema.dart';
export 'src/a2ui/a2ui_component_schema.dart';
export 'src/a2ui/a2ui_function.dart';
export 'src/a2ui/a2ui_properties.dart';
export 'src/a2ui_protocol/a2ui_messages.dart';
export 'src/a2ui_remote/a2ui_agent_client.dart';
export 'src/a2ui_remote/a2ui_remote_agent_properties.dart';
export 'src/anthropic/anthropic_api.dart';
export 'src/anthropic/anthropic_cache_eligibility_resolver.dart';
export 'src/anthropic/anthropic_cache_options.dart';
export 'src/anthropic/anthropic_chat_model.dart';
export 'src/anthropic/anthropic_chat_options.dart';
export 'src/anthropic/anthropic_citations.dart';
export 'src/anthropic/anthropic_messages.dart';
export 'src/anthropic/anthropic_properties.dart';
export 'src/anthropic/anthropic_rate_limit.dart';
export 'src/anthropic/anthropic_skills.dart';
export 'src/anthropic/anthropic_web_search.dart';
export 'src/audio/audio_models.dart';
export 'src/audio/text_to_speech_model_observation.dart';
export 'src/audio/transcription_model_observation.dart';
export 'src/autoconfigure/api_key_startup.dart';
export 'src/chat/client/advisor/advisor.dart';
export 'src/chat/client/advisor/advisor_chains.dart'
    show
        ChatModelCallAdvisor,
        ChatModelStreamAdvisor,
        DefaultCallAdvisorChain,
        DefaultStreamAdvisorChain;
export 'src/chat/client/advisor/advisor_observation.dart';
export 'src/chat/client/advisor/safe_guard_advisor.dart';
export 'src/chat/client/advisor/simple_logger_advisor.dart';
export 'src/chat/client/chat_client.dart';
export 'src/chat/client/chat_client_attributes.dart';
export 'src/chat/client/chat_client_customizer.dart';
export 'src/chat/client/chat_client_observation.dart';
export 'src/chat/client/chat_client_request.dart';
export 'src/chat/client/content_filtered_exception.dart';
export 'src/chat/messages/media.dart';
export 'src/chat/messages/message.dart';
export 'src/chat/messages/message_part.dart';
export 'src/chat/model/chat_model.dart';
export 'src/chat/model/chat_response.dart';
export 'src/chat/model/guardrail_refusal.dart';
export 'src/chat/model/message_aggregator.dart';
export 'src/chat/observation/chat_model_observation.dart';
export 'src/chat/prompt/chat_options.dart';
export 'src/chat/prompt/prompt.dart';
export 'src/chat/prompt/prompt_template.dart';
export 'src/chat/prompt/template_renderer.dart';
export 'src/converter/response_text_cleaner.dart';
export 'src/converter/structured_output_converter.dart';
export 'src/converter/structured_output_validation_advisor.dart';
export 'src/decision/decision.dart';
export 'src/decision/decision_model_observation.dart';
export 'src/deepseek/deepseek_api.dart';
export 'src/deepseek/deepseek_chat_model.dart';
export 'src/deepseek/deepseek_chat_options.dart';
export 'src/deepseek/deepseek_messages.dart';
export 'src/deepseek/deepseek_properties.dart';
export 'src/document/content_formatter.dart';
export 'src/document/document.dart';
export 'src/document/document_id_generator.dart';
export 'src/embedding/document_embedding_model.dart';
export 'src/embedding/embedding_model.dart';
export 'src/embedding/embedding_model_observation.dart';
export 'src/etl/etl.dart';
export 'src/etl/extracted_text_formatter.dart';
export 'src/etl/file_document_writer.dart';
export 'src/etl/markdown_document_reader.dart';
export 'src/etl/readers.dart';
export 'src/etl/text_splitter.dart';
export 'src/etl/transformers.dart';
export 'src/evaluation/evaluation.dart';
export 'src/google_genai/google_genai_api.dart';
export 'src/google_genai/google_genai_chat_model.dart';
export 'src/google_genai/google_genai_chat_options.dart';
export 'src/google_genai/google_genai_interactions.dart';
export 'src/google_genai/google_genai_properties.dart';
export 'src/google_genai_embedding/google_genai_embedding_api.dart';
export 'src/google_genai_embedding/google_genai_embedding_messages.dart';
export 'src/google_genai_embedding/google_genai_embedding_properties.dart';
export 'src/google_genai_embedding/google_genai_text_embedding_model.dart';
export 'src/google_genai_generate_content/generate_content_messages.dart';
export 'src/google_genai_image/google_genai_image_api.dart';
export 'src/google_genai_image/google_genai_image_model.dart';
export 'src/google_genai_image/google_genai_image_properties.dart';
export 'src/google_genai_transcription/google_genai_transcription_api.dart';
export 'src/google_genai_transcription/google_genai_transcription_model.dart';
export 'src/google_genai_transcription/google_genai_transcription_properties.dart';
export 'src/google_genai_tts/google_genai_tts_api.dart';
export 'src/google_genai_tts/google_genai_tts_model.dart';
export 'src/google_genai_tts/google_genai_tts_properties.dart';
export 'src/image/image_model.dart';
export 'src/image/image_model_observation.dart';
export 'src/local/conversation_text.dart';
export 'src/local/local_chat_model.dart';
export 'src/mcp/annotation/mcp_annotated_methods.dart';
export 'src/mcp/annotation/mcp_annotation_post_processor.dart';
export 'src/mcp/annotation/mcp_annotations.dart';
export 'src/mcp/annotation/mcp_client_handlers.dart';
export 'src/mcp/client/mcp_client.dart';
export 'src/mcp/client/mcp_client_spec.dart';
export 'src/mcp/client/mcp_client_transport.dart';
export 'src/mcp/client/mcp_clients.dart';
export 'src/mcp/client/mcp_stdio_client_transport.dart';
export 'src/mcp/client/mcp_tool_callbacks.dart';
export 'src/mcp/schema/mcp_client_schema.dart';
export 'src/mcp/schema/mcp_header_values.dart';
export 'src/mcp/schema/mcp_input_required.dart';
export 'src/mcp/schema/mcp_json_rpc.dart';
export 'src/mcp/schema/mcp_schema.dart';
export 'src/mcp/server/mcp_http_server_transport.dart';
export 'src/mcp/server/mcp_request_state.dart';
export 'src/mcp/server/mcp_server.dart';
export 'src/mcp/server/mcp_server_features.dart';
export 'src/mcp/server/mcp_server_spec.dart';
export 'src/mcp/server/mcp_stdio_server_transport.dart';
export 'src/mcp/server/mcp_tool_utils.dart';
export 'src/mcp_client_autoconfigure/mcp_client_properties.dart';
export 'src/mcp_server_autoconfigure/mcp_server_properties.dart';
export 'src/mistral_ai/mistral_ai_api.dart';
export 'src/mistral_ai/mistral_ai_chat_model.dart';
export 'src/mistral_ai/mistral_ai_chat_options.dart';
export 'src/mistral_ai/mistral_ai_messages.dart';
export 'src/mistral_ai/mistral_ai_properties.dart';
export 'src/mistral_ai_embedding/mistral_ai_embedding_api.dart';
export 'src/mistral_ai_embedding/mistral_ai_embedding_messages.dart';
export 'src/mistral_ai_embedding/mistral_ai_embedding_model.dart';
export 'src/mistral_ai_embedding/mistral_ai_embedding_properties.dart';
export 'src/mistral_ai_moderation/mistral_ai_moderation_api.dart';
export 'src/mistral_ai_moderation/mistral_ai_moderation_messages.dart';
export 'src/mistral_ai_moderation/mistral_ai_moderation_model.dart';
export 'src/mistral_ai_moderation/mistral_ai_moderation_properties.dart';
export 'src/mistral_ai_ocr/mistral_ai_ocr_api.dart';
export 'src/mistral_ai_ocr/mistral_ai_ocr_messages.dart';
export 'src/mistral_ai_ocr/mistral_ai_ocr_options.dart';
export 'src/mistral_ai_ocr/mistral_ai_ocr_properties.dart';
export 'src/model/api_key.dart';
export 'src/moderation/moderation_model.dart';
export 'src/observation/ai_meter_registry.dart';
export 'src/observation/ai_observation.dart';
export 'src/observation/ai_observation_conventions.dart';
export 'src/ollama/ollama_api.dart';
export 'src/ollama/ollama_chat_model.dart';
export 'src/ollama/ollama_chat_options.dart';
export 'src/ollama/ollama_messages.dart';
export 'src/ollama/ollama_model_manager.dart';
export 'src/ollama/ollama_models_api.dart';
export 'src/ollama/ollama_properties.dart';
export 'src/ollama_decision/ollama_decision_api.dart';
export 'src/ollama_decision/ollama_decision_model.dart';
export 'src/ollama_decision/ollama_decision_properties.dart';
export 'src/ollama_embedding/ollama_embedding_api.dart';
export 'src/ollama_embedding/ollama_embedding_messages.dart';
export 'src/ollama_embedding/ollama_embedding_model.dart';
export 'src/ollama_embedding/ollama_embedding_properties.dart';
export 'src/openai/openai_api.dart';
export 'src/openai/openai_chat_model.dart';
export 'src/openai/openai_chat_options.dart';
export 'src/openai/openai_connection_details.dart';
export 'src/openai/openai_messages.dart';
export 'src/openai/openai_properties.dart';
export 'src/openai/openai_rate_limit.dart';
export 'src/openai/openai_responses_chat_model.dart';
export 'src/openai/openai_responses_messages.dart';
export 'src/openai/openai_responses_options.dart';
export 'src/openai_audio_speech/openai_audio_speech_api.dart';
export 'src/openai_audio_speech/openai_audio_speech_messages.dart';
export 'src/openai_audio_speech/openai_audio_speech_model.dart';
export 'src/openai_audio_speech/openai_audio_speech_properties.dart';
export 'src/openai_audio_transcription/openai_audio_transcription_api.dart';
export 'src/openai_audio_transcription/openai_audio_transcription_messages.dart';
export 'src/openai_audio_transcription/openai_audio_transcription_model.dart';
export 'src/openai_audio_transcription/openai_audio_transcription_properties.dart';
export 'src/openai_decision/openai_decision_api.dart';
export 'src/openai_decision/openai_decision_mapper.dart';
export 'src/openai_decision/openai_decision_messages.dart';
export 'src/openai_decision/openai_decision_model.dart';
export 'src/openai_decision/openai_decision_properties.dart';
export 'src/openai_embedding/openai_embedding_api.dart';
export 'src/openai_embedding/openai_embedding_messages.dart';
export 'src/openai_embedding/openai_embedding_model.dart';
export 'src/openai_embedding/openai_embedding_properties.dart';
export 'src/openai_image/openai_image_api.dart';
export 'src/openai_image/openai_image_messages.dart';
export 'src/openai_image/openai_image_model.dart';
export 'src/openai_image/openai_image_properties.dart';
export 'src/openai_moderation/openai_moderation_api.dart';
export 'src/openai_moderation/openai_moderation_messages.dart';
export 'src/openai_moderation/openai_moderation_model.dart';
export 'src/openai_moderation/openai_moderation_properties.dart';
export 'src/openai_responses/openai_responses_properties.dart';
export 'src/rag/decision_document_post_processors.dart';
export 'src/rag/rag.dart';
export 'src/rag/rag_advisors.dart';
export 'src/retry/ai_exceptions.dart';
export 'src/retry/ai_response_error_handler.dart';
export 'src/retry/retry_utils.dart';
export 'src/session/compaction.dart';
export 'src/session/event_filter.dart';
export 'src/session/jdbc/jdbc_session_repository.dart';
export 'src/session/jdbc/jdbc_session_repository_dialect.dart';
export 'src/session/jdbc/jdbc_session_repository_schema_initializer.dart';
export 'src/session/session.dart' hide randomUuid;
export 'src/session/session_advisors.dart';
export 'src/session/session_event_codec.dart';
export 'src/session/session_recall_tools.dart';
export 'src/session/session_repository.dart';
export 'src/session/session_service.dart';
export 'src/supabase_embedding/supabase_ai_session.dart';
export 'src/supabase_embedding/supabase_embedding_model.dart';
export 'src/supabase_embedding/supabase_embedding_properties.dart';
export 'src/systemone/system_one_decision_mapper.dart';
export 'src/systemone/system_one_messages.dart';
export 'src/systemone_decision/system_one_api.dart';
export 'src/systemone_decision/system_one_decision_model.dart';
export 'src/systemone_decision/system_one_properties.dart';
export 'src/tokenizer/token_encoding.dart' hide encodeWithMergePath;
export 'src/tokenizer/tokenizer.dart';
export 'src/tool/augment/augmented_tool_callback.dart';
export 'src/tool/augment/tool_input_schema_augmenter.dart';
export 'src/tool/function_tool_callback.dart';
export 'src/tool/method_tool_callback.dart';
export 'src/tool/tool_annotations.dart';
export 'src/tool/tool_call_result_converter.dart';
export 'src/tool/tool_callback.dart';
export 'src/tool/tool_callback_provider.dart';
export 'src/tool/tool_calling_advisor.dart';
export 'src/tool/tool_calling_manager.dart';
export 'src/tool/tool_calling_observation.dart';
export 'src/tool/tool_definition.dart';
export 'src/tool/tool_execution_exception.dart';
export 'src/tool/tool_metadata.dart';
export 'src/tool/tool_methods.dart';
export 'src/tool/toolsearch/decision_tool_index.dart';
export 'src/tool/toolsearch/lucene_tool_index.dart';
export 'src/tool/toolsearch/tool_index.dart';
export 'src/tool/toolsearch/tool_index_eviction.dart';
export 'src/tool/toolsearch/tool_search_tool_calling_advisor.dart';
export 'src/vectorstore/filter.dart';
export 'src/vectorstore/vector_store.dart';
export 'src/vectorstore/vector_store_observation.dart';
