import 'dart:async';

/// The reading of a response body that a timeout, an abort or the size
/// limit can stop: the one of the `dart:io` transport and of
/// `StreamedHttpResponse.read`. Not exported.
///
/// Stopping cancels the subscription, which closes the connection, where a
/// body read on in the background would keep it open as long as the server
/// writes. It waits for no cancellation: that of an `async*` stream ends
/// only when its next chunk comes, and that of any stream may never end on
/// the fake clock of a widget test.
final class BodyReading {
  /// A reading that has not begun.
  // Stopped before the body came (an abort, a timeout while connecting),
  // the read is never awaited: its error is the exchange's, thrown there.
  BodyReading() {
    _done.future.ignore();
  }

  StreamSubscription<List<int>>? _subscription;
  Timer? _silence;
  final _done = Completer<void>();

  /// Reads [body], handing each chunk to [onChunk], to its end or until
  /// [onChunk] answers `false` (it has enough) or throws (the read fails).
  /// With a [readTimeout], the read fails with the error [onTimeout] makes
  /// when no data comes for that long.
  Future<void> read(
    Stream<List<int>> body,
    bool Function(List<int>) onChunk, {
    Duration? readTimeout,
    Object Function(Duration readTimeout) onTimeout = _noData,
  }) {
    if (_done.isCompleted) {
      // Stopped before the body came: its connection is closed unread.
      body.listen(null).cancel().ignore();
      return _done.future;
    }
    void awaitData() {
      _silence?.cancel();
      if (readTimeout != null) {
        _silence = Timer(readTimeout, () => stop(onTimeout(readTimeout)));
      }
    }

    awaitData();
    _subscription = body.listen(
      (chunk) {
        awaitData();
        try {
          if (!onChunk(chunk)) {
            stop();
          }
        } on Object catch (error, stackTrace) {
          stop(error, stackTrace);
        }
      },
      onError: stop,
      onDone: stop,
    );
    return _done.future;
  }

  static Object _noData(Duration readTimeout) =>
      TimeoutException('no data', readTimeout);

  /// Stops reading: the read ends, with [error] when there is one.
  void stop([Object? error, StackTrace? stackTrace]) {
    _silence?.cancel();
    _subscription?.cancel().ignore();
    _subscription = null;
    if (_done.isCompleted) {
      return;
    }
    if (error == null) {
      _done.complete();
    } else {
      _done.completeError(error, stackTrace);
    }
  }
}
