import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// A failure of messaging: a send, a handler or a conversion failed.
///
/// Spring (Java): `org.springframework.messaging.MessagingException`.
class MessagingException(
  /// What failed.
  final String message, {

  /// The message being sent or handled, when known.
  final GenericMessage<Object?>? failedMessage,

  /// The error behind this one, when there is one.
  @override final Object? cause,
}) implements Exception, NestedException {
  @override
  String toString() => 'MessagingException: $message';
}

/// A message could not be delivered: a subscriber of its channel failed,
/// or the channel did not take it.
///
/// Spring (Java): `org.springframework.messaging.MessageDeliveryException`.
class MessageDeliveryException(
  super.message, {
  super.failedMessage,
  super.cause,
}) extends MessagingException {
  @override
  String toString() => 'MessageDeliveryException: $message';
}

/// A destination names no channel (no bean of that name, or one that is
/// no channel), or a reply has nowhere to go.
///
/// Spring (Java):
/// `org.springframework.messaging.core.DestinationResolutionException`.
class DestinationResolutionException(
  super.message, {
  super.failedMessage,
  super.cause,
}) extends MessagingException {
  @override
  String toString() => 'DestinationResolutionException: $message';
}

/// A handler method could not be called with a message: a header, a
/// destination variable or a payload it requires is missing, or a payload
/// that was to be checked is one its validator has no rules for.
///
/// Spring (Java): `org.springframework.messaging.MessageHandlingException`.
class MessageHandlingException(
  super.message, {
  super.failedMessage,
  super.cause,
}) extends MessagingException {
  @override
  String toString() => 'MessageHandlingException: $message';
}

/// A value does not convert: a payload or a header to the type of a
/// handler's parameter, a value to the payload of a message.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.MessageConversionException`.
class MessageConversionException(
  super.message, {
  super.failedMessage,
  super.cause,
}) extends MessagingException {
  @override
  String toString() => 'MessageConversionException: $message';
}

/// A `@Valid()` argument of a handler method broke its constraints. Its
/// text names each field and the rule it broke, never the value, which is
/// the sender's: `The argument note is not valid: 1 error (text: must not
/// be blank)`.
///
/// Spring (Java): `MethodArgumentNotValidException` of spring-messaging;
/// named after the message here, since the web starter has a
/// `MethodArgumentNotValidException` of its own, for a request.
class MessageArgumentNotValidException(
  /// The constraints the argument broke.
  final BindingResult bindingResult, {
  super.failedMessage,
}) extends MessagingException {
  this
    : super(
        'The argument ${bindingResult.objectName} is not valid: '
        '${_describe(bindingResult.allErrors)}',
      );

  static String _describe(List<ObjectError> errors) {
    final rules = [
      for (final error in errors)
        switch (error) {
          FieldError(:final field) => '$field: ${_ruleOf(error)}',
          _ => _ruleOf(error),
        },
    ];
    final count = errors.length == 1 ? '1 error' : '${errors.length} errors';
    return '$count (${rules.join('; ')})';
  }

  static String _ruleOf(ObjectError error) =>
      error.defaultMessage ?? error.code;

  @override
  String toString() => 'MessageArgumentNotValidException: $message';
}
