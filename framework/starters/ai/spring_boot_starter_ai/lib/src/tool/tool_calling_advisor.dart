import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Ordered;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/message_aggregator.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';

/// Marks the advisor that runs a client's tool loop: a chain has one at
/// most, and a `ChatClient` adds a [ToolCallingAdvisor] when it has none.
///
/// Spring AI (Java): `ToolAdvisor` (2.0).
abstract interface class ToolAdvisor implements Advisor {}

/// Whether a model's answer asks for tools the loop runs: an answer it
/// says no to ends the loop, and on a stream its chunks go to the caller.
/// The default ([DefaultToolExecutionEligibilityChecker]) says yes to an
/// answer with whole tool calls; the application's bean replaces it.
///
/// Spring AI (Java): `ToolExecutionEligibilityChecker`.
abstract interface class ToolExecutionEligibilityChecker {
  /// A checker of [test].
  const factory ToolExecutionEligibilityChecker.of(
    bool Function(ChatResponse response) test,
  ) = _FunctionEligibilityChecker;

  /// Whether the loop runs the tool calls of [response].
  bool isToolCallResponse(ChatResponse? response);
}

/// Yes to an answer with whole tool calls (a streamed call's argument
/// deltas are none), unless it was cut at the token limit
/// ([FinishReasonCategory.truncated]): the last of its calls may be cut
/// too, its arguments half written, so the answer goes to the caller as
/// it is.
///
/// Spring AI (Java): `DefaultToolExecutionEligibilityChecker` (which runs
/// the calls of a cut answer too).
final class DefaultToolExecutionEligibilityChecker
    implements ToolExecutionEligibilityChecker {
  /// The checker.
  const DefaultToolExecutionEligibilityChecker();

  @override
  bool isToolCallResponse(ChatResponse? response) =>
      response != null &&
      response.results.any(
        (generation) =>
            generation.output.hasToolCalls &&
            generation.metadata.category != FinishReasonCategory.truncated,
      );
}

final class _FunctionEligibilityChecker
    implements ToolExecutionEligibilityChecker {
  const _FunctionEligibilityChecker(this._test);

  final bool Function(ChatResponse response) _test;

  @override
  bool isToolCallResponse(ChatResponse? response) =>
      response != null && _test(response);
}

/// The tool loop of a `ChatClient` call: while the model answers with tool
/// calls, it runs them ([ToolCallingManager]) and asks the model again
/// with their results, through the advisors after it; the answer is the
/// model's last, with the usage of every round added up.
///
/// - A round whose tools are all `returnDirect` ends the loop: their
///   results are the answer ([ToolExecutionResult.buildGenerations]).
/// - A reply with a call that needs a person's confirmation ends the loop
///   unrun: its response metadata holds the keys of the waiting calls
///   ([ToolCallDecisions.awaitingDecision]); the application runs the
///   reply with its decisions through
///   `ToolCallingManager.executeToolCalls(prompt, reply, decisions)` and
///   asks again with the results.
/// - A limit reached ends the loop with an answer whose finish reason is
///   [ToolCallLimitExceededException.finishReason].
///
/// A `ChatClient` registers one by itself, on the context's
/// `ToolCallingManager`; its place is [defaultOrder], so advisors with a
/// higher order (inside the loop) see every round, those with a lower one
/// the whole loop. A subclass changes a round by its hooks
/// ([doInitializeLoop], [doBeforeCall], [doAfterCall], [doFinalizeLoop]
/// and the stream ones), as `ToolSearchToolCallingAdvisor` does.
///
/// Spring AI (Java): `ToolCallingAdvisor` (2.0; the tool loop is no longer
/// in the models).
class ToolCallingAdvisor implements CallAdvisor, StreamAdvisor, ToolAdvisor {
  /// The loop running the calls with [manager], at [order]; without
  /// [conversationHistoryEnabled] each round sends only the system message
  /// and the last results (for a memory advisor inside the loop that keeps
  /// the rest).
  const ToolCallingAdvisor({
    this.manager = const DefaultToolCallingManager(),
    this.order = defaultOrder,
    this.conversationHistoryEnabled = true,
    this.eligibilityChecker = const DefaultToolExecutionEligibilityChecker(),
  });

  /// The default place: `Ordered.highestPrecedence + 300`.
  static const int defaultOrder = Ordered.highestPrecedence + 300;

  /// What runs the calls.
  final ToolCallingManager manager;

  @override
  final int order;

  /// Whether each round sends the whole conversation.
  final bool conversationHistoryEnabled;

  /// Whether an answer's tool calls are run.
  final ToolExecutionEligibilityChecker eligibilityChecker;

  @override
  String get name => 'Tool Calling Advisor';

