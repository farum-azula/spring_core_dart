import 'dart:async';

import 'package:spring_messaging_core/src/channel/channel_interceptor.dart';
import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/channel/message_handler.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Runs around each subscriber's handling of a message of an
/// `ExecutorSubscribableChannel`, where the handler runs: in the call, or
/// in the channel's executor. Mix it in with [ChannelInterceptor].
///
/// ```dart
/// final class Timing() with ChannelInterceptor, ExecutorChannelInterceptor {
///   @override
///   void afterMessageHandled(
///     GenericMessage<Object?> message,
///     MessageChannel channel,
///     MessageHandler handler,
///     Object? error,
///   ) => log.debug('$handler is done with ${message.headers.destination}');
/// }
/// ```
///
/// Spring (Java):
/// `org.springframework.messaging.support.ExecutorChannelInterceptor`.
abstract mixin class ExecutorChannelInterceptor()
    implements ChannelInterceptor {
  /// Before [handler] handles [message]: the message it gets (this one,
  /// or another), or `null` to skip this handler.
  FutureOr<GenericMessage<Object?>?> beforeHandle(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
  ) => message;

  /// After [handler] handled [message], [error] when it failed, for every
  /// interceptor whose [beforeHandle] returned a message, the last first.
  /// The one that stopped the message, or failed, is not called.
  FutureOr<void> afterMessageHandled(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
    Object? error,
  ) {}
}
