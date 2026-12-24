import 'dart:async';

import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/converter/simple_message_converter.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_type.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_value_handler.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/message_headers.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/template/generic_messaging_template.dart';

/// Sends on the results of the endpoints with `@SendTo()` (on the method,
/// or on its class): to the reply channel of the message when it has one,
/// else to each destination of the annotation through the
/// [messagingTemplate]. A message goes as it is, anything else as the
/// template's message converter writes it. A `null` result sends nothing
/// to a destination, and answers a request at once, with a message
/// without a payload.
///
/// A `Stream` (of an `async*` handler) is sent element by element as they
/// come, in order, and the message is handled when the stream ends; its
/// error is the handler's failure. A `null` element sends nothing. To a
/// reply channel, the elements go one message each only when the request
/// asked for a stream (`sendAndReceiveStream`), followed by the message
/// that ends it; a reply channel that takes no more (its stream was
/// cancelled) stops the handler's stream. Any other request is answered
/// once, with all the elements as a `List`.
///
/// `MethodMessageHandler` asks it first, so an explicit `@SendTo()` wins
/// over what a protocol does with a result.
///
/// Spring (Java): `SendToMethodReturnValueHandler`. Spring's sends nothing
/// for a `null` result, and the request waits out its timeout; here a
/// `null` is the answer, so the request ends at once.
final class const SendToReturnValueHandler({
  /// Sends to the destinations of `@SendTo()`, and converts the replies;
  /// `null`: only to reply channels, as the `SimpleMessageConverter`
  /// writes.
  final GenericMessagingTemplate? messagingTemplate,
}) implements MessageReturnValueHandler {
  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) {
    final sendTo = returnType.annotation<SendTo>();
    if (sendTo == null) {
      return null;
    }
    if (sendTo.destinations.isNotEmpty && messagingTemplate == null) {
      final destinations = sendTo.destinations
          .map((destination) => "'$destination'")
          .join(', ');
      problems.add(
        '@SendTo([$destinations]) sends through a messaging template, and '
        'its handler has none: declare a GenericMessagingTemplate bean (a '
        'MethodMessageHandler made by hand takes it as messagingTemplate:)',
      );
    }
    return _SendToAction(
      returnType.endpoint.description,
      [
        for (final destination in sendTo.destinations)
          _DestinationTemplate(destination),
      ],
      messagingTemplate,
    ).call;
  }
}

// What `@SendTo()` does with each result of one endpoint.
final class _SendToAction(
  final String _endpointDescription,
  final List<_DestinationTemplate> _destinations,
  final GenericMessagingTemplate? _messagingTemplate,
) {
  final MessageConverter _messageConverter =
      _messagingTemplate?.messageConverter ?? const SimpleMessageConverter();

  // The destinations as they are written, when none has a variable to
  // fill from each message.
  late final List<String>? _fixedDestinations =
      _destinations.any((destination) => destination.hasVariables)
      ? null
      : [for (final destination in _destinations) destination.template];

  Future<void> call(Object? value, GenericMessage<Object?> message) async {
    final replyChannel = message.headers.replyChannel;
    if (replyChannel != null) {
      await (message.headers.expectsReplyStream
          ? _replyWithStream(value, replyChannel)
          : _reply(value, replyChannel));
      return;
    }
    if (value == null) {
      return;
    }
    final messagingTemplate = _messagingTemplate;
    if (_destinations.isEmpty || messagingTemplate == null) {
      throw DestinationResolutionException(
        '$_endpointDescription returned a value to send on, but the message '
        'has no reply channel'
        '${_destinations.isEmpty ? ' and its @SendTo() no destination' : ''}',
        failedMessage: message,
      );
    }
    final destinations =
        _fixedDestinations ??
        [for (final destination in _destinations) destination.expand(message)];
    if (value is! Stream<Object?>) {
      await _sendTo(
        destinations,
        value,
        messagingTemplate,
      );
      return;
    }
    await for (final element in value) {
      if (element != null) {
        await _sendTo(
          destinations,
          element,
          messagingTemplate,
        );
      }
    }
  }

  // One reply: the elements of a stream all together, as a `List`.
  Future<void> _reply(Object? value, MessageChannel replyChannel) async {
    final reply = value is Stream<Object?> ? await value.toList() : value;
    await replyChannel.send(
      reply == null ? GenericMessage<Object?>(null) : _toMessage(reply),
    );
  }

  // A stream of replies: each element as it comes (a single value is a
  // stream of one; `null`, of none), then the message that ends it.
  Future<void> _replyWithStream(
    Object? value,
    MessageChannel replyChannel,
  ) async {
    final elements = value is Stream<Object?>
        ? value
        : Stream<Object?>.fromIterable([?value]);
    await for (final element in elements) {
      if (element == null) {
        continue;
      }
      final taken = await replyChannel.send(_toMessage(element));
      if (!taken) {
        return;
      }
    }
    await replyChannel.send(_endOfReplyStream);
  }

  static final GenericMessage<Object?> _endOfReplyStream = GenericMessage(
    null,
    const {MessageHeaders.endsReplyStreamHeader: true},
  );

  Future<void> _sendTo(
    List<String> destinations,
    Object value,
    GenericMessagingTemplate messagingTemplate,
  ) async {
    for (final destination in destinations) {
      if (value is GenericMessage<Object?>) {
        await messagingTemplate.send(destination, value);
      } else {
        await messagingTemplate.convertAndSend(destination, value);
      }
    }
  }

  GenericMessage<Object?> _toMessage(Object value) {
    if (value is GenericMessage<Object?>) {
      return value;
    }
    return _messageConverter.toMessage(value) ??
        (throw MessageConversionException(
          'No message converter writes the ${value.runtimeType} '
          '$_endpointDescription returned',
        ));
  }
}

// A destination of `@SendTo()`, read once: `rooms/{room}/said` is the
// text around its variables and their names, in order. Whatever stands in
// braces is the name of a variable, as in the pattern of a mapping.
final class _DestinationTemplate(final String template) {
  static final RegExp _variable = RegExp(r'\{([^{}]*)\}');

  final List<String> _texts = template.split(_variable);

  final List<String> _variableNames = [
    for (final match in _variable.allMatches(template)) match[1]!,
  ];

  bool get hasVariables => _variableNames.isNotEmpty;

  // The destination with its variables filled from those of [message].
  String expand(GenericMessage<Object?> message) {
    final variables = message.headers.destinationVariables;
    final destination = StringBuffer(_texts.first);
    for (var index = 0; index < _variableNames.length; index++) {
      final name = _variableNames[index];
      final value = variables[name];
      if (value == null) {
        throw DestinationResolutionException(
          "@SendTo(['$template']) takes the destination variable {$name}, "
          'and the message has none: its mapping has to take one of that '
          'name',
          failedMessage: message,
        );
      }
      destination
        ..write(value)
        ..write(_texts[index + 1]);
    }
    return destination.toString();
  }
}
