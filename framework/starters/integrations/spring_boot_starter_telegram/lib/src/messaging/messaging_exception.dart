import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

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
