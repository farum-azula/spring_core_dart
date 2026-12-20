import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message.dart';
import 'package:spring_messaging_core/src/message_channel.dart';
import 'package:spring_messaging_core/src/message_converter.dart';
import 'package:spring_messaging_core/src/messaging_exception.dart';

const _log = SpringLog('spring.messaging');

/// Changes a message before it is sent: adds headers, wraps it.
///
/// Spring (Java): `org.springframework.messaging.core.MessagePostProcessor`.
typedef MessagePostProcessor = GenericMessage<Object?> Function(
  GenericMessage<Object?> message,
);

/// Finds the destination of a name.
///
/// Spring (Java): `org.springframework.messaging.core.DestinationResolver`.
abstract interface class DestinationResolver<D> {
  /// The destination [name] names; a `DestinationResolutionException`
  /// when it names none.
  D resolveDestination(String name);
}

/// The channel beans of [beanFactory], by their names.
///
/// Spring (Java): `BeanFactoryMessageChannelDestinationResolver`.
final class BeanFactoryChannelResolver
    implements DestinationResolver<MessageChannel> {
  /// The resolver of the channels of [beanFactory].
  const BeanFactoryChannelResolver(this.beanFactory);

  /// Where the channels are beans.
  final BeanFactory beanFactory;

  @override
  MessageChannel resolveDestination(String name) {
    final Object bean;
    try {
      bean = beanFactory.getBeanByName(name);
    } on Object catch (error) {
      throw DestinationResolutionException(
        'No channel bean named "$name"',
        cause: error,
      );
    }
    if (bean is! MessageChannel) {
      throw DestinationResolutionException(
        'The bean "$name" is a ${bean.runtimeType}, not a MessageChannel',
      );
    }
    return bean;
  }
}

/// Sends messages to destinations of type [D].
///
/// Spring (Java): `MessageSendingOperations`.
abstract interface class MessageSendingOperations<D> {
  /// Sends [message] to [destination].
  Future<void> send(D destination, GenericMessage<Object?> message);

  /// Sends [payload], converted to a message with [headers] (and passed
  /// through [postProcessor]), to [destination].
  Future<void> convertAndSend(
    D destination,
    Object? payload, {
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  });
}

/// Sends a request and waits for its reply.
///
/// Spring (Java):
/// `org.springframework.messaging.core.MessageRequestReplyOperations`.
abstract interface class MessageRequestReplyOperations<D> {
  /// Sends [request] to [destination] and returns its reply; `null` when
  /// none came in time.
  Future<GenericMessage<Object?>?> sendAndReceive(
    D destination,
    GenericMessage<Object?> request,
  );

  /// Sends [request], converted to a message with [headers] (and passed
  /// through [postProcessor]), to [destination], and returns the reply's
  /// payload converted to [type] (`T` by default); `null` when no reply
  /// came in time.
  Future<T?> convertSendAndReceive<T>(
    D destination,
    Object? request, {
    TypeInfo<T>? type,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  });

  /// Sends [request] to [destination] when the stream is listened to, and
  /// returns its replies as they come: the elements of the `Stream` its
  /// handler returns (a single value is a stream of one). The stream ends
  /// with the handler's, fails with its failure, and is cancelled with
  /// the handler's stream.
  Stream<GenericMessage<Object?>> sendAndReceiveStream(
    D destination,
    GenericMessage<Object?> request,
  );

  /// [sendAndReceiveStream] of [request], converted to a message with
  /// [headers] (and passed through [postProcessor]): the payloads of the
  /// replies converted to [type] (`T` by default).
  Stream<T> convertSendAndReceiveStream<T>(
    D destination,
    Object? request, {
    TypeInfo<T>? type,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  });
}

