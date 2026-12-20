import 'dart:async';

import 'package:spring_messaging_core/src/message.dart';

/// Where messages are sent: a channel hands each to its subscribers (a
/// [SubscribableChannel]), or to whatever it stands for.
///
/// Spring (Java): `org.springframework.messaging.MessageChannel`.
abstract interface class MessageChannel {
  /// Sends [message]; `false` when the channel did not take it (an
  /// interceptor stopped it). A failure of a subscriber handling it in
  /// the call is thrown, as a `MessageDeliveryException`.
  Future<bool> send(GenericMessage<Object?> message);
}

/// Takes the messages of a channel it subscribed to.
///
/// `MethodMessageHandler` is one: subscribed to a channel, it routes each
/// message to its `@MessageMapping` handlers.
///
/// Spring (Java): `org.springframework.messaging.MessageHandler`.
abstract interface class MessageHandler {
  /// Handles [message]; what it throws is the failure of the delivery.
  FutureOr<void> handleMessage(GenericMessage<Object?> message);
}

/// A channel that hands every message to the handlers subscribed to it.
///
/// Spring (Java): `org.springframework.messaging.SubscribableChannel`.
abstract interface class SubscribableChannel implements MessageChannel {
  /// Subscribes [handler]; `false` when it already was.
  bool subscribe(MessageHandler handler);

  /// Unsubscribes [handler]; `false` when it was not subscribed.
  bool unsubscribe(MessageHandler handler);
}

/// The messages of a [SubscribableChannel] as a Dart `Stream`.
extension SubscribableChannelMessages on SubscribableChannel {
  /// The messages sent to this channel from when the stream is listened
  /// to: each listener subscribes a handler of its own (and gets every
  /// message), and cancelling unsubscribes it. A paused listener's
  /// messages wait for it.
  ///
  /// ```dart
  /// await for (final message in channel.messages) {
  ///   print(message.payload);
  /// }
  /// ```
  ///
  /// Spring (Java): `IntegrationReactiveUtils.messageChannelToFlux` of
  /// Spring Integration.
  Stream<GenericMessage<Object?>> get messages => Stream.multi((listener) {
    final handler = _StreamingHandler(listener);
    subscribe(handler);
    listener.onCancel = () {
      unsubscribe(handler);
    };
  });
}

final class _StreamingHandler implements MessageHandler {
  _StreamingHandler(this.listener);

  final MultiStreamController<GenericMessage<Object?>> listener;

  @override
  void handleMessage(GenericMessage<Object?> message) => listener.add(message);

  @override
  String toString() => "a listener of the channel's messages";
}

/// A channel whose sends run through [interceptors].
///
/// Spring (Java): `org.springframework.messaging.support.InterceptableChannel`.
abstract interface class InterceptableChannel implements MessageChannel {
  /// The interceptors, in the order their `preSend` runs; a view.
  List<ChannelInterceptor> get interceptors;

  /// Adds [interceptor] at [index], at the end by default.
  void addInterceptor(ChannelInterceptor interceptor, {int? index});

  /// Removes [interceptor]; `false` when it was not there.
  bool removeInterceptor(ChannelInterceptor interceptor);
}

/// Runs around the sends of a channel: sees each message before it is
/// sent (and may replace it, or stop it), and after.
///
/// Spring (Java): `org.springframework.messaging.support.ChannelInterceptor`.
abstract mixin class ChannelInterceptor {
  /// Before [message] is sent to [channel]: the message to send (this
  /// one, or another), or `null` to send nothing.
  FutureOr<GenericMessage<Object?>?> preSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
  ) => message;

  /// After [message] was handed to [channel]: [sent] says whether it took
  /// it.
  FutureOr<void> postSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
  ) {}

  /// After the send, whatever happened, for every interceptor whose
  /// [preSend] ran: [error] when the send failed.
  FutureOr<void> afterSendCompletion(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
    Object? error,
  ) {}
}

/// Runs around each subscriber's handling of a message of an
/// `ExecutorSubscribableChannel`, where the handler runs: in the call, or
/// in the channel's executor. Mix it in with [ChannelInterceptor].
///
/// Spring (Java):
/// `org.springframework.messaging.support.ExecutorChannelInterceptor`.
abstract mixin class ExecutorChannelInterceptor implements ChannelInterceptor {
  /// Before [handler] handles [message]: the message it gets (this one,
  /// or another), or `null` to skip this handler.
  FutureOr<GenericMessage<Object?>?> beforeHandle(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
  ) => message;

  /// After [handler] handled [message], [error] when it failed, for every
  /// interceptor whose [beforeHandle] ran.
  FutureOr<void> afterMessageHandled(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
    Object? error,
  ) {}
}
