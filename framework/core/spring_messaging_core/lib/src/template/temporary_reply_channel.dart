import 'dart:async';

import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/message/error_message.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';

/// The channel the reply of one request comes on: the first message it
/// takes is the reply. One that comes after the request stopped waiting,
/// or after the reply, is not taken; when it is the failure of the
/// handler (an `ErrorMessage`), reporting it is left to its sender, as a
/// channel with an executor does.
///
/// Spring (Java): `GenericMessagingTemplate.TemporaryReplyChannel`.
final class TemporaryReplyChannel(
  final String _destination, {

  /// Whether a reply that is not taken fails its sender (else it is
  /// logged and dropped).
  required final bool throwExceptionOnLateReply,
}) implements MessageChannel {
  final Completer<GenericMessage<Object?>?> _reply = Completer();

  bool _stoppedWaiting = false;

  /// The reply; `null` when none came within [timeout] (`null`: as long
  /// as it takes).
  Future<GenericMessage<Object?>?> receive(Duration? timeout) async {
    try {
      return timeout == null
          ? await _reply.future
          : await _reply.future.timeout(timeout, onTimeout: () => null);
    } finally {
      _stoppedWaiting = true;
    }
  }

  @override
  Future<bool> send(GenericMessage<Object?> message) async {
    if (!_stoppedWaiting && !_reply.isCompleted) {
      _reply.complete(message);
      return true;
    }
    final refusal = _reply.isCompleted
        ? 'A second reply from $_destination came: its request takes one'
        : 'The reply from $_destination came after its request stopped '
              'waiting';
    if (throwExceptionOnLateReply) {
      throw MessageDeliveryException(refusal, failedMessage: message);
    }
    if (message is! ErrorMessage) {
      messagingLog.warning('$refusal; it was dropped');
    }
    return false;
  }

  @override
  String toString() => 'the reply channel of a request to $_destination';
}
