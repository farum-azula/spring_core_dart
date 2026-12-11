import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_edge/src/edge_runtime.dart';

/// The `TaskExecutor` of a function (the bean `applicationTaskExecutor`):
/// it runs each task the way `SimpleAsyncTaskExecutor` does, detached in a
/// later event-loop turn, and tells the platform to keep the instance until
/// the task ends.
///
/// Without it a platform may stop an instance as soon as the response is
/// sent, and an `@Async` listener of an event published while the request
/// was handled would never finish. The platform's `waitUntil` of the
/// request that hands the task over is taken when [execute] is called, in
/// the request; outside a request (at start, in a scheduled handler) there
/// is none and the task just runs, as on `SimpleAsyncTaskExecutor`.
///
/// The edge starter registers it when `spring.edge.runtime` is set and the
/// application declares no `TaskExecutor` of its own; an application's own
/// executor always wins.
///
/// ```dart
/// @Component()
/// class Audit {
///   @Async()
///   @EventListener()
///   Future<void> onOrder(OrderPlaced event) async {
///     await send(event); // the instance is kept until this ends
///   }
/// }
/// ```
///
/// Spring (Java): no counterpart; a servlet container keeps its threads
/// until the work ends.
final class EdgeTaskExecutor implements TaskExecutor {
  /// Creates the executor; without an [errorHandler], task errors are
  /// logged.
  EdgeTaskExecutor({
    void Function(Object error, StackTrace stackTrace)? errorHandler,
  }) : _delegate = SimpleAsyncTaskExecutor(errorHandler: errorHandler);

  final SimpleAsyncTaskExecutor _delegate;

  /// The number of tasks submitted and not finished yet.
  int get activeCount => _delegate.activeCount;

  /// Completes once no task is pending or running.
  Future<void> get whenIdle => _delegate.whenIdle;

  @override
  void execute(FutureOr<void> Function() task) {
    final platformWaitUntil = currentWaitUntil();
    if (platformWaitUntil == null) {
      _delegate.execute(task);
      return;
    }
    final finished = Completer<void>();
    _delegate.execute(() async {
      try {
        await task();
      } finally {
        finished.complete();
      }
    });
    platformWaitUntil(finished.future);
  }
}
