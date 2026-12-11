import 'dart:async';

/// What the framework hands a `Future` that outlives the call that started
/// it: the result of an `@EventListener` method that is `async`, whose
/// work after its first `await` goes on after `publishEvent` returned.
///
/// A platform that stops the process when its work seems done (a function
/// that answered its request) needs to be told. Declare a
/// `BackgroundWorkTracker` bean to be told: the context uses the only (or
/// primary) one, and the context's listeners and
/// `SimpleApplicationEventMulticaster` pass it the `Future` a listener
/// returns. Without one the work is left alone ([UnawaitedWorkTracker]), as
/// it always was.
///
/// The tracker is asked while the work starts, in the code that started it
/// (inside a request, for instance), so it can capture what belongs to
/// that call.
///
/// ```dart
/// final class Keepalive implements BackgroundWorkTracker {
///   final pending = <Future<void>>[];
///
///   @override
///   void track(Future<void> work) => pending.add(work);
/// }
/// ```
///
/// Spring (Java): no counterpart; a thread outlives the call that started it.
abstract interface class BackgroundWorkTracker {
  /// Takes [work] that is still running. An error of [work] is the
  /// tracker's to handle; the framework adds no handler to [work] itself.
  void track(Future<void> work);
}

/// The [BackgroundWorkTracker] of a context that has none: the work just
/// runs, and nobody waits for it.
///
/// ```dart
/// const UnawaitedWorkTracker().track(sendMail());
/// ```
///
/// Spring (Java): no counterpart.
final class UnawaitedWorkTracker implements BackgroundWorkTracker {
  /// Creates the tracker; it has no state.
  const UnawaitedWorkTracker();

  @override
  void track(Future<void> work) => unawaited(work);
}
