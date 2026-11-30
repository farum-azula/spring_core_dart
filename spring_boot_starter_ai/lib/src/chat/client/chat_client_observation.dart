import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The context of a `ChatClient` call's observation: the request, the
/// advisors of its chain, whether it is a stream, and the response (a
/// stream's last).
///
/// Spring AI (Java): `ChatClientObservationContext`.
final class ChatClientObservationContext extends AiObservationContext {
  /// The context of [request] through [advisors].
  ChatClientObservationContext(
    this.request, {
    this.advisors = const [],
    this.stream = false,
  });

  /// The call's request.
  final ChatClientRequest request;

  /// The advisors of the call's chain, in order, the model's last.
  final List<Advisor> advisors;

  /// Whether the call is a stream.
  final bool stream;

  /// The call's response; `null` before it came, or when it failed.
  ChatClientResponse? response;

  /// The operation and the provider: Spring AI's own work.
  AiOperationMetadata get operationMetadata => AiOperationMetadata(
    AiOperationType.framework.value,
    AiProvider.springAi.value,
  );

  /// The `ChatClient` context of the observation of [context]; `null` for
  /// another observation.
  static ChatClientObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final ChatClientObservationContext client => client,
        _ => null,
      };
}

/// The low-cardinality keys of a `ChatClient` call's observation besides
/// `gen_ai.operation.name` and `gen_ai.system`.
///
/// Spring AI (Java): `ChatClientObservationDocumentation.
/// LowCardinalityKeyNames`.
enum ChatClientLowCardinalityKeyNames {
  /// The kind of Spring AI's work, `chat_client`.
  springAiKind('spring.ai.kind'),

  /// Whether the call is a stream.
  stream('spring.ai.chat.client.stream');

  ChatClientLowCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// The high-cardinality keys of a `ChatClient` call's observation.
///
/// Spring AI (Java): `ChatClientObservationDocumentation.
/// HighCardinalityKeyNames`.
enum ChatClientHighCardinalityKeyNames {
  /// The names of the advisors.
  chatClientAdvisors('spring.ai.chat.client.advisors'),

  /// The conversation's id (`chat_memory_conversation_id`).
  chatClientConversationId('spring.ai.chat.client.conversation.id'),

  /// The names of the request's tools.
  chatClientToolNames('spring.ai.chat.client.tool.names');

  ChatClientHighCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// What a `ChatClient` call's observation is called and tagged with.
///
/// Spring AI (Java): `ChatClientObservationConvention`.
abstract interface class ChatClientObservationConvention
    implements AiObservationConvention<ChatClientObservationContext> {}

/// Spring AI's names and tags of a `ChatClient` call's observation:
/// `spring.ai.chat.client`, contextual name `spring_ai chat_client`.
///
/// - Low cardinality: `gen_ai.operation.name` (`framework`),
///   `gen_ai.system` (`spring_ai`), `spring.ai.kind` (`chat_client`),
///   `spring.ai.chat.client.stream`.
/// - High cardinality: the advisors' names, the conversation id, the
///   tools' names (sorted).
///
/// Spring AI (Java): `DefaultChatClientObservationConvention`.
class DefaultChatClientObservationConvention
    implements ChatClientObservationConvention {
  /// The convention of observations named [name].
  const DefaultChatClientObservationConvention({this.name = defaultName});

  /// The observation's name by default.
  static const defaultName = 'spring.ai.chat.client';

  /// The advisor param of the conversation's id, the session id of the
  /// `SessionMemoryAdvisor`.
  ///
  /// Spring AI (Java): `MemoryAdvisor.CONVERSATION_ID`.
  static const conversationIdKey = 'chat_memory_conversation_id';

  @override
  final String name;

  @override
  String? contextualName(ChatClientObservationContext context) =>
      '${context.operationMetadata.provider} ${SpringAiKind.chatClient.value}';

  @override
  Map<String, String> lowCardinalityKeyValues(
    ChatClientObservationContext context,
  ) => {
    AiObservationAttributes.aiOperationType.value:
        context.operationMetadata.operationType,
    AiObservationAttributes.aiProvider.value:
        context.operationMetadata.provider,
    ChatClientLowCardinalityKeyNames.springAiKind.value:
        SpringAiKind.chatClient.value,
    ChatClientLowCardinalityKeyNames.stream.value: '${context.stream}',
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    ChatClientObservationContext context,
  ) {
    final conversation = context.request.context[conversationIdKey];
    final tools = [
      for (final tool
          in context.request.prompt.options?.toolCallbacks ??
              const <ToolCallback>[])
        tool.definition.name,
    ]..sort();
    return {
      if (context.advisors.isNotEmpty)
        ChatClientHighCardinalityKeyNames.chatClientAdvisors.value:
            ObservabilityHelper.concatenateStrings([
              for (final advisor in context.advisors) advisor.name,
            ]),
      if (conversation is String && conversation.isNotEmpty)
        ChatClientHighCardinalityKeyNames.chatClientConversationId.value:
            conversation,
      if (tools.isNotEmpty)
        ChatClientHighCardinalityKeyNames.chatClientToolNames.value:
            ObservabilityHelper.concatenateStrings(tools),
    };
  }
}

/// Logs the prompt of every `ChatClient` call, each message's text by
/// its type, at the info level: on with
/// `spring.ai.chat.client.observations.log-prompt: true`, never in
/// production (the prompts hold what users wrote).
///
/// Spring AI (Java): `ChatClientPromptContentObservationHandler`.
final class ChatClientPromptContentObservationHandler
    extends ObservationHandler {
  /// The handler, logging to [log].
  const ChatClientPromptContentObservationHandler({
    this.log = const SpringLog('spring.ai.chat.client.observation'),
  });

  /// Where the prompts are logged.
  final SpringLog log;

  @override
  void onStop(ObservationContext context) {
    if (ChatClientObservationContext.of(context) case final client?) {
      final messages = {
        for (final message in client.request.prompt.messages)
          message.messageType.name: message.text,
      };
      log.info(
        'Chat Client Prompt Content:\n'
        '${ObservabilityHelper.concatenateEntries(messages)}',
      );
    }
  }
}

/// Logs the answer of every `ChatClient` call, at the info level: on with
/// `spring.ai.chat.client.observations.log-completion: true`, never in
/// production.
///
/// Spring AI (Java): `ChatClientCompletionObservationHandler`.
final class ChatClientCompletionObservationHandler extends ObservationHandler {
  /// The handler, logging to [log].
  const ChatClientCompletionObservationHandler({
    this.log = const SpringLog('spring.ai.chat.client.observation'),
  });

  /// Where the answers are logged.
  final SpringLog log;

  @override
  void onStop(ObservationContext context) {
    if (ChatClientObservationContext.of(context) case final client?) {
      final results =
          client.response?.chatResponse?.results ?? const <Generation>[];
      final texts = [
        for (final generation in results)
          if (generation.output.text.isNotEmpty) generation.output.text,
      ];
      log.info(
        'Chat Client Completion:\n'
        '${ObservabilityHelper.concatenateStrings(texts)}',
      );
    }
  }
}