/// Sends messages to channels by their names: the [destinationResolver]
/// finds the channel, and the message goes with the name as its
/// `destination` header, which the `@MessageMapping` handlers subscribed
/// to the channel are routed by. Values are converted by the
/// [messageConverter]; `null` goes as a message without a payload
/// (Spring's messages need one), and a `Stream` as it is (its elements are
/// converted where they are read). A request waits [receiveTimeout] for
/// its reply on a channel of its own, set as its `replyChannel` and
/// `errorChannel` headers; a stream request waits as long for each
/// element, and ends quietly when one is late.
///
/// ```dart
/// final template = GenericMessagingTemplate.toChannel(channel);
/// await template.convertAndSend('notes/add', 'buy milk');
/// final count = await template.convertSendAndReceive<int>('notes/count', null);
/// await for (final note in template.convertSendAndReceiveStream<String>(
///   'notes/all',
///   null,
/// )) {
///   print(note);
/// }
/// ```
///
/// Spring (Java): `org.springframework.messaging.core.GenericMessagingTemplate`
/// (its destinations here are names only; a channel at hand is sent to
/// directly).
final class GenericMessagingTemplate
    implements
        MessageSendingOperations<String>,
        MessageRequestReplyOperations<String> {
  /// The template of the channels [destinationResolver] finds.
  GenericMessagingTemplate({
    required this.destinationResolver,
    this.messageConverter = const SimpleMessageConverter(),
    this.receiveTimeout = const Duration(seconds: 30),
    this.throwExceptionOnLateReply = false,
  });

  /// The template of one [channel], every destination a name its
  /// subscribers route by.
  GenericMessagingTemplate.toChannel(
    MessageChannel channel, {
    MessageConverter messageConverter = const SimpleMessageConverter(),
    Duration? receiveTimeout = const Duration(seconds: 30),
    bool throwExceptionOnLateReply = false,
  }) : this(
         destinationResolver: _OneChannel(channel),
         messageConverter: messageConverter,
         receiveTimeout: receiveTimeout,
         throwExceptionOnLateReply: throwExceptionOnLateReply,
       );

  /// Finds the channel of a destination's name.
  final DestinationResolver<MessageChannel> destinationResolver;

  /// Converts the values sent and the replies received.
  final MessageConverter messageConverter;

  /// How long a request waits for its reply; `null`: as long as it takes.
  final Duration? receiveTimeout;

  /// Whether a reply that comes after its request stopped waiting fails
  /// its sender (else it is logged and dropped).
  final bool throwExceptionOnLateReply;

  @override
  Future<void> send(String destination, GenericMessage<Object?> message) =>
      _send(destination, message);

  @override
  Future<void> convertAndSend(
    String destination,
    Object? payload, {
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  }) => _send(destination, _toMessage(payload, headers, postProcessor));

  @override
  Future<GenericMessage<Object?>?> sendAndReceive(
    String destination,
    GenericMessage<Object?> request,
  ) async {
    final reply = _TemporaryReplyChannel(
      destination,
      throwExceptionOnLateReply: throwExceptionOnLateReply,
    );
    final original = request.headers;
    await _send(
      destination,
      request.withHeaders({
        MessageHeaders.replyChannel: reply,
        MessageHeaders.errorChannel: reply,
      }),
    );
    final received = await reply.receive(receiveTimeout);
    if (received == null) {
      _log.debug(() => 'No reply from $destination in $receiveTimeout');
      return null;
    }
    if (received case ErrorMessage(:final payload)) {
      if (payload is MessagingException) {
        throw payload;
      }
      throw MessageDeliveryException(
        'The request to $destination failed',
        failedMessage: request,
        cause: payload,
      );
    }
    return received.withHeaders({
      MessageHeaders.replyChannel: original[MessageHeaders.replyChannel],
      MessageHeaders.errorChannel: original[MessageHeaders.errorChannel],
    });
  }

  @override
  Future<T?> convertSendAndReceive<T>(
    String destination,
    Object? request, {
    TypeInfo<T>? type,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  }) async {
    final reply = await sendAndReceive(
      destination,
      _toMessage(request, headers, postProcessor),
    );
    if (reply == null || reply.payload == null) {
      return null;
    }
    final value = _fromReply(reply, type ?? ClassType<T>(), destination);
    return value;
  }

  @override
  Stream<GenericMessage<Object?>> sendAndReceiveStream(
    String destination,
    GenericMessage<Object?> request,
  ) {
    final original = request.headers;
    final reply = _StreamReplyChannel(
      destination,
      request,
      throwExceptionOnLateReply: throwExceptionOnLateReply,
    );
    reply.onListen = () => _send(
      destination,
      request.withHeaders({
        MessageHeaders.replyChannel: reply,
        MessageHeaders.errorChannel: reply,
        MessageHeaders.replyStream: true,
      }),
    );
    final replies = reply.stream.map(
      (received) => received.withHeaders({
        MessageHeaders.replyChannel: original[MessageHeaders.replyChannel],
        MessageHeaders.errorChannel: original[MessageHeaders.errorChannel],
      }),
    );
    final timeout = receiveTimeout;
    if (timeout == null) {
      return replies;
    }
    return replies.timeout(
      timeout,
      onTimeout: (sink) {
        _log.debug(() => 'No reply from $destination in $timeout');
        reply.stopWaiting();
        sink.close();
      },
    );
  }

  @override
  Stream<T> convertSendAndReceiveStream<T>(
    String destination,
    Object? request, {
    TypeInfo<T>? type,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  }) async* {
    final target = type ?? ClassType<T>();
    final replies = sendAndReceiveStream(
      destination,
      _toMessage(request, headers, postProcessor),
    );
    await for (final reply in replies) {
      if (reply.payload != null) {
        yield _fromReply(reply, target, destination);
      }
    }
  }

  T _fromReply<T>(
    GenericMessage<Object?> reply,
    TypeInfo<T> target,
    String destination,
  ) {
    final value = messageConverter.fromMessage(reply, target);
    if (value == null) {
      throw MessageConversionException(
        'Cannot convert the reply from $destination, a '
        '${reply.payload.runtimeType}, to $target',
        failedMessage: reply,
      );
    }
    return value as T;
  }

  Future<void> _send(
    String destination,
    GenericMessage<Object?> message,
  ) async {
    final channel = destinationResolver.resolveDestination(destination);
    final addressed = message.headers.destinationValue == destination
        ? message
        : message.withHeaders({MessageHeaders.destination: destination});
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
        : messageConverter.toMessage(payload, headers: headers);
    if (message == null) {
      throw MessageConversionException(
        'No message converter writes a ${payload.runtimeType}',
      );
    }
    return postProcessor == null ? message : postProcessor(message);
  }
}

