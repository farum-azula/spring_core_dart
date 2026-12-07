import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/message_aggregator.dart';

/// Logs each request and its (whole) response at debug level, in the log
/// `spring.ai.chat.client.advisor`: what was sent and what came back,
/// prompts included, so only where that may be logged.
///
/// ```yaml
/// logging:
///   level:
///     spring.ai.chat.client.advisor: debug
/// ```
///
/// Spring AI (Java): `SimpleLoggerAdvisor` (`requestToString`,
/// `responseToString`, order 0).
final class SimpleLoggerAdvisor implements CallAdvisor, StreamAdvisor {
  /// The advisor, writing with [requestToString] and [responseToString].
  const SimpleLoggerAdvisor({
    this.requestToString = defaultRequestToString,
    this.responseToString = defaultResponseToString,
    this.order = 0,
  });

  /// The request's text.
  static String defaultRequestToString(ChatClientRequest request) =>
      '$request ${request.prompt.messages}';

  /// The response's text.
  static String defaultResponseToString(ChatResponse? response) =>
      '${response?.results.map((g) => g.output)} '
      '(${response?.metadata.usage})';

  static const _log = SpringLog('spring.ai.chat.client.advisor');

  /// How a request is written.
  final String Function(ChatClientRequest request) requestToString;

  /// How a response is written.
  final String Function(ChatResponse? response) responseToString;

  @override
  final int order;

  @override
  String get name => 'SimpleLoggerAdvisor';

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    _log.debug(() => 'request: ${requestToString(request)}');
    final response = await chain.nextCall(request);
    _log.debug(() => 'response: ${responseToString(response.chatResponse)}');
    return response;
  }

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => StreamLoop.run((loop) async {
    _log.debug(() => 'request: ${requestToString(request)}');
    final chats = <ChatResponse>[];
    await loop.forEach(chain.nextStream(request), (response) {
      if (response.chatResponse case final chat?) {
        chats.add(chat);
      }
      loop.add(response);
    });
    if (loop.cancelled) {
      return;
    }
    final whole = await MessageAggregator.aggregate(Stream.fromIterable(chats));
    _log.debug(() => 'response: ${responseToString(whole)}');
  });
}
