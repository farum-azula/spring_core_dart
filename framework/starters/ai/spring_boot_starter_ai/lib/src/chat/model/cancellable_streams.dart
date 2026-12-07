import 'dart:async';

/// The stream of a piece of work that reads other streams and adds events
/// of its own ([StreamLoop.run]), whose cancel reaches the stream the
/// work is reading at once.
///
/// An `async*` function that reads a stream with `await for` holds that
/// stream until its next event when its own listener cancels, and a
/// model's stream may send none for a long time while its request keeps
/// running. Here a cancel cancels the stream being read, [forEach]
/// returns, and the work, seeing [cancelled], stops.
final class StreamLoop<T> {
  StreamLoop._(this._out);

  /// The stream of [work]: the events it [add]s; an error it throws ends
  /// the stream with that error.
  static Stream<T> run<T>(Future<void> Function(StreamLoop<T> loop) work) {
    final out = StreamController<T>();
    final loop = StreamLoop<T>._(out);
    out
      ..onListen = () {
        unawaited(
          Future.sync(() => work(loop))
              .then<void>(
                (_) {},
                onError: (Object error, StackTrace stackTrace) {
                  if (!loop._cancelled) {
                    out.addError(error, stackTrace);
                  }
                },
              )
              .whenComplete(out.close),
        );
      }
      ..onPause = loop._pause
      ..onResume = loop._resume
      ..onCancel = loop._cancel;
    return out.stream;
  }

  final StreamController<T> _out;
  StreamSubscription<Object?>? _reading;
  Completer<void>? _read;
  bool _cancelled = false;
  bool _paused = false;

  /// Whether the listener cancelled: the work stops.
  bool get cancelled => _cancelled;

  /// Adds [event] to the stream; nothing once [cancelled].
  void add(T event) {
    if (!_cancelled) {
      _out.add(event);
    }
  }

  /// Reads [stream] to its end, [onData] getting each event; an error of
  /// [stream] or of [onData] is thrown here. When the listener cancels,
  /// [stream] is cancelled and this returns at once: check [cancelled]
  /// after it.
  Future<void> forEach<S>(Stream<S> stream, void Function(S event) onData) {
    if (_cancelled) {
      return Future.value();
    }
    final read = _read = Completer<void>();
    // Cancelled here on an error, not with cancelOnError: the failure of
    // the source or of onData is the one told, and a source whose cancel
    // fails as well must not fail the zone.
    final subscription = stream.listen(null);
    void fail(Object error, StackTrace stackTrace) {
      _reading = null;
      subscription.cancel().ignore();
      if (!read.isCompleted) {
        read.completeError(error, stackTrace);
      }
    }

    subscription
      ..onData((event) {
        try {
          onData(event);
        } on Object catch (error, stackTrace) {
          fail(error, stackTrace);
        }
      })
      ..onError(fail)
      ..onDone(() {
        _reading = null;
        if (!read.isCompleted) {
          read.complete();
        }
      });
    _reading = subscription;
    if (_paused) {
      subscription.pause();
    }
    return read.future;
  }

  void _pause() {
    _paused = true;
    _reading?.pause();
  }

  void _resume() {
    _paused = false;
    _reading?.resume();
  }

  Future<void>? _cancel() {
    _cancelled = true;
    final reading = _reading;
    _reading = null;
    if (_read case final read? when !read.isCompleted) {
      read.complete();
    }
    return reading?.cancel();
  }
}

/// What [decode] makes of [source], where [decode] is an `async*` function
/// that reads [source] with `await for` (a provider's decoder of its HTTP
/// body), with a cancel of the result reaching [source] at once instead
/// of at its next event: [decode] then sees [source] end.
Stream<T> decodeCancellable<S, T>(
  Stream<S> source,
  Stream<T> Function(Stream<S> source) decode,
) {
  StreamSubscription<S>? upstream;
  late final StreamController<S> relay;
  relay = StreamController<S>(
    sync: true,
    onListen: () => upstream = source.listen(
      relay.add,
      onError: relay.addError,
      onDone: relay.close,
    ),
    onPause: () => upstream?.pause(),
    onResume: () => upstream?.resume(),
    // The decoder stopped reading (it failed, or the source failed): what
    // it tells is the failure, and a source whose cancel fails as well
    // must not fail the zone.
    onCancel: () {
      upstream?.cancel().ignore();
      upstream = null;
    },
  );
  StreamSubscription<T>? decoded;
  late final StreamController<T> out;
  out = StreamController<T>(
    onListen: () => decoded = decode(relay.stream).listen(
      out.add,
      onError: out.addError,
      onDone: out.close,
    ),
    onPause: () => decoded?.pause(),
    onResume: () => decoded?.resume(),
    onCancel: () {
      final stopped = upstream?.cancel();
      upstream = null;
      if (!relay.isClosed) {
        unawaited(relay.close());
      }
      // The source's cancel is the one returned; a decoder whose own
      // cancel fails must not fail the zone.
      decoded?.cancel().ignore();
      return stopped;
    },
  );
  return out.stream;
}
