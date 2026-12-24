import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/converter/simple_message_converter.dart';
import 'package:spring_messaging_core/src/message/error_message.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/message_headers.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';
import 'package:spring_messaging_core/src/template/destination_resolver.dart';
import 'package:spring_messaging_core/src/template/message_post_processor.dart';
import 'package:spring_messaging_core/src/template/message_request_reply_operations.dart';
import 'package:spring_messaging_core/src/template/message_sending_operations.dart';
import 'package:spring_messaging_core/src/template/request_failure.dart';
import 'package:spring_messaging_core/src/template/stream_reply_channel.dart';
import 'package:spring_messaging_core/src/template/temporary_reply_channel.dart';

/// Sends messages to channels by their names: the [destinationResolver]
/// finds the channel, and the message goes with the name as its
/// destination, which the `@MessageMapping()` methods subscribed to the
/// channel are routed by. Values are converted by the [messageConverter];
/// `null` goes as a message without a payload, and a `Stream` as it is
/// (its elements are converted where they are read).
///
/// A request waits [receiveTimeout] for its reply, on a channel of its
/// own that is the reply channel and the error channel of the request; a
/// stream request waits as long for each element, and ends quietly when
/// one is late. The wait starts when the send returns: a channel that
/// handles in the call returns when its handler is done, so the timeout
/// bounds a reply that comes later (from an executor, or from another
/// system), not the handler itself. A failure of the handler is thrown
/// where the request waits.
///
/// A reply is read by the [messageConverter]: text may be the JSON of
/// the type asked for. One the converter does not read is taken as it is
/// when it already is of that type (a handler answered with the value
/// itself).
///
/// ```dart
/// final template = GenericMessagingTemplate.forChannel(channel);
/// await template.convertAndSend('notes/add', 'buy milk');
/// final count = await template.convertSendAndReceive<int>(
///   'notes/count',
///   null,
/// );
/// await for (final note in template.convertSendAndReceiveStream<String>(
///   'notes/all',
///   null,
/// )) {
///   log.info(note);
/// }
/// ```
///
/// Spring (Java):
/// `org.springframework.messaging.core.GenericMessagingTemplate`.
/// Three things differ. A destination is a name only: a channel at hand is
/// sent to directly. A request waits 30 seconds by default, where Spring's
/// waits for ever. And a reply that does not convert to the type asked
/// for is a `MessageConversionException` (with what the converter threw
/// as its cause), where Spring's is `null`: here `null` already says that
/// no reply came.
final class GenericMessagingTemplate({
  /// Finds the channel of a destination's name.
  required final DestinationResolver destinationResolver,

  /// Converts the values sent and the replies received.
  final MessageConverter messageConverter = const SimpleMessageConverter(),

  /// How long a request waits for its reply; `null`: as long as it takes.
  final Duration? receiveTimeout = const Duration(seconds: 30),

  /// Whether a reply that comes after its request stopped waiting fails
  /// its sender (else it is logged and dropped).
  final bool throwExceptionOnLateReply = false,
}) implements MessageSendingOperations, MessageRequestReplyOperations {
  /// The template of one [channel]: every destination is a name the
  /// subscribers of the channel route by.
  new forChannel(
    MessageChannel channel, {
    MessageConverter messageConverter = const SimpleMessageConverter(),
    Duration? receiveTimeout = const Duration(seconds: 30),
    bool throwExceptionOnLateReply = false,
  }) : this(
         destinationResolver: _SingleChannelResolver(channel),
         messageConverter: messageConverter,
         receiveTimeout: receiveTimeout,
         throwExceptionOnLateReply: throwExceptionOnLateReply,
       );

  @override
  Future<void> send(String destination, GenericMessage<Object?> message) =>
      _send(destination, message);

  @override
  Future<void> convertAndSend(
    String destination,
    Object? payload, {
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  }) async {
    await _send(
      destination,
      _toMessage(
        payload,
        headers,
        postProcessor,
      ),
    );
  }

  @override
  Future<GenericMessage<Object?>?> sendAndReceive(
    String destination,
    GenericMessage<Object?> request,
  ) async {
    final replyChannel = TemporaryReplyChannel(
      destination,
      throwExceptionOnLateReply: throwExceptionOnLateReply,
    );
    await _send(
      destination,
      request,
      {
        MessageHeaders.replyChannelHeader: replyChannel,
        MessageHeaders.errorChannelHeader: replyChannel,
        // One reply is asked for, whatever the request was forwarded with.
        MessageHeaders.expectsReplyStreamHeader: null,
      },
    );
    final reply = await replyChannel.receive(receiveTimeout);
    if (reply == null) {
      messagingLog.debug(
        () => 'No reply from $destination in $receiveTimeout',
      );
      return null;
    }
    if (reply is ErrorMessage) {
      Error.throwWithStackTrace(
        requestFailureOf(
          reply,
          destination,
          request,
        ),
        reply.stackTrace ?? StackTrace.current,
      );
    }
    return _withChannelsOf(request, reply);
  }

  @override
  Future<T?> convertSendAndReceive<T>(
    String destination,
    Object? request, {
    TypeInfo<T>? targetType,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  }) async {
    final reply = await sendAndReceive(
      destination,
      _toMessage(
        request,
        headers,
        postProcessor,
      ),
    );
    return reply == null || reply.payload == null
        ? null
        : _payloadOf<T>(
            reply,
            targetType ?? ClassType<T>(),
            destination,
          );
  }

  @override
  Stream<GenericMessage<Object?>> sendAndReceiveStream(
    String destination,
    GenericMessage<Object?> request,
  ) {
    final replyChannel = StreamReplyChannel(
      destination,
      request,
      (replyChannel) => _send(
        destination,
        request,
        {
          MessageHeaders.replyChannelHeader: replyChannel,
          MessageHeaders.errorChannelHeader: replyChannel,
          MessageHeaders.expectsReplyStreamHeader: true,
        },
      ),
      throwExceptionOnLateReply: throwExceptionOnLateReply,
    );
    final replies = replyChannel.replies.map(
      (reply) => _withChannelsOf(request, reply),
    );
    final timeout = receiveTimeout;
    if (timeout == null) {
      return replies;
    }
    return replies.timeout(
      timeout,
      onTimeout: (sink) {
        messagingLog.debug(() => 'No reply from $destination in $timeout');
        replyChannel.stopWaiting();
        sink.close();
      },
    );
  }

  @override
  Stream<T> convertSendAndReceiveStream<T>(
    String destination,
    Object? request, {
    TypeInfo<T>? targetType,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  }) {
    final payloadType = targetType ?? ClassType<T>();
    final GenericMessage<Object?> message;
    try {
      message = _toMessage(
        request,
        headers,
        postProcessor,
      );
    } on Object catch (error, stackTrace) {
      return Stream.error(error, stackTrace);
    }
    return sendAndReceiveStream(destination, message)
        .where((reply) => reply.payload != null)
        .map(
          (reply) => _payloadOf<T>(
            reply,
            payloadType,
            destination,
          ),
        );
  }

  // Sends [message] to the channel of [destination], with the
  // destination and [headers] among its own.
  Future<void> _send(
    String destination,
    GenericMessage<Object?> message, [
    Map<String, Object?> headers = const {},
  ]) async {
    final channel = destinationResolver.resolveDestination(destination);
    final addressed =
        headers.isEmpty && message.headers.destination == destination
        ? message
        : message.withHeaders({
            MessageHeaders.destinationHeader: destination,
            ...headers,
          });
    if (!await channel.send(addressed)) {
      throw MessageDeliveryException(
        '$channel did not take the message to $destination',
        failedMessage: addressed,
      );
    }
  }

  GenericMessage<Object?> _toMessage(
    Object? payload,
    Map<String, Object?> headers,
    MessagePostProcessor? postProcessor,
  ) {
    final message = payload == null || payload is Stream<Object?>
        ? GenericMessage<Object?>(payload, headers)
        : _write(payload, headers);
    return postProcessor == null ? message : postProcessor(message);
  }

  GenericMessage<Object?> _write(Object payload, Map<String, Object?> headers) {
    final GenericMessage<Object?>? message;
    try {
      message = messageConverter.toMessage(payload, headers: headers);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        MessageConversionException(
          'Cannot write a payload of type ${payload.runtimeType}',
          cause: error,
        ),
        stackTrace,
      );
    }
    return message ??
        (throw MessageConversionException(
          'No message converter writes a payload of type '
          '${payload.runtimeType}',
        ));
  }

  // The payload of [reply], which has one, as [payloadType].
  T _payloadOf<T>(
    GenericMessage<Object?> reply,
    TypeInfo<T> payloadType,
    String destination,
  ) {
    final replyPayload = reply.payload;
    MessageConversionException notConverted([Object? cause]) =>
        MessageConversionException(
          'Cannot convert the reply from $destination '
          '(${replyPayload.runtimeType}) to $payloadType',
          failedMessage: reply,
          cause: cause,
        );
    final Object? read;
    try {
      read = messageConverter.fromMessage(reply, payloadType);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(notConverted(error), stackTrace);
    }
    if (read != null) {
      return read as T;
    }
    return payloadType.isInstance(replyPayload)
        ? replyPayload as T
        : throw notConverted();
  }

  // The reply with the reply and error channels of its request in place
  // of the temporary one a handler may have left in it: those the request
  // had, or none.
  static GenericMessage<Object?> _withChannelsOf(
    GenericMessage<Object?> request,
    GenericMessage<Object?> reply,
  ) {
    final replyChannel = request.headers[MessageHeaders.replyChannelHeader];
    final errorChannel = request.headers[MessageHeaders.errorChannelHeader];
    final headers = reply.headers;
    if (headers[MessageHeaders.replyChannelHeader] == replyChannel &&
        headers[MessageHeaders.errorChannelHeader] == errorChannel) {
      return reply;
    }
    return reply.withHeaders({
      MessageHeaders.replyChannelHeader: replyChannel,
      MessageHeaders.errorChannelHeader: errorChannel,
    });
  }
}

final class const _SingleChannelResolver(
  final MessageChannel _channel,
) implements DestinationResolver {
  @override
  MessageChannel resolveDestination(String name) => _channel;
}
