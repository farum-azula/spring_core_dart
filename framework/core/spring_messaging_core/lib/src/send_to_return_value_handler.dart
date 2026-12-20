import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler_contracts.dart';
import 'package:spring_messaging_core/src/message.dart';
import 'package:spring_messaging_core/src/message_channel.dart';
import 'package:spring_messaging_core/src/message_converter.dart';
import 'package:spring_messaging_core/src/messaging_exception.dart';
import 'package:spring_messaging_core/src/messaging_template.dart';

/// Sends on the results of the handlers with `@SendTo` (on the method, or
/// on its class): to the message's reply channel when it has one, else to
/// each of the annotation's destinations through [messagingTemplate]. A
/// `null` result sends nothing; a message goes as it is, anything else as
/// the template's message converter writes it.
///
/// A `Stream` (of an `async*` handler) is sent element by element as they
/// come, in order, and the message is handled when the stream ends; its
/// error is the handler's failure. A `null` element sends nothing. To a
/// reply channel, the elements go one message each only when the request
/// asked for a stream (`MessageHeaders.replyStream`, set by
/// `sendAndReceiveStream`), followed by a message with
/// `MessageHeaders.replyComplete`; a reply channel that takes no more (its
/// stream was cancelled) stops the handler's stream. Any other request is
/// answered once, with all the elements as a `List`.
///
/// `MethodMessageHandler` asks it first, so an explicit `@SendTo` wins
/// over what a protocol does with a result.
///
/// Spring (Java): `SendToMethodReturnValueHandler`.
final class SendToReturnValueHandler implements MessageReturnValueHandler {
  /// The handler sending to destinations through [messagingTemplate]
  /// (`null`: only to reply channels, as the [SimpleMessageConverter]
  /// writes).
  const SendToReturnValueHandler({this.messagingTemplate});

  /// Sends to the destinations of `@SendTo`, and converts the replies.
  final GenericMessagingTemplate? messagingTemplate;

  @override
  bool supportsReturnType(MessageReturnType returnType) =>
      returnType.annotation<SendTo>() != null;

  @override
  Future<void> handleReturnValue(
    Object? value,
    MessageReturnType returnType,
    GenericMessage<Object?> message,
  ) async {
    final reply = message.headers.replyChannelValue;
    if (reply != null) {
      if (message.headers.replyStreamValue) {
        await _replyStream(value, returnType, reply);
      } else {
        await _reply(value, returnType, reply);
      }
      return;
    }
    if (value == null) {
      return;
    }
    final destinations = returnType.annotation<SendTo>()!.value;
    final template = messagingTemplate;
    if (destinations.isEmpty || template == null) {
      final none = destinations.isEmpty
          ? ' and its @SendTo names no destination'
          : '';
      throw DestinationResolutionException(
        '${returnType.endpoint.description} returned a value to send on, '
        'but the message has no reply channel$none',
      );
    }
    if (value is! Stream<Object?>) {
      await _sendTo(template, destinations, value);
      return;
    }
    await for (final element in value) {
      if (element != null) {
        await _sendTo(template, destinations, element);
      }
    }
  }

  // One reply: a stream's elements all together, as a `List` of its
  // element type.
  Future<void> _reply(
    Object? value,
    MessageReturnType returnType,
    MessageChannel reply,
  ) async {
    final Object? answer;
    if (value is Stream<Object?>) {
      answer = await value.toList();
    } else {
      answer = value;
    }
    if (answer != null) {
      await reply.send(_toMessage(answer, returnType));
    }
  }

  // A stream of replies: each element as it comes (a single value is a
  // stream of one; `null`, of none), then the end.
  Future<void> _replyStream(
    Object? value,
    MessageReturnType returnType,
    MessageChannel reply,
  ) async {
    if (value is Stream<Object?>) {
      await for (final element in value) {
        if (element == null) {
          continue;
        }
        final taken = await reply.send(_toMessage(element, returnType));
        if (!taken) {
          return;
        }
      }
    } else if (value != null) {
      final taken = await reply.send(_toMessage(value, returnType));
      if (!taken) {
        return;
      }
    }
    await reply.send(
      GenericMessage<Object?>(null, {MessageHeaders.replyComplete: true}),
    );
  }

  Future<void> _sendTo(
    GenericMessagingTemplate template,
    List<String> destinations,
    Object value,
  ) async {
    for (final destination in destinations) {
      if (value is GenericMessage<Object?>) {
        await template.send(destination, value);
      } else {
        await template.convertAndSend(destination, value);
      }
    }
  }

  GenericMessage<Object?> _toMessage(
    Object value,
    MessageReturnType returnType,
  ) {
    if (value is GenericMessage<Object?>) {
      return value;
    }
    final converter =
        messagingTemplate?.messageConverter ?? const SimpleMessageConverter();
    final message = converter.toMessage(value);
    if (message == null) {
      throw MessageConversionException(
        'No message converter writes the ${value.runtimeType} '
        '${returnType.endpoint.description} returned',
      );
    }
    return message;
  }
}
