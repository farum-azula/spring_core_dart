import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry;
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_observation.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// Finds a tool by name among those not on the request (a tool a model
/// asked for that the request does not list).
///
/// Spring AI (Java): `ToolCallbackResolver`.
abstract interface class ToolCallbackResolver {
  /// The tool [name], or `null`.
  ToolCallback? resolve(String name);
}

/// The tools of a fixed list, by name.
///
/// Spring AI (Java): `StaticToolCallbackResolver`.
final class StaticToolCallbackResolver implements ToolCallbackResolver {
  /// The resolver of [tools].
  StaticToolCallbackResolver(Iterable<ToolCallback> tools)
    : _tools = {for (final tool in tools) tool.definition.name: tool};

  final Map<String, ToolCallback> _tools;

  @override
  ToolCallback? resolve(String name) => _tools[name];
}

/// The first tool of [resolvers] that has one of a name.
///
/// Spring AI (Java): `DelegatingToolCallbackResolver`.
final class DelegatingToolCallbackResolver implements ToolCallbackResolver {
  /// The resolver of [resolvers], in order.
  const DelegatingToolCallbackResolver(this.resolvers);

  /// The resolvers.
  final List<ToolCallbackResolver> resolvers;

  @override
  ToolCallback? resolve(String name) {
    for (final resolver in resolvers) {
      if (resolver.resolve(name) case final tool?) {
        return tool;
      }
    }
    return null;
  }
}

/// What happens when a turn calls a tool more often than allowed:
/// `throw` or `return-error-response` in a property, as in Spring AI.
///
/// Spring AI (Java): `ToolCallLimitBehavior` (2.0.1; `THROW` is `throw_`,
/// `throw` being a Dart keyword).
enum ToolCallLimitBehavior {
  /// The loop ends with a [ToolCallLimitExceededException] (the
  /// `ToolCallingAdvisor` turns it into an answer whose finish reason is
  /// [ToolCallLimitExceededException.finishReason]).
  throw_,

  /// The call is not run and the model is told the limit was reached. A
  /// model that calls a tool again over a limit it was told of (in a
  /// later round of the turn) ends the loop as [throw_] does: the loop
  /// has a ceiling, where Spring AI's asks such a model forever.
  returnErrorResponse,
}

/// A turn called tools more often than its limits allow.
///
/// Spring AI (Java): `ToolCallLimitExceededException` (2.0.1:
/// `FINISH_REASON`, `METADATA_PARTIAL_TOOL_RESPONSES`,
/// `buildGeneration()`).
final class ToolCallLimitExceededException implements Exception {
  /// The [limit] of [toolName] (`null`: of the turn's total) reached, with
  /// what had run of the round ([partialToolExecutionResult]: its last
  /// result is the one that broke the limit).
  ToolCallLimitExceededException(
    this.toolName,
    this.limit,
    this.partialToolExecutionResult,
  );

  /// The finish reason of the answer a `ToolCallingAdvisor` gives for it.
  static const finishReason = 'toolCallLimitExceeded';

  /// The generation metadata key of the results of the calls that ran in
  /// the round before the limit.
  static const metadataPartialToolResponses = 'partialToolResponses';

  /// The tool whose limit was reached, or `null` for the turn's total.
  final String? toolName;

  /// The limit reached.
  final int limit;

  /// The conversation with the round's results so far.
  final ToolExecutionResult partialToolExecutionResult;

  /// What was exceeded.
  String get message => toolName == null
      ? 'Total tool call limit ($limit) exceeded for this turn'
      : "Tool call limit ($limit) exceeded for tool '$toolName'";

  /// The answer that ends the loop: the breach's text, the results that
  /// ran before it under [metadataPartialToolResponses].
  Generation buildGeneration() {
    var text = message;
    var partial = const <ToolResultPart>[];
    if (partialToolExecutionResult.conversationHistory.lastOrNull
        case final ToolResponseMessage results
        when results.responses.isNotEmpty) {
      text = results.responses.last.result;
      partial = results.responses.sublist(0, results.responses.length - 1);
    }
    return Generation(
      AssistantMessage.text(text),
      metadata: ChatGenerationMetadata(
        finishReason: finishReason,
        category: FinishReasonCategory.other,
        values: {metadataPartialToolResponses: partial},
      ),
    );
  }

  @override
  String toString() => 'ToolCallLimitExceededException: $message';
}

