import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/web_page.dart';

/// The page of the running program.
WebPage currentWebPage() => const _JsWebPage();

final class _JsWebPage implements WebPage {
  const _JsWebPage();

  // `document.baseURI` in a page, `location.href` in a worker.
  @override
  Uri? get address {
    final base = _global('document')?.getProperty<JSString?>('baseURI'.toJS);
    return base == null ? location : Uri.tryParse(base.toDart);
  }

  @override
  Uri? get location {
    final href = _global('location')?.getProperty<JSString?>('href'.toJS);
    return href == null ? null : Uri.tryParse(href.toDart);
  }

  @override
  bool get hasIndexedDb => _global('indexedDB') != null;

  @override
  bool get hasLocks => _locks != null;

  static _LockManager? get _locks =>
      _global('navigator')?.getProperty<_LockManager?>('locks'.toJS);

  static JSObject? _global(String name) =>
      globalContext.getProperty<JSObject?>(name.toJS);

  @override
  Future<WebPageLock?> lock(String name, Duration timeout) async {
    final locks =
        _locks ?? (throw UnsupportedError('This page has no Web Locks API'));
    _FormerRuns.takeFrom(name);
    final answer = Completer<WebPageLock?>();
    final options = JSObject();
    Timer? timer;
    var gaveUp = false;
    // `ifAvailable` answers at once and takes no signal.
    if (timeout == Duration.zero) {
      options['ifAvailable'] = true.toJS;
    } else {
      final abort = _AbortController();
      options['signal'] = abort.signal;
      timer = Timer(timeout, () {
        gaveUp = true;
        abort.abort();
      });
    }
    final freed = Completer<void>();
    // The browser holds the lock until the promise this returns completes.
    JSPromise<JSAny?>? granted(JSObject? lock) {
      timer?.cancel();
      if (lock == null) {
        answer.complete(null);
        return null;
      }
      final held = _HeldLock(name, freed.future);
      answer.complete(held);
      return held.released.toJS;
    }

    unawaited(
      locks
          .request(name, options, granted.toJS)
          .toDart
          .then(
            (_) => freed.complete(),
            onError: (Object error) {
              timer?.cancel();
              if (answer.isCompleted) {
                freed.complete();
              } else if (gaveUp) {
                answer.complete(null);
              } else {
                answer.completeError(error);
              }
            },
          ),
    );
    return await answer.future;
  }
}

final class _HeldLock implements WebPageLock {
  _HeldLock(this._name, this._freed) {
    _FormerRuns.held(_name, _giveUp);
  }

  final String _name;
  final Future<void> _freed;
  final _released = Completer<JSAny?>();
  // Its listeners run before the lock is free.
  final _taken = Completer<void>.sync();

  Future<JSAny?> get released => _released.future;

  @override
  Future<void> get taken => _taken.future;

  void _giveUp() {
    _taken.complete();
    unawaited(release());
  }

  @override
  Future<void> release() {
    if (!_released.isCompleted) {
      _FormerRuns.freed(_name);
      _released.complete(null);
    }
    return _freed;
  }
}

// A hot restart starts the program again in the same page, which keeps the
// locks of the run before it: the new one takes them, and the one before
// writes nothing more. Only where asserts are enabled, as in every build
// that can be restarted: elsewhere a page runs its program once, and a lock
// another program of the page holds is respected.
abstract final class _FormerRuns {
  static const _key = 'springSqliteLocks';

  // The locks this run holds; empty again after a hot restart.
  static final _own = <String>{};

  static final bool _restarts = _hasAsserts();

  static bool _hasAsserts() {
    var asserts = false;
    assert(asserts = true, 'Runs only where asserts are enabled');
    return asserts;
  }

  static JSObject get _holders {
    final known = globalContext.getProperty<JSObject?>(_key.toJS);
    if (known != null) {
      return known;
    }
    final created = JSObject();
    globalContext[_key] = created;
    return created;
  }

  static void held(String name, void Function() giveUp) {
    if (_restarts) {
      _own.add(name);
      _holders[name] = giveUp.toJS;
    }
  }

  static void freed(String name) {
    if (_own.remove(name)) {
      _holders.delete(name.toJS);
    }
  }

  static void takeFrom(String name) {
    if (_restarts && !_own.contains(name)) {
      _holders.getProperty<JSFunction?>(name.toJS)?.callAsFunction();
    }
  }
}

extension type _LockManager._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(
    String name,
    JSObject options,
    JSFunction callback,
  );
}

@JS('AbortController')
extension type _AbortController._(JSObject _) implements JSObject {
  external _AbortController();

  external JSObject get signal;

  external void abort();
}
