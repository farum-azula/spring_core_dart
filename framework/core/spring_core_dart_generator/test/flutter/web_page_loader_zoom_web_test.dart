// The page loader's lock of the browser's zoom in a real browser
// (spring.flutter.web.loader.zoom): the script the build writes runs over a
// `#spring-loader` of the test's page; the browser's own events (a wheel
// with Ctrl, Ctrl or ⌘ with + and -, Safari's gestures, a touch move of two
// fingers) are cancelled while the loader is in the page, and none after
// the hand-off removes it or other code takes it out; `allowed` cancels
// none. The VM run skips it.
//
//   dart test -p chrome test/flutter/web_page_loader_zoom_web_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_core_dart_generator/src/flutter/web_page_loader.dart';
import 'package:test/test.dart';

JSFunction _function(List<String> parameters, String body) =>
    (globalContext['Function']! as JSFunction).callAsConstructorVarArgs([
      for (final parameter in parameters) parameter.toJS,
      body.toJS,
    ]);

// Puts a `#spring-loader` into the page and runs [script] over it, as the
// page the build writes does.
void _load(String script) {
  _function([], '''
    var root = document.createElement('div');
    root.id = 'spring-loader';
    document.body.appendChild(root);
  ''').callAsFunction();
  _function([], script).callAsFunction();
}

// Whether the browser's event [kind], dispatched on the page's body, was
// cancelled.
bool _cancelled(String kind) =>
    (_function(
              ['kind'],
              '''
  var event;
  switch (kind) {
    case 'ctrl-wheel':
      event = new WheelEvent('wheel', { ctrlKey: true, deltaY: -10, bubbles: true, cancelable: true });
      break;
    case 'wheel':
      event = new WheelEvent('wheel', { deltaY: -10, bubbles: true, cancelable: true });
      break;
    case 'ctrl-plus':
      event = new KeyboardEvent('keydown', { key: '+', ctrlKey: true, bubbles: true, cancelable: true });
      break;
    case 'meta-minus':
      event = new KeyboardEvent('keydown', { key: '-', metaKey: true, bubbles: true, cancelable: true });
      break;
    case 'ctrl-zero':
      event = new KeyboardEvent('keydown', { key: '0', ctrlKey: true, bubbles: true, cancelable: true });
      break;
    case 'gesture':
      event = new Event('gesturestart', { bubbles: true, cancelable: true });
      break;
    case 'pinch':
    case 'swipe':
      event = new Event('touchmove', { bubbles: true, cancelable: true });
      var fingers = kind === 'pinch' ? [{}, {}] : [{}];
      Object.defineProperty(event, 'touches', { value: fingers });
      break;
  }
  document.body.dispatchEvent(event);
  return event.defaultPrevented;
''',
            ).callAsFunction(null, kind.toJS)!
            as JSBoolean)
        .toDart;

void _handOff() =>
    _function([], 'window.springLoaderHandOff();').callAsFunction();

void main() {
  tearDown(() {
    // The loader of a test that did not hand off, and its listeners.
    _function([], '''
      if (window.springLoaderHandOff) window.springLoaderHandOff();
      var left = document.getElementById('spring-loader');
      if (left) left.remove();
    ''').callAsFunction();
  });

  test('while the loader shows, the zoom gestures are cancelled; the reset '
      'and a plain wheel are not', () {
    _load(WebPageLoader.script);
    expect(_cancelled('ctrl-wheel'), isTrue);
    expect(_cancelled('ctrl-plus'), isTrue);
    expect(_cancelled('meta-minus'), isTrue);
    expect(_cancelled('gesture'), isTrue);
    expect(_cancelled('pinch'), isTrue);
    expect(_cancelled('ctrl-zero'), isFalse);
    expect(_cancelled('wheel'), isFalse);
    expect(_cancelled('swipe'), isFalse);
  });

  test('after the hand-off nothing is cancelled', () {
    _load(WebPageLoader.script);
    _handOff();
    final gone = _function(
      [],
      "return !document.getElementById('spring-loader');",
    ).callAsFunction();
    expect((gone! as JSBoolean).toDart, isTrue);
    for (final kind in ['ctrl-wheel', 'ctrl-plus', 'gesture', 'pinch']) {
      expect(_cancelled(kind), isFalse, reason: kind);
    }
  });

  test('a loader taken out of the page by other code cancels nothing', () {
    _load(WebPageLoader.script);
    _function(
      [],
      "document.getElementById('spring-loader').remove();",
    ).callAsFunction();
    for (final kind in ['ctrl-wheel', 'ctrl-plus', 'gesture', 'pinch']) {
      expect(_cancelled(kind), isFalse, reason: kind);
    }
  });

  test('allowed: nothing is cancelled while the loader shows', () {
    _load(WebPageLoader.scriptFor(lockZoom: false));
    for (final kind in ['ctrl-wheel', 'ctrl-plus', 'gesture', 'pinch']) {
      expect(_cancelled(kind), isFalse, reason: kind);
    }
  });
}
