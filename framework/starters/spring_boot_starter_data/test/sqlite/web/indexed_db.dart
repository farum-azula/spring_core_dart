// What the tests do to the page behind the driver's back: they watch and
// break its IndexedDB and its Web Locks, and look at what is stored as bytes.
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('IDBObjectStore.prototype')
external JSObject get _objectStores;

@JS('IDBDatabase.prototype')
external JSObject get _databases;

@JS('LockManager.prototype')
external JSObject get _lockManagers;

@JS('indexedDB')
external JSObject get _indexedDb;

@JS('Function')
extension type _Function._(JSFunction _) implements JSFunction {
  external _Function(String body);
}

// Runs [action] while the method [name] of [prototype] is [replacement].
Future<T> _replacing<T>(
  JSObject prototype,
  String name,
  JSFunction Function(JSFunction original) replacement,
  Future<T> Function() action,
) async {
  final original = prototype.getProperty<JSFunction>(name.toJS);
  prototype[name] = replacement(original);
  try {
    return await action();
  } finally {
    prototype[name] = original;
  }
}

/// Runs [action] while the browser refuses every new block at once.
Future<T> whileBlocksAreRefused<T>(Future<T> Function() action) => _replacing(
  _objectStores,
  'put',
  (_) => _Function("throw new Error('no space left')"),
  action,
);

/// Runs [action] while the request of every new block fails later, as a
/// browser reports most failures.
Future<T> whileBlockRequestsFail<T>(Future<T> Function() action) => _replacing(
  _objectStores,
  'put',
  // The second request finds the key of the first.
  (_) => _Function(
    'const [value, key] = arguments; '
    'this.add(value, key); '
    'return this.add(value, key);',
  ),
  action,
);

/// Runs [action], calling [stored] when a transaction that writes to
/// IndexedDB is complete.
Future<T> watchingWrites<T>(
  void Function() stored,
  Future<T> Function() action,
) => _replacing(
  _databases,
  'transaction',
  (original) => (JSObject self, JSAny? stores, JSString mode) {
    final transaction =
        original.callAsFunction(self, stores, mode)! as JSObject;
    if (mode.toDart == 'readwrite') {
      transaction.callMethod<JSAny?>(
        'addEventListener'.toJS,
        'complete'.toJS,
        ((JSAny? _) => stored()).toJS,
      );
    }
    return transaction;
  }.toJSCaptureThis,
  action,
);

/// Runs [action] in a page the browser denies its locks to, as it does in a
/// sandboxed frame.
Future<T> whileLocksAreDenied<T>(Future<T> Function() action) => _replacing(
  _lockManagers,
  'request',
  (_) => _Function(
    "return Promise.reject(new DOMException('Access is denied', "
    "'SecurityError'))",
  ),
  action,
);

/// What the next run of the program does first after a hot restart: it takes
/// the lock [name] this run holds.
void restartedProgramTakes(String name) => globalContext
    .getProperty<JSObject>('springSqliteLocks'.toJS)
    .callMethod<JSAny?>(name.toJS);

/// The bytes of every block IndexedDB keeps of the database [name].
Future<List<Uint8List>> storedBlocks(String name) async {
  final database = await _result<JSObject>(
    _indexedDb.callMethod('open'.toJS, name.toJS),
  );
  try {
    final blocks = database
        .callMethod<JSObject>('transaction'.toJS, 'blocks'.toJS)
        .callMethod<JSObject>('objectStore'.toJS, 'blocks'.toJS);
    final values = await _result<JSArray<JSArrayBuffer>>(
      blocks.callMethod('getAll'.toJS),
    );
    return [
      for (final value in values.toDart) value.toDart.asUint8List(),
    ];
  } finally {
    database.callMethod<JSAny?>('close'.toJS);
  }
}

Future<T> _result<T extends JSAny?>(JSObject request) {
  final result = Completer<T>();
  request['onsuccess'] = ((JSAny? _) {
    result.complete(request.getProperty<T>('result'.toJS));
  }).toJS;
  request['onerror'] = ((JSAny? _) {
    result.completeError(StateError('IndexedDB refused the request'));
  }).toJS;
  return result.future;
}
