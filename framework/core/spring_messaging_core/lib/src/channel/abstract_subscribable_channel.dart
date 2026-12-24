import 'package:spring_messaging_core/src/channel/abstract_message_channel.dart';
import 'package:spring_messaging_core/src/channel/message_handler.dart';
import 'package:spring_messaging_core/src/channel/subscribable_channel.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';

/// The base of a channel with subscribers: its `sendInternal` hands a
/// message to [subscribers].
///
/// Spring (Java):
/// `org.springframework.messaging.support.AbstractSubscribableChannel`.
abstract base class AbstractSubscribableChannel({
  super.name,
  super.interceptors,
}) extends AbstractMessageChannel implements SubscribableChannel {
  // Replaced, never changed, so a send in progress keeps its own.
  List<MessageHandler> _subscribers = const [];

  /// The subscribed handlers, in the order they subscribed.
  List<MessageHandler> get subscribers => _subscribers;

  /// Whether [handler] is subscribed.
  bool hasSubscription(MessageHandler handler) =>
      _subscribers.contains(handler);

  @override
  bool subscribe(MessageHandler handler) {
    if (_subscribers.contains(handler)) {
      return false;
    }
    _subscribers = List.unmodifiable([..._subscribers, handler]);
    messagingLog.debug(() => '$this added $handler');
    return true;
  }

  @override
  bool unsubscribe(MessageHandler handler) {
    if (!_subscribers.contains(handler)) {
      return false;
    }
    _subscribers = List.unmodifiable([
      for (final subscriber in _subscribers)
        if (subscriber != handler) subscriber,
    ]);
    messagingLog.debug(() => '$this removed $handler');
    return true;
  }
}
