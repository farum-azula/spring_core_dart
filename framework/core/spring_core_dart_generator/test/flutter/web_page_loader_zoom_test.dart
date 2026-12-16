// spring.flutter.web.loader.zoom: `locked` (the default) puts into the
// page loader's script a lock of the browser's zoom (a pinch, ⌘ or Ctrl
// with the wheel, ⌘ or Ctrl with + and -) that holds only while the loader
// is in the page; `allowed` writes the script without it, the one of a
// page without the lock to the byte. A bad value fails the build naming
// the property. The policies the build writes allow the script the page
// has, by its hash. The lock itself runs in node over a page of its own
// here, and in a real browser in web_page_loader_zoom_web_test.dart.
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/flutter/web_dev_config_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/web_loader_zoom.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader_builder.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _page = '''
<!DOCTYPE html>
<html>
<head>
  <title>App</title>
</head>
<body>
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
''';

const _splash = '''
spring.flutter.theme:
  splash: { title: Hello }
''';

const _noSplash = 'spring.flutter.theme: { seed-color: red }\n';

// The hash of the loader's script without the lock: the script of 0.12.1,
// which a policy written by hand may still name.
const _unlockedHash = "'sha256-MsT7XidyuUte+QLs64HPO/KBzV4DO4qYux8Qq0oDoc0='";

const _zoomEvents = [
  "'wheel'",
  "'gesturestart'",
  "'gesturechange'",
  "'touchmove'",
  "'keydown'",
];

final class _Files implements WebPageFiles {
  _Files(this.files);

  final Map<String, String> files;

  @override
  Future<String?> read(
    BuildStep buildStep,
    String package,
    String path,
  ) async => files[path];

  @override
  Future<void> write(
    BuildStep buildStep,
    String package,
    String path,
    String content,
  ) async => files[path] = content;

  @override
  Future<void> delete(
    BuildStep buildStep,
    String package,
    String path,
  ) async => files.remove(path);
}

final class _DevFiles implements WebDevConfigFiles {
  String? content;

  @override
  Future<String?> read(BuildStep buildStep, String package) async => content;

  @override
  Future<void> write(BuildStep buildStep, String package, String text) async =>
      content = text;

  @override
  Future<void> delete(BuildStep buildStep, String package) async =>
      content = null;
}

Map<String, String> _assets(String yaml, String? web) => {
  'app|pubspec.yaml':
      'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n',
  'app|lib/app.dart': 'void main() {}',
  'app|lib/resources/application.yaml': yaml,
  'app|lib/resources/application-web.properties': ?web,
};

Future<({String page, String? headers, List<String> logs})> _build(
  String yaml, {
  String? web,
}) async {
  final files = _Files({'web/index.html': _page});
  final logs = <String>[];
  await testBuilder(
    WebPageLoaderBuilder(files: files),
    _assets(yaml, web),
    rootPackage: 'app',
    onLog: (record) => logs.add('${record.level.name}: ${record.message}'),
  );
  return (
    page: files.files['web/index.html']!,
    headers: files.files['web/_headers'],
    logs: logs,
  );
}

// The script-src sources of the policy of spa mode the dev server sends.
Future<List<String>> _devScriptSrc(String yaml) async {
  final files = _DevFiles();
  await testBuilder(
    WebDevConfigBuilder(files: files),
    _assets(yaml, 'spring.flutter.security.web.mode=spa\n'),
    rootPackage: 'app',
  );
  final server = (loadYaml(files.content!) as YamlMap)['server'] as YamlMap;
  final policy = [
    for (final header in server['headers'] as YamlList)
      if ((header as YamlMap)['name'] == 'Content-Security-Policy')
        header['value'] as String,
  ].single;
  return policy
      .split('; ')
      .singleWhere((directive) => directive.startsWith('script-src '))
      .split(' ')
      .skip(1)
      .toList();
}

// The text of each inline <script> of [html].
List<String> _scripts(String html) => [
  for (final match in RegExp(
    r'<script>([\s\S]*?)</script>',
  ).allMatches(html))
    match[1]!,
];

Iterable<String> _severe(List<String> logs) =>
    logs.where((line) => line.startsWith('SEVERE'));

final Object _node = Process.runSync('which', ['node']).exitCode == 0
    ? false
    : 'node is not installed';

