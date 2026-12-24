import 'dart:async';

import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/message/error_message.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';
import 'package:spring_messaging_core/src/template/request_failure.dart';

/// The channel the replies of one stream request come on: each message is
/// an element, an [ErrorMessage] the failure of the stream, the message
/// that ends the replies its end. A message after the end (or after the
/// request stopped waiting) is late; one after the stream was cancelled
/// is not taken, which stops the handler's stream at its next element. A
/// failure of the handler that is not taken is left to its sender to
/// report, as a channel with an executor does. The request is sent, by
/// `_sendRequest`, when the stream is first listened to.
final class StreamReplyChannel(
  final String _destination,
  final GenericMessage<Object?> _request,
  final Future<void> Function(StreamReplyChannel replyChannel) _sendRequest, {

  /// Whether a late reply fails its sender (else it is logged and
  /// dropped).
  required final bool throwExceptionOnLateReply,
}) implements MessageChannel {
  late final StreamController<GenericMessage<Object?>> _replies =
      StreamController(
        onListen: _sendRequestOnce,
        onCancel: () => _cancelled = true,
      );

  bool _cancelled = false;

  bool _stoppedWaiting = false;

  /// The replies, as they come.
  Stream<GenericMessage<Object?>> get replies => _replies.stream;

  /// Takes no more replies: the request waited long enough for the next.
  void stopWaiting() => _stoppedWaiting = true;

  @override
  Future<bool> send(GenericMessage<Object?> message) async {
    if (_stoppedWaiting || _replies.isClosed) {
      if (throwExceptionOnLateReply) {
        throw MessageDeliveryException(
          'A reply from $_destination came after its stream ended',
          failedMessage: message,
        );
      }
      if (message is! ErrorMessage) {
        messagingLog.warning('A late reply from $_destination was dropped');
      }
      return false;
    }
    if (_cancelled) {
      messagingLog.debug(
        () => 'The replies from $_destination were cancelled',
      );
      return false;
    }
    if (message is ErrorMessage) {
      _fail(
        requestFailureOf(
          message,
          _destination,
          _request,
        ),
        message.stackTrace,
      );
    } else if (message.headers.endsReplyStream) {
      unawaited(_replies.close());
    } else {
      _replies.add(message);
    }
    return true;
  }

  Future<void> _sendRequestOnce() async {
    try {
      await _sendRequest(this);
    } on Object catch (error, stackTrace) {
      _fail(error, stackTrace);
    }
  }

  void _fail(Object error, StackTrace? stackTrace) {
    if (_stoppedWaiting || _cancelled || _replies.isClosed) {
      messagingLog.warning(
        'The request to $_destination failed after its replies ended',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    _replies.addError(error, stackTrace);
    unawaited(_replies.close());
  }

  @override
  String toString() => 'the reply channel of a stream request to $_destination';
}
