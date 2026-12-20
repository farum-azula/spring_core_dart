import 'dart:async';
import 'dart:collection';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message.dart';
import 'package:spring_messaging_core/src/message_channel.dart';
import 'package:spring_messaging_core/src/messaging_exception.dart';

const _log = SpringLog('spring.messaging');

/// The base of a channel: runs every send through its interceptors
/// (`preSend`, then [sendInternal], then `postSend` and
/// `afterSendCompletion`), and turns a failure into a
/// [MessageDeliveryException].
///
/// Spring (Java): `AbstractMessageChannel`.
abstract base class AbstractMessageChannel implements InterceptableChannel {
  /// The channel [name] (for messages), sending through [interceptors].
  AbstractMessageChannel({
    this.name = 'channel',
    List<ChannelInterceptor> interceptors = const [],
  }) : _interceptors = [...interceptors];

  /// The channel as messages name it: its bean's name, best.
  final String name;

  // Replaced, never changed, so a send in progress keeps its own.
  List<ChannelInterceptor> _interceptors;

  @override
  List<ChannelInterceptor> get interceptors =>
      UnmodifiableListView(_interceptors);

  @override
  void addInterceptor(ChannelInterceptor interceptor, {int? index}) =>
      _interceptors = [..._interceptors]
        ..insert(index ?? _interceptors.length, interceptor);

  @override
  bool removeInterceptor(ChannelInterceptor interceptor) {
    final rest = [..._interceptors];
    final removed = rest.remove(interceptor);
    _interceptors = rest;
    return removed;
  }

  @override
  Future<bool> send(GenericMessage<Object?> message) async {
    final interceptors = _interceptors;
    var current = message;
    var applied = 0;
    var sent = false;
    try {
      for (final interceptor in interceptors) {
        final next = await interceptor.preSend(current, this);
        if (next == null) {
          _log.debug(
            () => '$this: ${interceptor.runtimeType} stopped $current',
          );
          await _completed(interceptors, applied, current, false, null);
          return false;
        }
        current = next;
        applied++;
      }
      sent = await sendInternal(current);
      for (var i = applied - 1; i >= 0; i--) {
        await interceptors[i].postSend(current, this, sent);
      }
    } on Object catch (error, stackTrace) {
      await _completed(interceptors, applied, current, sent, error);
      if (error is MessagingException) {
        rethrow;
      }
      Error.throwWithStackTrace(
        MessageDeliveryException(
          'Failed to send a message to $this',
          failedMessage: current,
          cause: error,
        ),
        stackTrace,
      );
    }
    await _completed(interceptors, applied, current, sent, null);
    return sent;
  }

  /// Sends [message], which the interceptors let through: what the
  /// channel does with it. Called by [send] only.
  Future<bool> sendInternal(GenericMessage<Object?> message);

  // The afterSendCompletion of the interceptors whose preSend ran, last
  // first; their own failures are logged, never thrown over the send's.
  Future<void> _completed(
    List<ChannelInterceptor> interceptors,
    int applied,
    GenericMessage<Object?> message,
    bool sent,
    Object? error,
  ) async {
    for (var i = applied - 1; i >= 0; i--) {
      try {
        await interceptors[i].afterSendCompletion(message, this, sent, error);
      } on Object catch (failure, stackTrace) {
        _log.error(
          '$this: afterSendCompletion of ${interceptors[i].runtimeType} failed',
          error: failure,
          stackTrace: stackTrace,
        );
      }
    }
  }

  @override
  String toString() => '$runtimeType[$name]';
}

/// The base of a channel with subscribers: [sendInternal] hands a message
/// to [subscribers].
///
/// Spring (Java):
/// `org.springframework.messaging.support.AbstractSubscribableChannel`.
abstract base class AbstractSubscribableChannel extends AbstractMessageChannel
    implements SubscribableChannel {
  /// The channel [name], sending through [interceptors].
  AbstractSubscribableChannel({super.name, super.interceptors});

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
    _log.debug(() => '$this added $handler');
    return true;
  }

  @override
  bool unsubscribe(MessageHandler handler) {
    if (!_subscribers.contains(handler)) {
      return false;
    }
    _subscribers = List.unmodifiable([
      for (final subscriber in _subscribers)
        if (!identical(subscriber, handler)) subscriber,
    ]);
    _log.debug(() => '$this removed $handler');
    return true;
  }
}

