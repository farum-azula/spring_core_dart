import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_edge/src/edge_runtime.dart';

/// The `BackgroundWorkTracker` of a function (the bean
/// `edgeBackgroundWorkTracker`): the `Future` of an `async`
/// `@EventListener` method goes to the platform's `waitUntil` of the
/// request that published the event, so the instance is kept until the
/// listener ends, and its failure is logged.
///
/// The `waitUntil` is taken when the work starts, in the request. Outside a
/// request (at start, in a scheduled handler) there is none: the work runs
/// as it does without this tracker.
///
/// The edge starter registers it when `spring.edge.runtime` is set and the
/// application declares no `BackgroundWorkTracker` of its own.
///
/// ```dart
/// @Component()
/// class Cleanup {
///   @EventListener()
///   Future<void> onIssued(SomethingIssued event) async {
///     await remove(event); // the instance is kept until this ends
///   }
/// }
/// ```
///
/// Spring (Java): no counterpart; a servlet container keeps its threads
/// until the work ends.
final class EdgeBackgroundWorkTracker implements BackgroundWorkTracker {
  /// Creates the tracker; it has no state.
  const EdgeBackgroundWorkTracker();

  @override
  void track(Future<void> work) {
    if (currentWaitUntil() case final platformWaitUntil?) {
      platformWaitUntil(failureLogged(work));
    } else {
      unawaited(work);
    }
  }
}
