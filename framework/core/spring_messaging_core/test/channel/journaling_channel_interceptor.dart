import 'package:spring_messaging_core/spring_messaging_core.dart';

/// What an interceptor makes of a message: the same one, another, or
/// `null` to stop it.
typedef MessageReplacement = GenericMessage<Object?>? Function(
  GenericMessage<Object?> message,
);

/// Writes each step of a send, and of each subscriber's handling, into a
/// journal under its name.
final class JournalingChannelInterceptor(
  final String _name,
  final List<String> _journal, {
  final MessageReplacement beforeSend = _unchanged,
  final MessageReplacement beforeEachSubscriber = _unchanged,
}) with ChannelInterceptor, ExecutorChannelInterceptor {
  static GenericMessage<Object?>? _unchanged(GenericMessage<Object?> message) =>
      message;

  @override
  GenericMessage<Object?>? preSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
  ) {
    _journal.add('$_name preSend ${message.payload}');
    return beforeSend(message);
  }

  @override
  void postSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
  ) => _journal.add('$_name postSend ${message.payload}, sent: $sent');

  @override
  void afterSendCompletion(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
    Object? error,
  ) => _journal.add(
    '$_name afterSendCompletion ${message.payload}, sent: $sent, '
    'failed: ${error != null}',
  );

  @override
  GenericMessage<Object?>? beforeHandle(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
  ) {
    _journal.add('$_name beforeHandle ${message.payload}');
    return beforeEachSubscriber(message);
  }

  @override
  void afterMessageHandled(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
    Object? error,
  ) => _journal.add(
    '$_name afterMessageHandled ${message.payload}, failed: ${error != null}',
  );
}
