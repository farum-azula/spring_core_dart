import 'dart:async';

import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Runs around the sends of a channel: sees each message before it is
/// sent (and may replace it, or stop it), and after. Mix it in and
/// override what is needed.
///
/// ```dart
/// final class Stamp() with ChannelInterceptor {
///   @override
///   GenericMessage<Object?> preSend(
///     GenericMessage<Object?> message,
///     MessageChannel channel,
///   ) => message.withHeaders({'sentAt': DateTime.now()});
/// }
/// ```
///
/// Spring (Java): `org.springframework.messaging.support.ChannelInterceptor`.
/// Its `preReceive` and `postReceive` are of a channel that is polled,
/// which there is none of here.
abstract mixin class ChannelInterceptor() {
  /// Before [message] is sent to [channel]: the message to send (this
  /// one, or another), or `null` to send nothing.
  FutureOr<GenericMessage<Object?>?> preSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
  ) => message;

  /// After [message] was handed to [channel]: [sent] says whether it took
  /// it. Runs in the order of [preSend].
  FutureOr<void> postSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
  ) {}

  /// After the send, whatever happened, for every interceptor whose
  /// [preSend] returned a message, the last first: [error] when the send
  /// failed. The one that stopped the message, or failed, is not called.
  FutureOr<void> afterSendCompletion(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
    Object? error,
  ) {}
}
