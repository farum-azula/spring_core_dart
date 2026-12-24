import 'dart:async';

import 'package:spring_messaging_core/src/message/generic_message.dart';

/// What runs around the calls of one endpoint: what a
/// `MessageHandlerInterceptor` gives for it. Mix it in and override what
/// is needed.
///
/// ```dart
/// final class Audited(final String _endpoint, final AuditLog _auditLog)
///     with MessageInterception {
///   @override
///   void afterCompletion(GenericMessage<Object?> message, Object? error) =>
///       _auditLog.record(_endpoint, failed: error != null);
/// }
/// ```
abstract mixin class MessageInterception() {
  /// Before the endpoint is called; `false` stops the message there.
  FutureOr<bool> preHandle(GenericMessage<Object?> message) => true;

  /// After the endpoint returned [result], before the result is handled;
  /// the last interception first.
  FutureOr<void> postHandle(GenericMessage<Object?> message, Object? result) {}

  /// After everything, for every interception whose [preHandle] let the
  /// message through, the last first: [error] when the endpoint (or the
  /// handling of its result) failed and no exception handler took it. The
  /// one that stopped the message, or failed, is not called. A failure
  /// here is logged, and the others are still called.
  FutureOr<void> afterCompletion(
    GenericMessage<Object?> message,
    Object? error,
  ) {}
}