// Runs [script] in node over a page of its own, whose window keeps its
// listeners, and reports which zoom events it cancels while the loader is
// in the page, and after it is gone: by the hand-off ([handOff]) or taken
// out of the page by other code.
Future<Map<String, Object?>> _run(String script, {bool handOff = true}) async {
  const page = '''
var attributes = {}, listeners = {}, attached = true;
var root = {
  getAttribute: function (n) { return attributes[n] || null; },
  setAttribute: function (n, v) { attributes[n] = v; },
  style: { setProperty: function () {} },
  parentNode: { removeChild: function () { attached = false; root.parentNode = null; } }
};
globalThis.window = globalThis;
globalThis.document = {
  getElementById: function (id) { return id === 'spring-loader' && attached ? root : null; },
  documentElement: { contains: function (node) { return node === root && attached; } }
};
globalThis.requestAnimationFrame = function () {};
globalThis.CustomEvent = function (type, init) { this.type = type; this.detail = init.detail; };
globalThis.addEventListener = function (type, listener, options) {
  (listeners[type] = listeners[type] || []).push({ listener: listener, options: options });
};
globalThis.removeEventListener = function (type, listener) {
  listeners[type] = (listeners[type] || []).filter(function (l) { return l.listener !== listener; });
};
globalThis.dispatchEvent = function () {};
function fire(type, init) {
  var event = { defaultPrevented: false, preventDefault: function () { this.defaultPrevented = true; } };
  for (var key in init) event[key] = init[key];
  (listeners[type] || []).forEach(function (l) { l.listener(event); });
  return event.defaultPrevented;
}
function zoom() {
  return {
    ctrlWheel: fire('wheel', { ctrlKey: true, deltaY: -10 }),
    wheel: fire('wheel', { deltaY: -10 }),
    ctrlPlus: fire('keydown', { key: '+', ctrlKey: true }),
    ctrlEquals: fire('keydown', { key: '=', ctrlKey: true }),
    metaMinus: fire('keydown', { key: '-', metaKey: true }),
    ctrlZero: fire('keydown', { key: '0', ctrlKey: true }),
    plus: fire('keydown', { key: '+' }),
    gestureStart: fire('gesturestart', {}),
    gestureChange: fire('gesturechange', {}),
    pinch: fire('touchmove', { touches: [{}, {}] }),
    swipe: fire('touchmove', { touches: [{}] })
  };
}
function listening() {
  var count = 0;
  ['wheel', 'gesturestart', 'gesturechange', 'touchmove', 'keydown'].forEach(function (type) {
    count += (listeners[type] || []).length;
  });
  return count;
}
''';
  final end = handOff
      ? 'window.springLoaderHandOff();'
      : 'root.parentNode.removeChild(root);';
  final report =
      '''
var shown = zoom(), options = {};
['wheel', 'gesturestart', 'gesturechange', 'touchmove', 'keydown'].forEach(function (type) {
  options[type] = (listeners[type] || []).map(function (l) { return l.options; });
});
var whileShown = listening();
$end
console.log(JSON.stringify({ shown: shown, options: options, listening: whileShown, gone: zoom(), left: listening() }));
process.exit(0);
''';
  final result = await Process.run('node', ['-e', '$page\n$script\n$report']);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return jsonDecode(result.stdout as String) as Map<String, Object?>;
}

