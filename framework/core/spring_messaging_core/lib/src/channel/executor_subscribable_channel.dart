import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/channel/abstract_subscribable_channel.dart';
import 'package:spring_messaging_core/src/channel/channel_interceptor.dart';
import 'package:spring_messaging_core/src/channel/executor_channel_interceptor.dart';
import 'package:spring_messaging_core/src/channel/message_handler.dart';
import 'package:spring_messaging_core/src/message/error_message.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';

/// A channel that hands each message to every subscriber: in the call to
/// `send` without an [executor] (a subscriber's failure is the send's,
/// thrown), or each as a task of the [executor] (`send` returns at once;
/// a failure goes, as an [ErrorMessage], to the error channel of the
/// message). A failure that has no error channel, or one its error
/// channel does not take, is written to the log by the channel: the task
/// of the executor never fails, so no executor has to catch it.
///
/// ```dart
/// final channel = ExecutorSubscribableChannel(name: 'notes')
///   ..subscribe(messageHandler);
/// await channel.send(GenericMessage('buy milk'));
/// ```
///
/// Spring (Java):
/// `org.springframework.messaging.support.ExecutorSubscribableChannel`.
final class ExecutorSubscribableChannel({
  /// Runs each subscriber's handling of a message; `null`: in the call to
  /// `send`.
  final TaskExecutor? executor,
  super.name,
  super.interceptors,
}) extends AbstractSubscribableChannel {
  List<ExecutorChannelInterceptor> _executorInterceptors =
      _executorInterceptorsOf(interceptors);

  static List<ExecutorChannelInterceptor> _executorInterceptorsOf(
    List<ChannelInterceptor> interceptors,
  ) => List.unmodifiable(interceptors.whereType<ExecutorChannelInterceptor>());

  @override
  void addInterceptor(ChannelInterceptor interceptor, {int? index}) {
    super.addInterceptor(interceptor, index: index);
    _executorInterceptors = _executorInterceptorsOf(interceptors);
  }

  @override
  bool removeInterceptor(ChannelInterceptor interceptor) {
    final removed = super.removeInterceptor(interceptor);
    _executorInterceptors = _executorInterceptorsOf(interceptors);
    return removed;
  }

  @override
  Future<bool> sendInternal(GenericMessage<Object?> message) async {
    final executor = this.executor;
    for (final handler in subscribers) {
      if (executor == null) {
        await _handle(handler, message);
      } else {
        executor.execute(() => _handleInExecutor(handler, message));
      }
    }
    return true;
  }

  // Never fails. The failure of a subscriber goes to the error channel of
  // the message; without one, or when that channel does not take it, the
  // failure is logged, with its own stack trace.
  Future<void> _handleInExecutor(
    MessageHandler handler,
    GenericMessage<Object?> message,
  ) async {
    try {
      await _handle(handler, message);
    } on Object catch (error, stackTrace) {
      final errorChannel = message.headers.errorChannel;
      var outcome = 'failed';
      if (errorChannel != null) {
        try {
          final taken = await errorChannel.send(
            ErrorMessage(
              error,
              originalMessage: message,
              stackTrace: stackTrace,
            ),
          );
          if (taken) {
            return;
          }
          outcome = 'failed, and $errorChannel did not take the error';
        } on Object catch (refusal) {
          outcome =
              'failed, and $errorChannel failed to take the error: $refusal';
        }
      }
      messagingLog.error(
        '$this: $handler $outcome',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _handle(
    MessageHandler handler,
    GenericMessage<Object?> message,
  ) async {
    final interceptors = _executorInterceptors;
    var current = message;
    var beforeHandleCount = 0;
    try {
      for (final interceptor in interceptors) {
        final pending = interceptor.beforeHandle(
          current,
          this,
          handler,
        );
        final next = pending is Future<GenericMessage<Object?>?>
            ? await pending
            : pending;
        if (next == null) {
          await _triggerAfterMessageHandled(
            interceptors,
            beforeHandleCount,
            current,
            handler,
            null,
          );
          return;
        }
        current = next;
        beforeHandleCount++;
      }
      final handled = handler.handleMessage(current);
      if (handled is Future<void>) {
        await handled;
      }
    } on Object catch (error, stackTrace) {
      await _triggerAfterMessageHandled(
        interceptors,
        beforeHandleCount,
        current,
        handler,
        error,
      );
      if (error is MessagingException) {
        rethrow;
      }
      Error.throwWithStackTrace(
        MessageDeliveryException(
          '$handler failed to handle ${describeMessage(current)} of $this: '
          '$error',
          failedMessage: current,
          cause: error,
        ),
        stackTrace,
      );
    }
    if (beforeHandleCount > 0) {
      await _triggerAfterMessageHandled(
        interceptors,
        beforeHandleCount,
        current,
        handler,
        null,
      );
    }
  }

  // A failure of an afterMessageHandled is logged, never thrown over the
  // handler's own.
  Future<void> _triggerAfterMessageHandled(
    List<ExecutorChannelInterceptor> interceptors,
    int beforeHandleCount,
    GenericMessage<Object?> message,
    MessageHandler handler,
    Object? error,
  ) async {
    for (var index = beforeHandleCount - 1; index >= 0; index--) {
      final interceptor = interceptors[index];
      try {
        final pending = interceptor.afterMessageHandled(
          message,
          this,
          handler,
          error,
        );
        if (pending is Future<void>) {
          await pending;
        }
      } on Object catch (failure, stackTrace) {
        messagingLog.error(
          '$this: afterMessageHandled of ${interceptor.runtimeType} failed',
          error: failure,
          stackTrace: stackTrace,
        );
      }
    }
  }
}
