import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/session/session_advisors.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_advisor.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index_eviction.dart';

/// The tool loop with tool search: the model is sent only `toolSearchTool`
/// at first, and then the tools its searches found, instead of every tool
/// of the request (hundreds of tools, a smaller prompt, better choices).
/// The request's tools are indexed per session in [toolIndex] (again only
/// when they change); the session is the advisor param [sessionIdKeyName].
///
/// ```dart
/// ChatClient searchingClient(
///   ChatClientBuilder builder,
///   List<ToolCallback> manyTools,
/// ) => builder
///     .toolCallingAdvisor(
///       ToolSearchToolCallingAdvisor(toolIndex: RegexToolIndex()),
///     )
///     .defaultTools(manyTools)
///     .build();
/// ```
///
/// Spring AI (Java): `ToolSearchToolCallingAdvisor` (2.0;
/// `referenceToolNameAccumulation` true, the session key
/// `chat_memory_conversation_id`, LRU eviction of 1000 sessions, its
/// system message suffix).
class ToolSearchToolCallingAdvisor extends ToolCallingAdvisor {
  /// The loop searching [toolIndex].
  ToolSearchToolCallingAdvisor({
    required this.toolIndex,
    this.systemMessageSuffix = defaultSystemMessageSuffix,
    this.referenceToolNameAccumulation = true,
    int? maxResults,
    this.sessionIdKeyName = SessionMemoryAdvisor.sessionIdContextKey,
    ToolIndexEvictionStrategy? evictionStrategy,
    super.manager,
    super.order,
    super.conversationHistoryEnabled,
    super.eligibilityChecker,
  }) : evictionStrategy = evictionStrategy ?? LruEvictionStrategy(1000),
       _toolSearchTool = ToolSearchTool(toolIndex, maxResults: maxResults),
       _fingerprints = {};

  // [other] with [conversationHistoryEnabled], sharing its index, its
  // eviction and what it remembers of each session.
  ToolSearchToolCallingAdvisor._sharing(
    ToolSearchToolCallingAdvisor other, {
    required super.conversationHistoryEnabled,
  }) : toolIndex = other.toolIndex,
       systemMessageSuffix = other.systemMessageSuffix,
       referenceToolNameAccumulation = other.referenceToolNameAccumulation,
       sessionIdKeyName = other.sessionIdKeyName,
       evictionStrategy = other.evictionStrategy,
       _toolSearchTool = other._toolSearchTool,
       _fingerprints = other._fingerprints,
       super(
         manager: other.manager,
         order: other.order,
         eligibilityChecker: other.eligibilityChecker,
       );

  @override
  ToolSearchToolCallingAdvisor withConversationHistory({
    required bool enabled,
  }) => enabled == conversationHistoryEnabled
      ? this
      : ToolSearchToolCallingAdvisor._sharing(
          this,
          conversationHistoryEnabled: enabled,
        );

  /// Spring AI's `DEFAULT_SYSTEM_PROMPT_SUFFIX.md`.
  static const defaultSystemMessageSuffix =
      '\nYou have access to a special tool called `toolSearchTool` that '
      'allows you to discover relevant tools on-demand. When you need to '
      "perform an action but don't see an appropriate tool in your current "
      'context, use `toolSearchTool` to search for it.\n';

  static const _cachedToolsKey =
      'ToolSearchToolCallingAdvisor.cachedToolCallbacks';

  /// Where the tools are found.
  final ToolIndex toolIndex;

  /// What is added to the system message.
  final String systemMessageSuffix;

  /// Whether every search of the turn adds its tools (or only the last).
  final bool referenceToolNameAccumulation;

  /// The advisor param of the session.
  final String sessionIdKeyName;

  /// Which sessions' indexes are dropped.
  final ToolIndexEvictionStrategy evictionStrategy;

  final ToolSearchTool _toolSearchTool;
  final Map<String, String> _fingerprints;

  @override
  String get name => 'ToolSearchToolCallingAdvisor';

  @override
  Future<ChatClientRequest> doInitializeLoop(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) => _initializeSession(request);

