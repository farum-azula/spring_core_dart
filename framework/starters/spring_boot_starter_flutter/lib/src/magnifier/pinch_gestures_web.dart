import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

/// Takes Safari's pinch on macOS: its `gesturestart`, `gesturechange` and
/// `gestureend` events, which other browsers never send (they send a pinch
/// as the wheel with Ctrl, which Flutter makes a `PointerScaleEvent` of).
/// Each is cancelled, so Safari does not zoom the page itself, and
/// [change] gets the factor since the last one and the point between the
/// fingers, in the page's points. Returns what stops listening; `null` on
/// other systems.
void Function()? listenToPinchGestures({
  required void Function() start,
  required void Function(double factor, double x, double y) change,
  required void Function() end,
}) {
  if (defaultTargetPlatform != TargetPlatform.macOS) {
    return null;
  }
  var last = 1.0;
  double number(JSObject event, String name) {
    final value = event.getProperty<JSAny?>(name.toJS);
    return value.isA<JSNumber>() ? (value as JSNumber).toDartDouble : 0;
  }

  final options = JSObject()..setProperty('passive'.toJS, false.toJS);
  final listeners = <String, JSFunction>{
    'gesturestart': (JSObject event) {
      event.callMethod<JSAny?>('preventDefault'.toJS);
      last = 1;
      start();
    }.toJS,
    'gesturechange': (JSObject event) {
      event.callMethod<JSAny?>('preventDefault'.toJS);
      final scale = number(event, 'scale');
      if (scale > 0 && last > 0) {
        change(
          scale / last,
          number(event, 'clientX'),
          number(event, 'clientY'),
        );
        last = scale;
      }
    }.toJS,
    'gestureend': (JSObject event) {
      event.callMethod<JSAny?>('preventDefault'.toJS);
      end();
    }.toJS,
  };
  for (final MapEntry(:key, :value) in listeners.entries) {
    globalContext.callMethod<JSAny?>(
      'addEventListener'.toJS,
      key.toJS,
      value,
      options,
    );
  }
  return () {
    for (final MapEntry(:key, :value) in listeners.entries) {
      globalContext.callMethod<JSAny?>(
        'removeEventListener'.toJS,
        key.toJS,
        value,
        options,
      );
    }
  };
}
