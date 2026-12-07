// The Mini App's bridge in a browser (dart2js and dart2wasm) over a stub
// `globalThis.Telegram.WebApp`: a page without Telegram's script, the
// fields, the start policy's calls, events called back with and without
// a payload (as Telegram's `callback.apply(WebApp, args)` does), popups
// and storages as futures, a JavaScript error turned into a Dart one, and
// a command an older Telegram app lacks.
//
//   dart test -p chrome test/mini_app_client_js_test.dart
//   dart test -p chrome -c dart2wasm test/mini_app_client_js_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_events.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_start.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_storages.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';
import 'package:test/test.dart';

final List<String> _calls = [];
final Map<String, List<JSFunction>> _handlers = {};

JSFunction _function(List<String> parameters, String body) =>
    (globalContext['Function']! as JSFunction).callAsConstructorVarArgs([
      for (final parameter in parameters) parameter.toJS,
      body.toJS,
    ]);

// Calls a handler as Telegram's script does: `callback.apply(WebApp, args)`.
final JSFunction _apply = _function(
  ['callback', 'args'],
  'callback.apply({}, args);',
);

void _fire(String name, [Map<String, Object?>? payload]) {
  for (final handler in [...?_handlers[name]]) {
    _apply.callAsFunction(
      null,
      handler,
      [?payload].jsify(),
    );
  }
}

JSObject _object(Map<String, JSAny?> members) {
  final object = JSObject();
  members.forEach((name, value) => object[name] = value);
  return object;
}

JSFunction _record(String name) => (() {
  _calls.add(name);
}).toJS;

void _install(String version) {
  _calls.clear();
  _handlers.clear();
  final webApp = _object({
    'initData': 'query_id=1&hash=x'.toJS,
    'initDataUnsafe': {'start_param': 'notes'}.jsify(),
    'version': version.toJS,
    'platform': 'android'.toJS,
    'colorScheme': 'dark'.toJS,
    'themeParams': {'bg_color': '#17212b'}.jsify(),
    'isActive': true.toJS,
    'viewportStableHeight': 600.toJS,
    'safeAreaInset': {'top': 44, 'bottom': 34, 'left': 0, 'right': 0}.jsify(),
    'isVersionAtLeast': ((String other) {
      return MiniAppVersions.compare(version, other) >= 0;
    }).toJS,
    'ready': _record('ready'),
    'expand': _record('expand'),
    'disableVerticalSwipes': _record('disableVerticalSwipes'),
    'requestFullscreen': _record('requestFullscreen'),
    'switchInlineQuery': _function(
      [],
      "throw new Error('WebAppInlineModeDisabled');",
    ),
    'onEvent': ((String name, JSFunction handler) {
      _handlers.putIfAbsent(name, () => []).add(handler);
    }).toJS,
    'offEvent': ((String name, JSFunction handler) {
      _handlers[name]?.removeWhere(
        (known) => known.strictEquals(handler).toDart,
      );
    }).toJS,
    'showPopup': ((JSAny? params, JSFunction callback) {
      final message = (params.dartify()! as Map)['message'];
      _calls.add('showPopup $message');
      callback.callAsFunction(null, 'ok'.toJS);
    }).toJS,
    'MainButton': _object({
      'text': 'Continue'.toJS,
      'color': '#2481cc'.toJS,
      'iconCustomEmojiId': false.toJS,
      'isVisible': false.toJS,
      'isActive': true.toJS,
      'setParams': ((JSAny? params) {
        _calls.add('MainButton.setParams ${params.dartify()}');
      }).toJS,
    }),
    'CloudStorage': _object({
      'getItem': ((String key, JSFunction callback) {
        callback.callAsFunction(null, null, 'value of $key'.toJS);
      }).toJS,
      // An error is called back alone: `callback(error)`.
      'setItem': _function(['key', 'value', 'callback'], "callback('QUOTA');"),
    }),
  });
  globalContext['Telegram'] = _object({'WebApp': webApp});
}

void main() {
  test("a page without Telegram's script", () {
    globalContext.delete('Telegram'.toJS);
    expect(TelegramWebApp.isAvailable, isFalse);
    expect(TelegramWebApp.current, throwsStateError);
  });

  test('the fields', () {
    _install('8.0');
    final app = TelegramWebApp.current();
    expect(TelegramWebApp.isAvailable, isTrue);
    expect(identical(TelegramWebApp.current(), app), isTrue);
    expect(app.initData, 'query_id=1&hash=x');
    expect(app.startParam, 'notes');
    expect((app.version, app.platform), ('8.0', 'android'));
    expect(app.colorScheme, MiniAppColorScheme.dark);
    expect(app.themeParams.bgColor, 0xFF17212B);
    expect(app.isActive, isTrue);
    expect(app.isVerticalSwipesEnabled, isTrue);
    expect(app.viewportStableHeight, 600);
    expect(app.safeAreaInset, const MiniAppInsets(top: 44, bottom: 34));
    expect(app.headerColor, isNull);
    expect(app.mainButton.text, 'Continue');
    expect(app.mainButton.color, 0xFF2481CC);
    expect(app.mainButton.iconCustomEmojiId, isNull);
    expect(app.isVersionAtLeast('7.7'), isTrue);
  });

  test('the start policy and events with and without a payload', () async {
    _install('8.0');
    final app = TelegramWebApp.current();
    final start = MiniAppStart(app)
      ..start()
      ..firstFrame();
    expect(_calls, [
      'expand',
      'disableVerticalSwipes',
      'expand',
      'disableVerticalSwipes',
      'ready',
    ]);

    final stable = app.viewportChanged.first;
    _calls.clear();
    _fire(MiniAppEvents.activated);
    _fire(MiniAppEvents.viewportChanged, {'isStateStable': true});
    expect(await stable, isTrue);
    expect(_calls, ['expand', 'disableVerticalSwipes']);

    await start.stop();
    expect(_handlers.values.every((handlers) => handlers.isEmpty), isTrue);
  });

  test('popups, buttons and storages', () async {
    _install('8.0');
    final app = TelegramWebApp.current();
    expect(await app.showPopup(const MiniAppPopupParams(message: 'Hi')), 'ok');
    app.mainButton.setParams(
      const MiniAppBottomButtonParams(text: 'Save', isVisible: true),
    );
    expect(_calls, [
      'showPopup Hi',
      'MainButton.setParams {text: Save, is_visible: true}',
    ]);

    final cloud = MiniAppCloudStorage(app);
    expect(await cloud.read('draft'), 'value of draft');
    await expectLater(
      app.cloudStorage.setItem('draft', 'milk'),
      throwsA(
        isA<MiniAppStorageException>().having(
          (error) => error.error,
          'error',
          'QUOTA',
        ),
      ),
    );
  });

  test('a JavaScript error becomes a Dart StateError', () {
    _install('8.0');
    expect(
      () => TelegramWebApp.current().switchInlineQuery('notes'),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('WebAppInlineModeDisabled'),
        ),
      ),
    );
  });

  test('an older Telegram app is not asked what it lacks', () {
    _install('7.0');
    final app = TelegramWebApp.current()
      ..requestFullscreen()
      ..disableVerticalSwipes();
    expect(_calls, isEmpty);
    expect(
      app.deviceStorage.clear(),
      throwsA(isA<MiniAppUnsupportedError>()),
    );
  });
}