/// A person's decision on one tool call of a paused reply: run it, or
/// answer the model with [message] instead.
///
/// Spring AI (Java): `ToolCallDecision` (2.1: `allow`, `deny`,
/// `denyMessage()`).
final class ToolCallDecision {
  /// The decision on the call of [toolCallId] (its key,
  /// `ToolCallDecisions.toolCallKeys`).
  ToolCallDecision(this.toolCallId, {required this.allowed, this.message}) {
    if (message != null && message!.trim().isEmpty) {
      throw ArgumentError(
        'message must not be blank; leave it null for the default deny '
        'message',
      );
    }
  }

  /// The call of [toolCallId] may run.
  factory ToolCallDecision.allow(String toolCallId) =>
      ToolCallDecision(toolCallId, allowed: true);

  /// The call of [toolCallId] does not run; the model is told [message]
  /// ([defaultDenyMessage] unless given).
  factory ToolCallDecision.deny(String toolCallId, [String? message]) =>
      ToolCallDecision(toolCallId, allowed: false, message: message);

  /// What the model is told of a denied call unless the decision says.
  static const defaultDenyMessage = 'The user did not allow this tool call.';

  /// The key of the call.
  final String toolCallId;

  /// Whether it runs.
  final bool allowed;

  /// What the model is told when it does not, or `null`.
  final String? message;

  /// What the model is told when the call does not run.
  String get denyMessage => message ?? defaultDenyMessage;
}

/// The decisions on every tool call of a paused reply, and how a paused
/// reply is recognized.
///
/// A reply pauses when one of its calls is of a tool marked
/// `requiresConfirmation`; the application decides on every call of it
/// (here `approve` asks the person) and the manager runs the reply:
///
/// ```dart
/// Future<String?> cancelOrder(
///   ChatClient chat,
///   ToolCallingManager manager,
///   List<ToolCallback> orderTools,
///   bool Function(ToolCallPart call) approve,
/// ) async {
///   final prompt = Prompt(
///     [UserMessage('Cancel my order 1042')],
///     options: ChatOptions(toolCallbacks: orderTools),
///   );
///   final reply = await chat.promptOf(prompt).call().chatResponse();
///   if (reply == null || !ToolCallDecisions.isAwaitingDecision(reply)) {
///     return reply?.text;
///   }
///   final message = reply.result!.output;
///   final keys = ToolCallDecisions.toolCallKeys(message);
///   final decisions = ToolCallDecisions([
///     for (final (i, call) in message.toolCalls.indexed)
///       if (approve(call))
///         ToolCallDecision.allow(keys[i])
///       else
///         ToolCallDecision.deny(keys[i]),
///   ]);
///   final result = await manager.executeToolCalls(prompt, reply, decisions);
///   return await chat
///       .prompt()
///       .messages(result.conversationHistory)
///       .tools(orderTools)
///       .call()
///       .content();
/// }
/// ```
///
/// Spring AI (Java): `ToolCallDecisions` (2.1: `POSITION_KEY_PREFIX`,
/// `AWAITING_DECISION_METADATA_KEY`, `toolCallKeys`, `awaitingDecision`).
final class ToolCallDecisions {
  /// The [decisions], each about another call.
  ToolCallDecisions(List<ToolCallDecision> decisions)
    : decisions = List.unmodifiable(decisions) {
    final keys = {for (final d in decisions) d.toolCallId};
    if (keys.length != decisions.length) {
      throw ArgumentError('decisions must be about distinct tool calls');
    }
  }

  /// What a call's key starts with when it is its position, not its id.
  static const positionKeyPrefix = '#';

  /// The response metadata key of the calls that wait for a decision.
  static const awaitingDecisionMetadataKey =
      'spring.ai.tool-calls-awaiting-decision';

  /// The decisions.
  final List<ToolCallDecision> decisions;

  /// The decision on the call of [toolCallId], or `null`.
  ToolCallDecision? decisionOn(String toolCallId) {
    for (final decision in decisions) {
      if (decision.toolCallId == toolCallId) {
        return decision;
      }
    }
    return null;
  }

  /// The keys of [message]'s tool calls: each call's id, or `#` and its
  /// position when its id is empty or not its own.
  static List<String> toolCallKeys(AssistantMessage message) {
    final calls = message.toolCalls;
    bool isOwnId(String id) =>
        id.trim().isNotEmpty &&
        !id.startsWith(positionKeyPrefix) &&
        calls.where((c) => c.id == id).length == 1;
    return [
      for (final (i, call) in calls.indexed)
        if (isOwnId(call.id)) call.id else '$positionKeyPrefix$i',
    ];
  }

