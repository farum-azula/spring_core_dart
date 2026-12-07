import 'package:spring_boot_dart/spring_boot_dart.dart' show Ordered;
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';

/// Something a `ChatClient` call goes through on its way to the model and
/// back: memory that adds the conversation, retrieval that adds documents,
/// the tool loop, a guard, a logger.
///
/// Advisors run in [order], the lowest first on the way in and last on the
/// way out, like aspects around the model. One that implements both
/// [CallAdvisor] and [StreamAdvisor] serves both kinds of call.
///
/// Spring AI (Java): `Advisor` (`getName()`, `getOrder()`).
abstract interface class Advisor implements Ordered {
  /// The advisor's name, for logs and observations.
  String get name;
}

/// An advisor that keeps the conversation (a session's memory): a
/// `ChatClient` whose tool loop it runs inside (a higher order) leaves the
/// loop's own history to it, so each round is kept.
///
/// Spring AI (Java): `MemoryAdvisor`.
abstract interface class MemoryAdvisor implements Advisor {}

/// An advisor of a whole call: sees the request, passes it on with
/// [CallAdvisorChain.nextCall] (or answers itself), sees the response.
///
/// ```dart
/// final class TimingAdvisor implements CallAdvisor {
///   static const _log = SpringLog('notes.timing');
///
///   @override
///   Future<ChatClientResponse> adviseCall(
///     ChatClientRequest request,
///     CallAdvisorChain chain,
///   ) async {
///     final started = DateTime.now();
///     final response = await chain.nextCall(request);
///     final took = DateTime.now().difference(started);
///     _log.info('The model answered in $took');
///     return response;
///   }
///
///   @override
///   String get name => 'Timing';
///
///   @override
///   int get order => 0;
/// }
/// ```
///
/// A client runs it with `ChatClientBuilder.defaultAdvisors` or a
/// request's `ChatClientRequestSpec.advisors`.
///
/// Spring AI (Java): `CallAdvisor`.
abstract interface class CallAdvisor implements Advisor {
  /// The response to [request], usually through [chain].
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  );
}

/// An advisor of a streamed call.
///
/// Spring AI (Java): `StreamAdvisor` (`adviseStream`, a `Flux`).
abstract interface class StreamAdvisor implements Advisor {
  /// The responses to [request], usually through [chain].
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  );
}

/// A chain of advisors, of a call or of a stream.
///
/// Spring AI (Java): `AdvisorChain`.
abstract interface class AdvisorChain {}

/// The call advisors left after the one running, and the model at the end.
///
/// Spring AI (Java): `CallAdvisorChain`.
abstract interface class CallAdvisorChain implements AdvisorChain {
  /// The response of the next advisor (or of the model) to [request].
  Future<ChatClientResponse> nextCall(ChatClientRequest request);

  /// The call advisors of the chain, in order.
  List<CallAdvisor> get callAdvisors;

  /// A new chain of the advisors after [after], for an advisor that calls
  /// the rest of the chain more than once (the tool loop, a retry).
  CallAdvisorChain copy(CallAdvisor after);
}

/// The stream advisors left after the one running, and the model at the
/// end.
///
/// Spring AI (Java): `StreamAdvisorChain`.
abstract interface class StreamAdvisorChain implements AdvisorChain {
  /// The responses of the next advisor (or of the model) to [request].
  Stream<ChatClientResponse> nextStream(ChatClientRequest request);

  /// The stream advisors of the chain, in order.
  List<StreamAdvisor> get streamAdvisors;

  /// A new chain of the advisors after [after].
  StreamAdvisorChain copy(StreamAdvisor after);
}

/// An advisor that changes the request before the model ([before]) and the
/// response after it ([after]), for both kinds of call.
///
/// On a stream, [after] runs on the responses that end it (those with a
/// finish reason), as Spring AI's; the others pass unchanged.
///
/// Spring AI (Java): `BaseAdvisor`.
abstract class BaseAdvisor implements CallAdvisor, StreamAdvisor {
  /// An advisor.
  const BaseAdvisor();

  /// The request as passed on [chain].
  ChatClientRequest before(ChatClientRequest request, AdvisorChain chain);

  /// The response as passed back from [chain].
  ChatClientResponse after(ChatClientResponse response, AdvisorChain chain);

  @override
  String get name => runtimeType.toString();

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async => after(await chain.nextCall(before(request, chain)), chain);

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => chain
      .nextStream(before(request, chain))
      .map(
        (response) => isFinish(response) ? after(response, chain) : response,
      );

  /// Whether [response] ends a stream: one of its results has a finish
  /// reason.
  ///
  /// Spring AI (Java): `AdvisorUtils.onFinishReason()`.
  static bool isFinish(ChatClientResponse response) =>
      response.chatResponse?.results.any(
        (result) => result.metadata.finishReason?.trim().isNotEmpty ?? false,
      ) ??
      false;
}
