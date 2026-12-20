import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message.dart';

/// A failure while a message was handled.
///
/// Spring (Java): `org.springframework.messaging.MessagingException`.
class MessagingException implements Exception {
  /// The failure [message] for [failedMessage].
  MessagingException(this.message, {this.failedMessage, this.cause});

  /// What failed.
  final String message;

  /// The message being handled, when known.
  final GenericMessage<Object?>? failedMessage;

  /// The error behind it, when there is one.
  final Object? cause;

  @override
  String toString() => 'MessagingException: $message';
}

/// A message could not be delivered: its channel's subscriber failed, or
/// the channel did not take it.
///
/// Spring (Java): `org.springframework.messaging.MessageDeliveryException`.
class MessageDeliveryException extends MessagingException {
  /// The failure [message].
  MessageDeliveryException(super.message, {super.failedMessage, super.cause});

  @override
  String toString() => 'MessageDeliveryException: $message';
}

/// A destination's name names no channel (no bean of that name, or one
/// that is no channel), or a reply has nowhere to go.
///
/// Spring (Java):
/// `org.springframework.messaging.core.DestinationResolutionException`.
class DestinationResolutionException extends MessagingException {
  /// The failure [message].
  DestinationResolutionException(super.message, {super.cause});

  @override
  String toString() => 'DestinationResolutionException: $message';
}

/// An argument of a handler could not be made from the message: a header
/// or a variable missing, a value that does not convert.
///
/// Spring (Java): `MessageHandlingException`, `MessageConversionException`.
class MessageConversionException extends MessagingException {
  /// The failure [message].
  MessageConversionException(super.message, {super.failedMessage, super.cause});
}

/// A `@Valid()` argument broke its constraints: [bindingResult] says how.
///
/// Spring (Java): `MethodArgumentNotValidException` of spring-messaging.
class MessageArgumentNotValidException extends MessagingException {
  /// The violations of [bindingResult].
  MessageArgumentNotValidException(
    this.bindingResult, {
    super.failedMessage,
  }) : super('Invalid argument: ${bindingResult.allErrors.length} errors');

  /// The violations.
  final BindingResult bindingResult;
}
