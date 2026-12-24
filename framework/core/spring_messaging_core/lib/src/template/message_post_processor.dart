import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Changes a message before it is sent: adds headers, wraps it.
///
/// ```dart
/// await template.convertAndSend(
///   'notes/add',
///   'buy milk',
///   postProcessor: (message) => message.withHeaders({'author': 'ann'}),
/// );
/// ```
///
/// Spring (Java): `org.springframework.messaging.core.MessagePostProcessor`.
typedef MessagePostProcessor = GenericMessage<Object?> Function(
  GenericMessage<Object?> message,
);