  /// The keys of the calls of [response] that wait for a decision.
  static List<String> awaitingDecision(ChatResponse? response) =>
      switch (response?.metadata.values[awaitingDecisionMetadataKey]) {
        final List<Object?> ids => List.unmodifiable(ids.whereType<String>()),
        _ => const [],
      };

  /// Whether [response] is a paused reply.
  static bool isAwaitingDecision(ChatResponse? response) =>
      awaitingDecision(response).isNotEmpty;
}

/// Which tool calls wait for a person's confirmation before they run.
///
/// Spring AI (Java): `ToolCallConfirmationPolicy` (2.1:
/// `fromToolMetadata()`, `forTools`, `none()`, `or`).
abstract interface class ToolCallConfirmationPolicy {
  /// The policy of [test].
  const factory ToolCallConfirmationPolicy(
    bool Function(ToolCallPart call, ToolMetadata? metadata) test,
  ) = _ConfirmationPolicy;

  /// The calls of the tools named, whatever their metadata says.
  factory ToolCallConfirmationPolicy.forTools(Iterable<String> names) {
    final set = Set<String>.unmodifiable(names);
    return _ConfirmationPolicy((call, _) => set.contains(call.name));
  }

  /// The calls of tools marked `requiresConfirmation` (the default).
  static const ToolCallConfirmationPolicy fromToolMetadata =
      _ConfirmationPolicy(_marked);

  /// No calls.
  static const ToolCallConfirmationPolicy none = _ConfirmationPolicy(_never);

  /// Whether [call] (of a tool of [metadata], `null` when no tool has its
  /// name) waits for confirmation.
  bool requiresConfirmation(ToolCallPart call, ToolMetadata? metadata);

  /// The calls this policy or [other] names.
  ToolCallConfirmationPolicy or(ToolCallConfirmationPolicy other);
}

bool _marked(ToolCallPart call, ToolMetadata? metadata) =>
    metadata?.requiresConfirmation ?? false;

bool _never(ToolCallPart call, ToolMetadata? metadata) => false;

final class _ConfirmationPolicy implements ToolCallConfirmationPolicy {
  const _ConfirmationPolicy(this._test);

  final bool Function(ToolCallPart call, ToolMetadata? metadata) _test;

  @override
  bool requiresConfirmation(ToolCallPart call, ToolMetadata? metadata) =>
      _test(call, metadata);

  @override
  ToolCallConfirmationPolicy or(ToolCallConfirmationPolicy other) =>
      _ConfirmationPolicy(
        (call, metadata) =>
            _test(call, metadata) || other.requiresConfirmation(call, metadata),
      );
}

/// A reply's tool calls wait for a person's decision: none of them ran.
///
/// Spring AI (Java): `ToolCallConfirmationRequiredException` (2.1).
final class ToolCallConfirmationRequiredException implements Exception {
  /// The calls of [toolCallIds] (their keys) wait.
  ToolCallConfirmationRequiredException(List<String> toolCallIds)
    : toolCallIds = List.unmodifiable(toolCallIds);

  /// The keys of the calls that wait.
  final List<String> toolCallIds;

  @override
  String toString() =>
      'ToolCallConfirmationRequiredException: Tool calls $toolCallIds need a '
      "person's confirmation before they run";
}

/// What running a round of tool calls gave: the conversation with the
/// model's message and the results, and whether the results go straight
/// to the caller.
///
/// Spring AI (Java): `ToolExecutionResult`.
final class ToolExecutionResult {
  /// The result of a round.
  ToolExecutionResult(
    List<Message> conversationHistory, {
    this.returnDirect = false,
  }) : conversationHistory = List.unmodifiable(conversationHistory);

  /// The prompt's messages, the model's message and the tools' results.
  final List<Message> conversationHistory;

  /// Whether every tool called was `returnDirect`.
  final bool returnDirect;

  /// The finish reason of the answers of `returnDirect` tools.
  static const finishReason = 'returnDirect';

  /// The generation metadata key of a direct answer's tool call id.
  static const metadataToolId = 'toolId';

  /// The generation metadata key of a direct answer's tool name.
  static const metadataToolName = 'toolName';