void main() {
  group('the build', () {
    test('locked by default: the loader script cancels the zoom '
        'gestures', () async {
      final (:page, headers: _, :logs) = await _build(_splash);
      expect(_scripts(page), [WebPageLoader.script]);
      expect(WebPageLoader.scriptFor(), WebPageLoader.script);
      for (final event in _zoomEvents) {
        expect(WebPageLoader.script, contains(event), reason: event);
      }
      expect(WebPageLoader.script, contains('passive: false'));
      expect(WebPageHead.hashOf(WebPageLoader.script), isNot(_unlockedHash));
      expect(_severe(logs), isEmpty);
    });

    test('locked, said so: the same script', () async {
      final (:page, headers: _, :logs) = await _build(
        '$_splash${WebLoaderZoom.property}: locked\n',
      );
      expect(_scripts(page), [WebPageLoader.script]);
      expect(_severe(logs), isEmpty);
    });

    test('allowed: no lock, the script of a page without one to the '
        'byte', () async {
      final (:page, headers: _, :logs) = await _build(
        '$_splash${WebLoaderZoom.property}: allowed\n',
      );
      final script = WebPageLoader.scriptFor(lockZoom: false);
      expect(_scripts(page), [script]);
      for (final event in ["'gesturestart'", "'touchmove'", "'keydown'"]) {
        expect(script, isNot(contains(event)), reason: event);
      }
      expect(WebPageHead.hashOf(script), _unlockedHash);
      expect(_severe(logs), isEmpty);
    });

    test("the web profile's file decides, in any case", () async {
      final (:page, headers: _, logs: _) = await _build(
        '$_splash${WebLoaderZoom.property}: locked\n',
        web: '${WebLoaderZoom.property}=Allowed\n',
      );
      expect(_scripts(page), [WebPageLoader.scriptFor(lockZoom: false)]);
    });

    test('a bad value fails the build, naming the property and its values; '
        'the zoom stays locked', () async {
      final (:page, headers: _, :logs) = await _build(
        '$_splash${WebLoaderZoom.property}: off\n',
      );
      expect(
        _severe(logs).join('\n'),
        allOf(
          contains("${WebLoaderZoom.property} is 'off'"),
          contains('locked'),
          contains('allowed'),
        ),
      );
      expect(_scripts(page), [WebPageLoader.script]);
    });

    test('with the WebAssembly allow list: locked as well', () async {
      final (:page, headers: _, :logs) = await _build(
        '$_splash'
        'spring.flutter.web.page.wasm-allow-list: { gecko: true }\n',
      );
      final script = WebPageLoader.scriptFor(wasmAllowList: {'gecko': true});
      expect(_scripts(page), [script]);
      expect(script, contains('wasmConfig'));
      expect(script, contains("'gesturestart'"));
      expect(
        WebPageLoader.scriptFor(
          wasmAllowList: {'gecko': true},
          lockZoom: false,
        ),
        isNot(contains("'gesturestart'")),
      );
      expect(_severe(logs), isEmpty);
    });

    test('no splash: nothing locks the zoom', () async {
      final (:page, headers: _, logs: _) = await _build(
        '$_noSplash'
        'spring.flutter.web.page.wasm-allow-list: { gecko: true }\n',
      );
      expect(_scripts(page), [
        WebPageLoader.wasmScript({'gecko': true}),
      ]);
      expect(page, isNot(contains("'gesturestart'")));
    });
  });

  group('the policies allow the script the page has, by its hash', () {
    const policy =
        "spring.flutter.web.content-security-policy: default-src 'self'\n";

    for (final zoom in [null, 'locked', 'allowed']) {
      test('zoom ${zoom ?? 'not set'}', () async {
        final yaml =
            '$_splash$policy'
            '${zoom == null ? '' : '${WebLoaderZoom.property}: $zoom\n'}';
        final (:page, :headers, :logs) = await _build(yaml);
        expect(_severe(logs), isEmpty);
        final script = _scripts(page).single;
        expect(
          script,
          WebPageLoader.scriptFor(lockZoom: zoom != 'allowed'),
        );
        const header = '  Content-Security-Policy: ';
        final sent = headers!
            .split('\n')
            .singleWhere((line) => line.startsWith(header))
            .substring(header.length);
        final scriptSrc = sent
            .split('; ')
            .singleWhere((directive) => directive.startsWith('script-src '))
            .split(' ')
            .skip(1)
            .toSet();
        expect(scriptSrc, {"'self'", WebPageHead.hashOf(script)});
        expect(
          await _devScriptSrc(yaml),
          contains(WebPageHead.hashOf(script)),
        );
      });
    }
  });

  group('in a page', () {
    test(
      'while the loader shows: a pinch, the wheel with Ctrl, Ctrl or ⌘ '
      'with + and - are cancelled; ⌘0 and the rest are not',
      () async {
        final out = await _run(WebPageLoader.script);
        expect(out['shown'], {
          'ctrlWheel': true,
          'wheel': false,
          'ctrlPlus': true,
          'ctrlEquals': true,
          'metaMinus': true,
          'ctrlZero': false,
          'plus': false,
          'gestureStart': true,
          'gestureChange': true,
          'pinch': true,
          'swipe': false,
        });
        final options = out['options']! as Map<String, Object?>;
        for (final type in [
          'wheel',
          'gesturestart',
          'gesturechange',
          'touchmove',
          'keydown',
        ]) {
          expect(options[type], [
            {'capture': true, 'passive': false},
          ], reason: type);
        }
      },
      skip: _node,
    );

    test(
      'after the hand-off nothing is cancelled, and nothing listens',
      () async {
        final out = await _run(WebPageLoader.script);
        expect(out['listening'], 5);
        expect(
          (out['gone']! as Map<String, Object?>).values,
          everyElement(isFalse),
        );
        expect(out['left'], 0);
      },
      skip: _node,
    );

    test(
      'a loader taken out of the page by other code cancels nothing',
      () async {
        final out = await _run(WebPageLoader.script, handOff: false);
        expect(
          (out['gone']! as Map<String, Object?>).values,
          everyElement(isFalse),
        );
      },
      skip: _node,
    );

    test(
      'allowed: nothing is cancelled, nothing listens',
      () async {
        final out = await _run(WebPageLoader.scriptFor(lockZoom: false));
        expect(
          (out['shown']! as Map<String, Object?>).values,
          everyElement(isFalse),
        );
        expect(out['listening'], 0);
      },
      skip: _node,
    );
  });
}