  /// This advisor with [enabled] as its [conversationHistoryEnabled] (a
  /// `ChatClient` turns it off when a memory advisor runs inside the
  /// loop); a subclass returns its own kind.
  ///
  /// Spring AI (Java): `ToolCallingAdvisor.Builder`'s `copy()` and
  /// `conversationHistoryEnabled(boolean)`.
  ToolCallingAdvisor withConversationHistory({required bool enabled}) =>
      enabled == conversationHistoryEnabled
      ? this
      : ToolCallingAdvisor(
          manager: manager,
          order: order,
          conversationHistoryEnabled: enabled,
          eligibilityChecker: eligibilityChecker,
        );

  bool _isToolCall(ChatResponse? response) =>
      eligibilityChecker.isToolCallResponse(response);

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    final initialized = await doInitializeLoop(request, chain);
    var options = initialized.prompt.options;
    var instructions = initialized.prompt.messages;
    var fullTurnHistory = instructions;
    var usage = Usage.empty;
    ChatClientResponse response;
    while (true) {
      final round = await doBeforeCall(
        ChatClientRequest(
          Prompt(instructions, options: options),
          context: initialized.context,
        ),
        chain,
      );
      options = round.prompt.options;
      response = await doAfterCall(
        await chain.copy(this).nextCall(round),
        chain,
      );
      final chat = response.chatResponse;
      usage = usage + (chat?.metadata.usage ?? Usage.empty);
      if (chat == null || !_isToolCall(chat)) {
        break;
      }
      final ToolExecutionResult result;
      try {
        result = await manager.executeToolCalls(
          Prompt(fullTurnHistory, options: options),
          chat,
        );
      } on ToolCallLimitExceededException catch (limit) {
        response = response.copyWith(
          chatResponse: _withResults(chat, [limit.buildGeneration()]),
        );
        break;
      } on ToolCallConfirmationRequiredException catch (waiting) {
        response = response.copyWith(
          chatResponse: _awaiting(chat, waiting.toolCallIds),
        );
        break;
      }
      fullTurnHistory = result.conversationHistory;
      if (result.returnDirect) {
        response = response.copyWith(
          chatResponse: _withResults(
            chat,
            ToolExecutionResult.buildGenerations(result),
          ),
        );
        break;
      }
      instructions = doGetNextInstructionsForToolCall(round, response, result);
    }
    return await doFinalizeLoop(_withUsage(response, usage), chain);
  }

  /// The streamed loop: the chunks the loop does not run go to the
  /// caller as they come. A caller that cancels cancels the model's stream
  /// of the round at once, and no other round starts.
  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => StreamLoop.run((loop) => _streamLoop(request, chain, loop));

  Future<void> _streamLoop(
    ChatClientRequest request,
    StreamAdvisorChain chain,
    StreamLoop<ChatClientResponse> loop,
  ) async {
    final initialized = await doInitializeLoopStream(request, chain);
    var options = initialized.prompt.options;
    var instructions = initialized.prompt.messages;
    var fullTurnHistory = instructions;
    var usage = Usage.empty;
    while (!loop.cancelled) {
      final round = await doBeforeStream(
        ChatClientRequest(
          Prompt(instructions, options: options),
          context: initialized.context,
        ),
        chain,
      );
      if (loop.cancelled) {
        return;
      }
      options = round.prompt.options;
      final chats = <ChatResponse>[];
      var context = round.context;
      await loop.forEach(chain.copy(this).nextStream(round), (chunk) {
        context = chunk.context;
        if (chunk.chatResponse case final chat?) {
          chats.add(chat);
          // The calls the loop runs are its business, not the caller's: a
          // chunk the eligibility checker says the loop runs is not
          // given; any other is (a call's argument deltas, the calls a
          // checker leaves to the caller), as Spring AI's filter.
          if (!_isToolCall(chat)) {
            loop.add(chunk);
          }
        }
      });
      if (loop.cancelled) {
        return;
      }
      final aggregated = await doAfterStream(
        ChatClientResponse(
          await MessageAggregator.aggregate(Stream.fromIterable(chats)),
          context: context,
        ),
        chain,
      );
      // A cancel while the round was aggregated: no tool runs.
      if (loop.cancelled) {
        return;
      }
      final chat = aggregated.chatResponse!;
      final roundUsage = chat.metadata.usage;
      usage = usage + roundUsage;
      if (!_isToolCall(chat)) {
        if (usage.totalTokens != roundUsage.totalTokens) {
          loop.add(
            ChatClientResponse(
              ChatResponse(const [], metadata: chat.metadata.withUsage(usage)),
              context: context,
            ),
          );
        }
        await loop.forEach(
          doFinalizeLoopStream(const Stream.empty(), chain),
          loop.add,
        );
        return;
      }
      final ToolExecutionResult result;
      try {
        result = await manager.executeToolCalls(
          Prompt(fullTurnHistory, options: options),
          chat,
        );
      } on ToolCallLimitExceededException catch (limit) {
        loop.add(
          _withUsage(
            aggregated.copyWith(
              chatResponse: _withResults(chat, [limit.buildGeneration()]),
            ),
            usage,
          ),
        );
        return;
      } on ToolCallConfirmationRequiredException catch (waiting) {
        await loop.forEach(
          doFinalizeLoopStream(
            Stream.value(
              _withUsage(
                aggregated.copyWith(
                  chatResponse: _pausedChunk(chat, waiting.toolCallIds),
                ),
                usage,
              ),
            ),
            chain,
          ),
          loop.add,
        );
        return;
      }
      if (result.returnDirect) {
        loop.add(
          _withUsage(
            aggregated.copyWith(
              chatResponse: _withResults(
                chat,
                ToolExecutionResult.buildGenerations(result),
              ),
            ),
            usage,
          ),
        );
        return;
      }
      instructions = doGetNextInstructionsForToolCallStream(
        round,
        aggregated,
        result,
      );
      fullTurnHistory = result.conversationHistory;
    }
  }

  /// The request before the loop; the request itself unless a subclass
  /// changes it (once a call).
  FutureOr<ChatClientRequest> doInitializeLoop(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) => request;

  /// A round's request before the model is asked.
  FutureOr<ChatClientRequest> doBeforeCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) => request;

  /// A round's response after the model answered.
  FutureOr<ChatClientResponse> doAfterCall(
    ChatClientResponse response,
    CallAdvisorChain chain,
  ) => response;

  /// The loop's answer.
  FutureOr<ChatClientResponse> doFinalizeLoop(
    ChatClientResponse response,
    CallAdvisorChain chain,
  ) => response;

  /// The messages of the next round: the whole conversation, or (without
  /// [conversationHistoryEnabled]) the system message and the results.
  List<Message> doGetNextInstructionsForToolCall(
    ChatClientRequest request,
    ChatClientResponse response,
    ToolExecutionResult result,
  ) => _nextInstructions(request, result);

  /// The stream's request before the loop.
  FutureOr<ChatClientRequest> doInitializeLoopStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => request;

  /// A streamed round's request before the model is asked.
  FutureOr<ChatClientRequest> doBeforeStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => request;

  /// A streamed round's whole response.
  FutureOr<ChatClientResponse> doAfterStream(
    ChatClientResponse response,
    StreamAdvisorChain chain,
  ) => response;

  /// The last chunks of the stream.
  Stream<ChatClientResponse> doFinalizeLoopStream(
    Stream<ChatClientResponse> responses,
    StreamAdvisorChain chain,
  ) => responses;

  /// The messages of the next streamed round.
  List<Message> doGetNextInstructionsForToolCallStream(
    ChatClientRequest request,
    ChatClientResponse response,
    ToolExecutionResult result,
  ) => _nextInstructions(request, result);

  List<Message> _nextInstructions(
    ChatClientRequest request,
    ToolExecutionResult result,
  ) {
    final history = result.conversationHistory;
    if (conversationHistoryEnabled || history.isEmpty) {
      return history;
    }
    return [?request.prompt.systemMessage, history.last];
  }

  static ChatResponse _withResults(
    ChatResponse chat,
    List<Generation> results,
  ) => ChatResponse(results, metadata: chat.metadata);

  static ChatResponse _awaiting(ChatResponse chat, List<String> ids) =>
      ChatResponse(
        chat.results,
        metadata: _withValues(chat.metadata, {
          ToolCallDecisions.awaitingDecisionMetadataKey: ids,
        }),
      );

  // The reply's tool calls only, with the keys waiting: the stream's last
  // chunk of a paused reply.
  static ChatResponse _pausedChunk(ChatResponse chat, List<String> ids) {
    final generation = chat.results.firstWhere((g) => g.output.hasToolCalls);
    return ChatResponse(
      [
        Generation(
          AssistantMessage(
            generation.output.toolCalls,
            metadata: generation.output.metadata,
          ),
          metadata: generation.metadata,
        ),
      ],
      metadata: _withValues(chat.metadata, {
        ToolCallDecisions.awaitingDecisionMetadataKey: ids,
      }),
    );
  }

  static ChatResponseMetadata _withValues(
    ChatResponseMetadata metadata,
    Map<String, Object?> values,
  ) => metadata.withValues(values);

  static ChatClientResponse _withUsage(
    ChatClientResponse response,
    Usage usage,
  ) => switch (response.chatResponse) {
    null => response,
    final chat => response.copyWith(
      chatResponse: ChatResponse(
        chat.results,
        metadata: chat.metadata.withUsage(usage),
      ),
    ),
  };
}