  /// The tools' results, the last message of [conversationHistory].
  ToolResponseMessage get toolResponse =>
      conversationHistory.last as ToolResponseMessage;

  /// The answers of [result]'s `returnDirect` tools: one generation per
  /// result.
  ///
  /// Spring AI (Java): `ToolExecutionResult.buildGenerations`.
  static List<Generation> buildGenerations(ToolExecutionResult result) => [
    if (result.conversationHistory.lastOrNull
        case final ToolResponseMessage results)
      for (final response in results.responses)
        Generation(
          AssistantMessage.text(response.result),
          metadata: ChatGenerationMetadata(
            finishReason: finishReason,
            category: FinishReasonCategory.completed,
            values: {
              metadataToolId: response.id,
              metadataToolName: response.name,
            },
          ),
        ),
  ];
}

/// Runs the tool calls of a model's answer.
///
/// Spring AI (Java): `ToolCallingManager` (`resolveToolDefinitions`,
/// `executeToolCalls(prompt, response)`, and 2.1's with decisions).
abstract interface class ToolCallingManager {
  /// The definitions of the tools of [options].
  List<ToolDefinition> resolveToolDefinitions(ChatOptions options);

  /// Runs the calls of [response] (the answer to [prompt]) with the tools
  /// of the prompt's options. Without [decisions] a reply with a call that
  /// needs confirmation runs nothing and throws a
  /// [ToolCallConfirmationRequiredException]; with them (one per call)
  /// the allowed calls run and the denied ones answer with their message.
  Future<ToolExecutionResult> executeToolCalls(
    Prompt prompt,
    ChatResponse response, [
    ToolCallDecisions? decisions,
  ]);
}

/// The default manager: the tools of the prompt (and the [resolver]'s,
/// when [resolutionFallbackEnabled]), the limits of 2.0.1 per turn (from
/// the last user message), confirmation by [confirmationPolicy], failures
/// through the [exceptionProcessor].
///
/// Each tool call is an observation of [observationRegistry]
/// (`spring.ai.tool`, named by [observationConvention]), with its
/// arguments and result in its keys only through [observationFilter]
/// (`ToolCallingContentObservationFilter`); with no registry nothing is
/// observed.
///
/// Spring AI (Java): `DefaultToolCallingManager` and its builder
/// (`maxCallsPerTool`, `maxTotalToolCalls`, `excludeToolFromLimit`,
/// `onLimitExceeded`, `resolutionFallbackEnabled`,
/// `toolCallConfirmationPolicy`, `observationRegistry`), properties
/// `spring.ai.tools.*`.
final class DefaultToolCallingManager implements ToolCallingManager {
  /// A manager; `null` limits are unlimited.
  const DefaultToolCallingManager({
    this.resolver,
    this.resolutionFallbackEnabled = false,
    this.exceptionProcessor = const DefaultToolExecutionExceptionProcessor(),
    this.maxCallsPerToolDefault = defaultMaxCallsPerTool,
    this.maxCallsPerTool = const {},
    this.excludedTools = const {},
    this.maxTotalToolCalls = defaultMaxTotalToolCalls,
    this.onLimitExceeded = ToolCallLimitBehavior.throw_,
    this.confirmationPolicy = ToolCallConfirmationPolicy.fromToolMetadata,
    this.observationRegistry = ObservationRegistry.noop,
    this.observationConvention =
        const DefaultToolCallingObservationConvention(),
    this.observationFilter,
  });

  /// Calls of one tool in a turn, by default.
  static const defaultMaxCallsPerTool = 40;

  /// Calls of all tools in a turn, by default.
  static const defaultMaxTotalToolCalls = 150;

  /// Where a tool not on the request is looked for.
  final ToolCallbackResolver? resolver;

  /// Whether a model may call a tool of the [resolver] that the request
  /// does not list (off: a model must not reach tools it was not given).
  final bool resolutionFallbackEnabled;

  /// What a failed call becomes.
  final ToolExecutionExceptionProcessor exceptionProcessor;

  /// Calls of one tool in a turn; `null`: unlimited.
  final int? maxCallsPerToolDefault;

  /// Calls of the tools named, in a turn.
  final Map<String, int> maxCallsPerTool;

  /// Tools without a limit of their own (their calls still count in
  /// the total).
  final Set<String> excludedTools;

  /// Calls of all tools in a turn; `null`: unlimited.
  final int? maxTotalToolCalls;

  /// What happens at a limit.
  final ToolCallLimitBehavior onLimitExceeded;

