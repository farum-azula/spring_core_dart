import 'dart:async';

import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/channel/message_handler.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// A channel that hands every message to the handlers subscribed to it.
///
/// Spring (Java): `org.springframework.messaging.SubscribableChannel`.
abstract interface class SubscribableChannel() implements MessageChannel {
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
  ///   log.info(message.payload);
  /// }
  /// ```
  ///
  /// Spring (Java): `IntegrationReactiveUtils.messageChannelToFlux` of
  /// Spring Integration.
  Stream<GenericMessage<Object?>> get messages => Stream.multi((listener) {
    final subscriber = _StreamSubscriber(listener);
    subscribe(subscriber);
    listener.onCancel = () {
      unsubscribe(subscriber);
    };
  });
}

final class _StreamSubscriber(
  final MultiStreamController<GenericMessage<Object?>> _listener,
) implements MessageHandler {
  @override
  void handleMessage(GenericMessage<Object?> message) => _listener.add(message);

  @override
  String toString() => "a listener of the channel's messages";
}