/// A channel that hands each message to every subscriber: in the call to
/// `send` without an [executor] (a subscriber's failure is the send's,
/// thrown), or as a task of the [executor] each (`send` returns at once;
/// a failure goes, as an [ErrorMessage], to the message's `errorChannel`
/// header, else to the executor, which logs it).
///
/// ```dart
/// final channel = ExecutorSubscribableChannel(name: 'notes')
///   ..subscribe(messageHandler);
/// await channel.send(GenericMessage('buy milk'));
/// ```
///
/// Spring (Java):
/// `org.springframework.messaging.support.ExecutorSubscribableChannel`.
final class ExecutorSubscribableChannel extends AbstractSubscribableChannel {
  /// The channel [name], handing messages to its subscribers through
  /// [executor] (`null`: in the call), sending through [interceptors].
  ExecutorSubscribableChannel({
    this.executor,
    super.name,
    super.interceptors,
  }) {
    _executorInterceptors = _ofExecutor(interceptors);
  }

  /// Runs each subscriber's handling of a message; `null`: in the call to
  /// `send`.
  final TaskExecutor? executor;

  late List<ExecutorChannelInterceptor> _executorInterceptors;

  static List<ExecutorChannelInterceptor> _ofExecutor(
    List<ChannelInterceptor> interceptors,
  ) => List.unmodifiable(interceptors.whereType<ExecutorChannelInterceptor>());

  @override
  void addInterceptor(ChannelInterceptor interceptor, {int? index}) {
    super.addInterceptor(interceptor, index: index);
    _executorInterceptors = _ofExecutor(interceptors);
  }

  @override
  bool removeInterceptor(ChannelInterceptor interceptor) {
    final removed = super.removeInterceptor(interceptor);
    _executorInterceptors = _ofExecutor(interceptors);
    return removed;
  }

  @override
  Future<bool> sendInternal(GenericMessage<Object?> message) async {
    final executor = this.executor;
    for (final handler in subscribers) {
      if (executor == null) {
        await _handle(handler, message);
      } else {
        executor.execute(() => _handleApart(handler, message));
      }
    }
    return true;
  }

  // A subscriber's handling in the executor: its failure goes to the
  // message's error channel when it has one, else to the executor.
  Future<void> _handleApart(
    MessageHandler handler,
    GenericMessage<Object?> message,
  ) async {
    try {
      await _handle(handler, message);
    } on Object catch (error, stackTrace) {
      final errors = message.headers.errorChannelValue;
      if (errors == null) {
        rethrow;
      }
      _log.debug(() => '$this: $handler failed; the error goes to $errors');
      try {
        await errors.send(ErrorMessage(error, originalMessage: message));
      } on Object catch (failure) {
        _log.error(
          '$this: the error of $handler could not be sent to $errors',
          error: failure,
          stackTrace: stackTrace,
        );
      }
    }
  }

  Future<void> _handle(
    MessageHandler handler,
    GenericMessage<Object?> message,
  ) async {
    final interceptors = _executorInterceptors;
    var current = message;
    var applied = 0;
    try {
      for (final interceptor in interceptors) {
        final next = await interceptor.beforeHandle(current, this, handler);
        if (next == null) {
          await _handled(interceptors, applied, current, handler, null);
          return;
        }
        current = next;
        applied++;
      }
      await handler.handleMessage(current);
    } on Object catch (error, stackTrace) {
      await _handled(interceptors, applied, current, handler, error);
      if (error is MessagingException) {
        rethrow;
      }
      Error.throwWithStackTrace(
        MessageDeliveryException(
          'Failed to handle a message of $this in $handler',
          failedMessage: current,
          cause: error,
        ),
        stackTrace,
      );
    }
    await _handled(interceptors, applied, current, handler, null);
  }

  Future<void> _handled(
    List<ExecutorChannelInterceptor> interceptors,
    int applied,
    GenericMessage<Object?> message,
    MessageHandler handler,
    Object? error,
  ) async {
    for (var i = applied - 1; i >= 0; i--) {
      try {
        await interceptors[i].afterMessageHandled(
          message,
          this,
          handler,
          error,
        );
      } on Object catch (failure, stackTrace) {
        _log.error(
          '$this: afterMessageHandled of ${interceptors[i].runtimeType} '
          'failed',
          error: failure,
          stackTrace: stackTrace,
        );
      }
    }
  }
}