  /// Which calls wait for a person's confirmation.
  final ToolCallConfirmationPolicy confirmationPolicy;

  /// Where the tool calls are observed.
  final ObservationRegistry observationRegistry;

  /// What their observations are called and tagged with.
  final ToolCallingObservationConvention observationConvention;

  /// What changes their observations when they stop: the content filter,
  /// or none.
  final AiObservationFilter<ToolCallingObservationContext>? observationFilter;

  @override
  List<ToolDefinition> resolveToolDefinitions(ChatOptions options) => [
    for (final tool in options.toolCallbacks) tool.definition,
  ];

  @override
  Future<ToolExecutionResult> executeToolCalls(
    Prompt prompt,
    ChatResponse response, [
    ToolCallDecisions? decisions,
  ]) async {
    // The calls of an answer cut at the token limit are not run: the last
    // may be cut too.
    final message =
        response.results
            .where(
              (g) =>
                  g.output.hasToolCalls &&
                  g.metadata.category != FinishReasonCategory.truncated,
            )
            .map((g) => g.output)
            .firstOrNull ??
        (throw StateError(
          response.hasToolCalls
              ? 'The tool calls of an answer cut at the token limit are not '
                    'run'
              : 'No tool call requested by the chat model',
        ));
    final tools = prompt.options?.toolCallbacks ?? const <ToolCallback>[];
    final context = ToolContext(prompt.options?.toolContext ?? const {});
    final keys = ToolCallDecisions.toolCallKeys(message);
    final calls = message.toolCalls;
    if (decisions == null) {
      final awaiting = [
        for (final (i, call) in calls.indexed)
          if (confirmationPolicy.requiresConfirmation(
            call,
            _resolve(tools, call.name)?.metadata,
          ))
            keys[i],
      ];
      if (awaiting.isNotEmpty) {
        throw ToolCallConfirmationRequiredException(awaiting);
      }
    } else {
      _checkDecisions(decisions, calls, keys, tools);
    }

    final counts = _callsThisTurn(prompt.messages);
    var total = counts.values.fold(0, (a, b) => a + b);
    // The limits the model was told of in an earlier round of the turn.
    final countsBefore = Map.of(counts);
    final totalBefore = total;
    final results = <ToolResultPart>[];
    bool? returnDirect;
    var denied = false;
    for (final (i, call) in calls.indexed) {
      final decision = decisions?.decisionOn(keys[i]);
      if (decision != null && !decision.allowed) {
        results.add(
          ToolResultPart(
            id: call.id,
            name: call.name,
            result: decision.denyMessage,
          ),
        );
        denied = true;
        continue;
      }
      total++;
      final count = counts[call.name] = (counts[call.name] ?? 0) + 1;
      final breach = _breach(call.name, count, total);
      if (breach != null) {
        results.add(
          ToolResultPart(
            id: call.id,
            name: call.name,
            result: breach.message,
          ),
        );
        if (onLimitExceeded == ToolCallLimitBehavior.throw_ ||
            _breach(call.name, countsBefore[call.name] ?? 0, totalBefore) !=
                null) {
          throw ToolCallLimitExceededException(
            breach.toolName,
            breach.limit,
            ToolExecutionResult(
              _history(prompt.messages, message, results),
              returnDirect: returnDirect ?? false,
            ),
          );
        }
        continue;
      }
      final tool =
          _resolve(tools, call.name) ??
          (throw StateError(
            'No ToolCallback found for tool name: ${call.name}',
          ));
      returnDirect = (returnDirect ?? true) && tool.metadata.returnDirect;
      final arguments = call.arguments.trim().isEmpty ? '{}' : call.arguments;
      final result = await _observed(tool, call, arguments, context);
      results.add(
        ToolResultPart(
          id: call.id,
          name: call.name,
          result: result,
        ),
      );
    }
    return ToolExecutionResult(
      _history(prompt.messages, message, results),
      returnDirect: (returnDirect ?? false) && !denied,
    );
  }

  // The call in an observation, when the registry observes.
  Future<String> _observed(
    ToolCallback tool,
    ToolCallPart call,
    String arguments,
    ToolContext context,
  ) {
    final observation = observationRegistry.observation(
      observationConvention.name,
    );
    if (observation.isNoop) {
      return _run(tool, arguments, context);
    }
    final observed = ToolCallingObservationContext(
      tool.definition,
      toolMetadata: tool.metadata,
      toolCallId: call.id,
      toolCallArguments: arguments,
    );
    return AiObservations.run(
      observation,
      observationConvention,
      observed,
      () async {
        final outcome = await _run(tool, arguments, context);
        observed.toolCallResult = outcome;
        return outcome;
      },
      filter: observationFilter,
    );
  }