  @override
  ChatClientRequest doBeforeCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) => _prepareIteration(request);

  @override
  Future<ChatClientRequest> doInitializeLoopStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => _initializeSession(request);

  @override
  ChatClientRequest doBeforeStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => _prepareIteration(request);

  /// Drops the index of [sessionId].
  Future<void> evictSession(String sessionId) => _evict(sessionId);

  Future<void> _evict(String sessionId) async {
    await toolIndex.clearIndex(sessionId);
    _fingerprints.remove(sessionId);
    evictionStrategy.onRemoved(sessionId);
  }

  Future<ChatClientRequest> _initializeSession(
    ChatClientRequest request,
  ) async {
    final options = request.prompt.options ?? const ChatOptions();
    final sessionId = switch (request.context[sessionIdKeyName]) {
      null => throw StateError(
        'The advisor context must have a value for $sessionIdKeyName',
      ),
      final id => '$id',
    };
    for (final evicted in evictionStrategy.onAccess(sessionId)) {
      await _evict(evicted);
    }
    final tools = [
      for (final definition in manager.resolveToolDefinitions(options))
        ToolReference(
          toolName: definition.name,
          summary: definition.description,
        ),
    ];
    final fingerprint = _fingerprintOf(tools);
    if (_fingerprints[sessionId] != fingerprint) {
      await toolIndex.clearIndex(sessionId);
      await toolIndex.indexTools(sessionId, tools);
      _fingerprints[sessionId] = fingerprint;
    }
    final cached = <String, ToolCallback>{};
    for (final tool in options.toolCallbacks) {
      cached.putIfAbsent(tool.definition.name, () => tool);
    }
    final messages = [...request.prompt.messages];
    final systemAt = messages.indexWhere((m) => m is SystemMessage);
    if (systemAt < 0) {
      messages.insert(0, SystemMessage(systemMessageSuffix));
    } else {
      final system = messages[systemAt] as SystemMessage;
      messages[systemAt] = SystemMessage(
        '${system.text}$systemMessageSuffix',
        metadata: system.metadata,
      );
    }
    return request
        .copyWith(prompt: request.prompt.copyWith(messages: messages))
        .withContext({
          _cachedToolsKey: Map<String, ToolCallback>.unmodifiable(cached),
          ToolSearchTool.sessionIdKey: sessionId,
        });
  }

  ChatClientRequest _prepareIteration(ChatClientRequest request) {
    final options = request.prompt.options ?? const ChatOptions();
    final selected = <String, ToolCallback>{
      ToolSearchTool.toolName: _toolSearchTool,
    };
    if (request.context[_cachedToolsKey]
        case final Map<String, ToolCallback> cached) {
      for (final name in _referencedToolNames(request.prompt.messages)) {
        if (cached[name] case final tool?) {
          selected[name] = tool;
        }
      }
    }
    final narrowed = options
        .withTools(selected.values.toList())
        .mergedWith(
          ChatOptions(
            toolContext: {
              ToolSearchTool.sessionIdKey:
                  request.context[ToolSearchTool.sessionIdKey],
            },
          ),
        );
    return request.copyWith(prompt: request.prompt.copyWith(options: narrowed));
  }

  List<String> _referencedToolNames(List<Message> messages) {
    final turns = [
      for (final message in messages)
        if (message case final ToolResponseMessage results)
          if ([
                for (final r in results.responses)
                  if (r.name.toLowerCase() ==
                      ToolSearchTool.toolName.toLowerCase())
                    r,
              ]
              case final found when found.isNotEmpty)
            found,
    ];
    if (turns.isEmpty) {
      return const [];
    }
    final selected = referenceToolNameAccumulation ? turns : [turns.last];
    return [
      for (final turn in selected)
        for (final response in turn) ..._toolNamesIn(response.result),
    ];
  }

  // The tool names of a tool search's result (a JSON list); none when it
  // is something else, such as the message of a search that failed on its
  // arguments.
  static Iterable<String> _toolNamesIn(String result) {
    try {
      return switch (jsonDecode(result)) {
        final List<Object?> names => names.whereType<String>(),
        _ => const <String>[],
      };
    } on FormatException {
      return const <String>[];
    }
  }

  static String _fingerprintOf(List<ToolReference> tools) {
    final sorted = [...tools]..sort((a, b) => a.toolName.compareTo(b.toolName));
    final bytes = <int>[];
    for (final tool in sorted) {
      bytes
        ..addAll(utf8.encode(tool.toolName))
        ..add(0)
        ..addAll(utf8.encode(tool.summary))
        ..add(1);
    }
    return Sha256.hex(Sha256.digest(bytes));
  }
}
