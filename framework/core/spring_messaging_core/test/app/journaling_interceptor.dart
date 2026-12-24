import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'journal.dart';

/// Writes each step around the handlers of `InterceptedController` into
/// the journal; stops the messages whose header `stopped-by` names it.
final class JournalingInterceptor(final Journal _journal, final String _name)
    with MessageInterception
    implements MessageHandlerInterceptor {
  @override
  MessageInterception? bind(MessageEndpoint endpoint, List<String> problems) =>
      endpoint.beanName == 'interceptedController' ? this : null;

  @override
  bool preHandle(GenericMessage<Object?> message) {
    _journal.entries.add('$_name before');
    return message.headers['stopped-by'] != _name;
  }

  @override
  void postHandle(GenericMessage<Object?> message, Object? result) =>
      _journal.entries.add('$_name after $result');

  @override
  void afterCompletion(GenericMessage<Object?> message, Object? error) =>
      _journal.entries.add('$_name completed, error: $error');
}