  // The tool's result, or the processed failure (text for the model, not
  // marked as an error, as Spring AI's ToolResponse).
  Future<String> _run(
    ToolCallback tool,
    String arguments,
    ToolContext context,
  ) async {
    try {
      return await tool.call(arguments, context);
    } on Object catch (error, stackTrace) {
      final failure = error is ToolExecutionException
          ? error
          : ToolExecutionException(tool.definition, error, stackTrace);
      return exceptionProcessor.process(failure);
    }
  }

  // The prompt's messages (without the reply, when it ends with it), the
  // reply, and the results.
  static List<Message> _history(
    List<Message> messages,
    AssistantMessage reply,
    List<ToolResultPart> results,
  ) {
    final previous = switch (messages.lastOrNull) {
      final AssistantMessage last when _sameCalls(last, reply) =>
        messages.sublist(0, messages.length - 1),
      _ => messages,
    };
    return [...previous, reply, ToolResponseMessage(results)];
  }

  static bool _sameCalls(AssistantMessage a, AssistantMessage b) {
    final (x, y) = (a.toolCalls, b.toolCalls);
    if (x.length != y.length) {
      return false;
    }
    for (var i = 0; i < x.length; i++) {
      if (x[i].id != y[i].id ||
          x[i].name != y[i].name ||
          x[i].arguments != y[i].arguments) {
        return false;
      }
    }
    return true;
  }

  void _checkDecisions(
    ToolCallDecisions decisions,
    List<ToolCallPart> calls,
    List<String> keys,
    List<ToolCallback> tools,
  ) {
    for (final decision in decisions.decisions) {
      if (!keys.contains(decision.toolCallId)) {
        throw ArgumentError(
          "No tool call has the key '${decision.toolCallId}'; the reply's "
          'tool call keys: $keys',
        );
      }
    }
    final missing = [
      for (final key in keys)
        if (decisions.decisionOn(key) == null) key,
    ];
    if (missing.isNotEmpty) {
      throw ArgumentError(
        'Every tool call of the reply needs a decision; missing: $missing',
      );
    }
    for (final (i, call) in calls.indexed) {
      final decision = decisions.decisionOn(keys[i]);
      if (decision != null &&
          decision.allowed &&
          _find(tools, call.name) == null) {
        throw ArgumentError(
          "The prompt does not carry the tool '${call.name}' of the allowed "
          "call '${keys[i]}'; an allowed call runs only with a tool of the "
          'prompt',
        );
      }
    }
  }

  ToolCallback? _resolve(List<ToolCallback> tools, String name) =>
      _find(tools, name) ??
      (resolutionFallbackEnabled ? resolver?.resolve(name) : null);

  static ToolCallback? _find(List<ToolCallback> tools, String name) {
    for (final tool in tools) {
      if (tool.definition.name == name) {
        return tool;
      }
    }
    return null;
  }

  // The results of each tool since the last user message.
  Map<String, int> _callsThisTurn(List<Message> messages) {
    final counts = <String, int>{};
    for (final message in messages.reversed) {
      if (message is UserMessage) {
        break;
      }
      if (message is ToolResponseMessage) {
        for (final response in message.responses) {
          counts[response.name] = (counts[response.name] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  // Spring AI's ToolCallLimits.check: a tool's own limit unless it is
  // excluded, then the total, which every call counts in.
  ({String? toolName, int limit, String message})? _breach(
    String name,
    int count,
    int total,
  ) {
    final perTool = maxCallsPerTool[name] ?? maxCallsPerToolDefault;
    if (!excludedTools.contains(name) && perTool != null && count > perTool) {
      return (
        toolName: name,
        limit: perTool,
        message:
            "Tool call limit ($perTool) exceeded for tool '$name'. No further "
            'calls to this tool are allowed in this turn.',
      );
    }
    final all = maxTotalToolCalls;
    if (all != null && total > all) {
      return (
        toolName: null,
        limit: all,
        message:
            'Total tool call limit ($all) exceeded for this turn. No further '
            'tool calls are allowed.',
      );
    }
    return null;
  }
}
