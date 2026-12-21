import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('Object.getOwnPropertyDescriptor')
external JSObject? _ownProperty(JSObject target, String name);

@JS('Object.defineProperty')
external void _defineProperty(
  JSObject target,
  String name,
  JSObject descriptor,
);

/// On node, `crypto` becomes a plain property of `globalThis` (see the
/// library's `prepareTestPlatform`): only when it is still a getter, so a
/// second call does nothing.
void prepareTestPlatform() {
  if (!_onNode()) {
    return;
  }
  final global = _global();
  final descriptor = _ownProperty(global, 'crypto');
  if (descriptor == null || !descriptor.has('get')) {
    return;
  }
  final crypto = global['crypto'];
  final value = JSObject()
    ..['value'] = crypto
    ..['configurable'] = true.toJS
    ..['enumerable'] = true.toJS;
  _defineProperty(global, 'crypto', value);
}

// The real `globalThis`: under the test runner's preamble dart2js's
// `globalContext` is `self`, whose prototype it is.
JSObject _global() => globalContext['globalThis']! as JSObject;

bool _onNode() {
  final process = globalContext['process'];
  if (process == null || !process.isA<JSObject>()) {
    return false;
  }
  final versions = (process as JSObject)['versions'];
  if (versions == null || !versions.isA<JSObject>()) {
    return false;
  }
  final node = (versions as JSObject)['node'];
  return node != null && node.isA<JSString>();
}
