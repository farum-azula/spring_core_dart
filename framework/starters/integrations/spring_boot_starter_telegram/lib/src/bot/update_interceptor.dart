import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// Runs around the handling of each update, its routing included: the
/// bot's security puts the sender into the `SecurityContext` there, so
/// the routes' `from:` and the handlers see them.
///
/// The interceptors are beans, in their order (`@Order`, `Ordered`); the
/// first wraps the others. `proceed` handles the update (the next
/// interceptor, at last the routes) and tells whether a route took it.
///
/// ```dart
/// // How long each update takes.
/// @Component()
/// class UpdateTimer implements UpdateInterceptor {
///   @override
///   Future<bool> intercept(
///     GenericMessage<Object?> message,
///     Future<bool> Function() proceed,
///   ) async {
///     final watch = Stopwatch()..start();
///     try {
///       return await proceed();
///     } finally {
///       metrics.record(watch.elapsed);
///     }
///   }
/// }
/// ```
abstract interface class UpdateInterceptor {
  /// Handles the update of [message] by calling [proceed], or not.
  Future<bool> intercept(
    GenericMessage<Object?> message,
    Future<bool> Function() proceed,
  );
}
