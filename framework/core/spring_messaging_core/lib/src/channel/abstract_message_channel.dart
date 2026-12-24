import 'dart:async';

import 'package:spring_messaging_core/src/channel/channel_interceptor.dart';
import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';

/// The base of a channel: runs every send through its interceptors
/// (`preSend`, then [sendInternal], then `postSend` and
/// `afterSendCompletion`), and turns a failure into a
/// [MessageDeliveryException].
///
/// Spring (Java): `AbstractMessageChannel`, with the methods of its
/// `InterceptableChannel`: nothing here takes a channel as an
/// interceptable one, so there is no interface apart.
abstract base class AbstractMessageChannel({
  /// The channel as logs and errors name it: its bean's name, best.
  final String name = 'channel',
  List<ChannelInterceptor> interceptors = const [],
}) implements MessageChannel {
  // Replaced, never changed, so a send in progress keeps its own.
  List<ChannelInterceptor> _interceptors = List.unmodifiable(interceptors);

  /// The interceptors, in the order their `preSend` runs; the list cannot
  /// be changed, [addInterceptor] and [removeInterceptor] replace it.
  List<ChannelInterceptor> get interceptors => _interceptors;

  /// Adds [interceptor] at [index], at the end by default.
  void addInterceptor(ChannelInterceptor interceptor, {int? index}) {
    _interceptors = List.unmodifiable(
      [..._interceptors]..insert(index ?? _interceptors.length, interceptor),
    );
  }

  /// Removes [interceptor]; `false` when it was not there.
  bool removeInterceptor(ChannelInterceptor interceptor) {
    final remaining = [..._interceptors];
    final removed = remaining.remove(interceptor);
    _interceptors = List.unmodifiable(remaining);
    return removed;
  }

  @override
  Future<bool> send(GenericMessage<Object?> message) async {
    final interceptors = _interceptors;
    var current = message;
    var preSendCount = 0;
    var sent = false;
    try {
      for (final interceptor in interceptors) {
        final pending = interceptor.preSend(current, this);
        final next = pending is Future<GenericMessage<Object?>?>
            ? await pending
            : pending;
        if (next == null) {
          messagingLog.debug(
            () =>
                '$this: ${interceptor.runtimeType} stopped '
                '${describeMessage(current)}',
          );
          await _triggerAfterSendCompletion(
            interceptors,
            preSendCount,
            current,
            sent,
            null,
          );
          return false;
        }
        current = next;
        preSendCount++;
      }
      sent = await sendInternal(current);
      for (final interceptor in interceptors) {
        final pending = interceptor.postSend(
          current,
          this,
          sent,
        );
        if (pending is Future<void>) {
          await pending;
        }
      }
    } on Object catch (error, stackTrace) {
      await _triggerAfterSendCompletion(
        interceptors,
        preSendCount,
        current,
        sent,
        error,
      );
      if (error is MessagingException) {
        rethrow;
      }
      Error.throwWithStackTrace(
        MessageDeliveryException(
          '$this failed to send ${describeMessage(current)}: $error',
          failedMessage: current,
          cause: error,
        ),
        stackTrace,
      );
    }
    if (preSendCount > 0) {
      await _triggerAfterSendCompletion(
        interceptors,
        preSendCount,
        current,
        sent,
        null,
      );
    }
    return sent;
  }

  /// Sends [message], which the interceptors let through: what the
  /// channel does with it. Called by [send] only.
  Future<bool> sendInternal(GenericMessage<Object?> message);

  // A failure of an afterSendCompletion is logged, never thrown over the
  // send's own.
  Future<void> _triggerAfterSendCompletion(
    List<ChannelInterceptor> interceptors,
    int preSendCount,
    GenericMessage<Object?> message,
    bool sent,
    Object? error,
  ) async {
    for (var index = preSendCount - 1; index >= 0; index--) {
      final interceptor = interceptors[index];
      try {
        final pending = interceptor.afterSendCompletion(
          message,
          this,
          sent,
          error,
        );
        if (pending is Future<void>) {
          await pending;
        }
      } on Object catch (failure, stackTrace) {
        messagingLog.error(
          '$this: afterSendCompletion of ${interceptor.runtimeType} failed',
          error: failure,
          stackTrace: stackTrace,
        );
      }
    }
  }

  @override
  String toString() => '$runtimeType[$name]';
}
