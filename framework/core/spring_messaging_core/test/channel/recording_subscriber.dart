import 'dart:async';

import 'package:spring_messaging_core/spring_messaging_core.dart';

/// A subscriber of a channel made of a function.
final class const RecordingSubscriber(
  final FutureOr<void> Function(GenericMessage<Object?> message) _handle,
) implements MessageHandler {
  @override
  FutureOr<void> handleMessage(GenericMessage<Object?> message) =>
      _handle(message);

  @override
  String toString() => 'a recording subscriber';
}