final class _OneChannel implements DestinationResolver<MessageChannel> {
  const _OneChannel(this.channel);

  final MessageChannel channel;

  @override
  MessageChannel resolveDestination(String name) => channel;
}

// The channel a request's reply comes on: the first message it takes is
// the reply; one after the request stopped waiting is late.
final class _TemporaryReplyChannel implements MessageChannel {
  _TemporaryReplyChannel(
    this.destination, {
    required this.throwExceptionOnLateReply,
  });

  final String destination;
  final bool throwExceptionOnLateReply;
  final _reply = Completer<GenericMessage<Object?>>();
  var _closed = false;

  Future<GenericMessage<Object?>?> receive(Duration? timeout) async {
    try {
      if (timeout == null) {
        return await _reply.future;
      }
      return await _reply.future
          .then<GenericMessage<Object?>?>((reply) => reply)
          .timeout(timeout, onTimeout: () => null);
    } finally {
      _closed = true;
    }
  }

  @override
  Future<bool> send(GenericMessage<Object?> message) async {
    if (_closed || _reply.isCompleted) {
      if (throwExceptionOnLateReply) {
        throw MessageDeliveryException(
          'The reply from $destination came after its request stopped '
          'waiting',
          failedMessage: message,
        );
      }
      _log.warning('A late reply from $destination was dropped');
      return false;
    }
    _reply.complete(message);
    return true;
  }

  @override
  String toString() => 'the reply channel of a request to $destination';
}

// The channel a stream request's replies come on: each message an
// element, an error message its failure, the message with the
// `replyComplete` header its end. A message after the end (or after the
// request stopped waiting) is late; one after the stream was cancelled is
// not taken, which stops the handler's stream.
final class _StreamReplyChannel implements MessageChannel {
  _StreamReplyChannel(
    this.destination,
    this.request, {
    required this.throwExceptionOnLateReply,
  }) {
    _replies = StreamController(
      onListen: _sendRequest,
      onCancel: () => _cancelled = true,
    );
  }

  final String destination;
  final GenericMessage<Object?> request;
  final bool throwExceptionOnLateReply;
  late final Future<void> Function() onListen;
  late final StreamController<GenericMessage<Object?>> _replies;
  var _cancelled = false;
  var _late = false;

  Stream<GenericMessage<Object?>> get stream => _replies.stream;

  void stopWaiting() => _late = true;

  Future<void> _sendRequest() async {
    try {
      await onListen();
    } on Object catch (error, stackTrace) {
      _fail(error, stackTrace);
    }
  }

  void _fail(Object error, [StackTrace? stackTrace]) {
    if (_late || _cancelled || _replies.isClosed) {
      _log.warning(
        'The request to $destination failed after its replies ended',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    _replies.addError(error, stackTrace);
    unawaited(_replies.close());
  }

  @override
  Future<bool> send(GenericMessage<Object?> message) async {
    if (_late || _replies.isClosed) {
      if (throwExceptionOnLateReply) {
        throw MessageDeliveryException(
          'A reply from $destination came after its stream ended',
          failedMessage: message,
        );
      }
      _log.warning('A late reply from $destination was dropped');
      return false;
    }
    if (_cancelled) {
      _log.debug(() => 'The replies from $destination were cancelled');
      return false;
    }
    if (message case ErrorMessage(:final payload)) {
      _fail(
        payload is MessagingException
            ? payload
            : MessageDeliveryException(
                'The request to $destination failed',
                failedMessage: request,
                cause: payload,
              ),
      );
      return true;
    }
    if (message.headers.replyCompleteValue) {
      unawaited(_replies.close());
      return true;
    }
    _replies.add(message);
    return true;
  }

  @override
  String toString() => 'the reply channel of a stream request to $destination';
}
