import 'package:spring_messaging_core/src/message/error_message.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';

/// The failure of [request], sent to [destination], as the [reply] that
/// answered it brought it: the error itself when it is a
/// [MessagingException], else a [MessageDeliveryException] around it.
MessagingException requestFailureOf(
  ErrorMessage reply,
  String destination,
  GenericMessage<Object?> request,
) => switch (reply.payload) {
  final MessagingException failure => failure,
  final error => MessageDeliveryException(
    'The request to $destination failed',
    failedMessage: request,
    cause: error,
  ),
};
