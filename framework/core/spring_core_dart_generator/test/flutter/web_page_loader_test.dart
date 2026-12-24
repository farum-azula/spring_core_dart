// CSS pieces are adjacent strings without spaces.
// ignore_for_file: missing_whitespace_between_adjacent_strings
// The page loader of the splash: the block in web/index.html (markers,
// rewrite, removal), its CSS from the theme, and the escaping of theme texts.
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:crypto/crypto.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_download.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/flutter/spring_key_files.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader_builder.dart';
import 'package:test/test.dart';

import '../support/package_directories.dart';

const _page = '''
<!DOCTYPE html>
<html>
<head>
  <title>App</title>
</head>
<body class="x">
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
''';

({String? block, KeysDiagnostics diagnostics}) _block(
  String yaml, {
  Map<String, String> files = const {},
}) {
  final diagnostics = KeysDiagnostics();
  final set = ThemeSet.read(
    SpringKeyFiles.readProperties({'application.yml': yaml}, diagnostics),
    diagnostics,
  )!;
  final block = WebPageLoader.generate(
    set,
    diagnostics,
    readFile: (path) => files[path],
  );
  return (block: block, diagnostics: diagnostics);
}

const _doors = r'''
spring.flutter.theme:
  seed-color: '#6750A4'
  tokens:
    neon: { cyan: '#00E5FF', pink: '#FF2E97' }
  loaders:
    neon-doors:
      kind: doors
      phases:
        close: { duration: 500ms, curve: ease-in }
        fill: { progress: true }
      door: { color: '#0B0D14', edge: { color: $neon.cyan, width: 2, glow: 12 } }
      seam:
        width: 6
        fill: $neon.pink
        glow: { color: { color: $neon.pink, alpha: 60% }, blur: 24 }
      web: web/loaders/neon-doors.html
  splash:
    background: { color: '#0B0D14' }
    logo: { source: assets/images/logo.png, size: 96 }
    title: NEON
    loader: neon-doors
''';

const _doorsHtml = '<div class="doors"><i></i></div>';

void main() {
  group('the markers in the page', () {
    test('a new block goes right after <body>, the rest is untouched', () {
      final result = WebPageLoader.apply(_page, 'BLOCK')!;
      expect(
        result,
        _page.replaceFirst('<body class="x">', '<body class="x">\nBLOCK'),
      );
    });

    test('an old block is replaced between its markers', () {
      final once = WebPageLoader.apply(
        _page,
        '${WebPageLoader.startMarker}\nOLD\n${WebPageLoader.endMarker}',
      )!;
      final twice = WebPageLoader.apply(
        once,
        '${WebPageLoader.startMarker}\nNEW\n${WebPageLoader.endMarker}',
      )!;
      expect(twice, contains('NEW'));
      expect(twice, isNot(contains('OLD')));
      expect(
        twice.replaceAll(
          RegExp(
            '<!-- spring:loader:start -->.*?'
            '<!-- spring:loader:end -->',
            dotAll: true,
          ),
          '',
        ),
        _page.replaceFirst('<body class="x">', '<body class="x">\n'),
      );
    });

    test('the same block again changes nothing', () {
      const block =
          '${WebPageLoader.startMarker}\nX\n${WebPageLoader.endMarker}';
      final once = WebPageLoader.apply(_page, block)!;
      expect(WebPageLoader.apply(once, block), once);
    });

    test('no block removes the markers and what is between them', () {
      final once = WebPageLoader.apply(
        _page,
        '${WebPageLoader.startMarker}\nX\n${WebPageLoader.endMarker}',
      )!;
      expect(WebPageLoader.apply(once, null), _page);
    });

    test('no block and no markers leave the page alone', () {
      expect(WebPageLoader.apply(_page, null), _page);
    });

    test('a page without <body> gets the block before </html>', () {
      final result = WebPageLoader.apply('<html></html>', 'B')!;
      expect(result, '<html>B\n</html>');
    });

    test('markers that are not a pair leave the page and say so', () {
      final problems = <String>[];
      const broken = '$_page${WebPageLoader.startMarker}';
      expect(
        WebPageLoader.apply(broken, 'B', problem: problems.add),
        isNull,
      );
      expect(problems.single, contains('not one pair'));
      const reversed = '${WebPageLoader.endMarker}${WebPageLoader.startMarker}';
      expect(WebPageLoader.apply(reversed, 'B', problem: problems.add), isNull);
    });
  });

  group('the block of a theme', () {
    test('no splash, no block', () {
      final diagnostics = KeysDiagnostics();
      final set = ThemeSet.read(
        SpringKeyFiles.readProperties({
          'a.yml': 'spring.flutter.theme: { seed-color: red, splash: ripple }',
        }, diagnostics),
        diagnostics,
      )!;
      expect(
        WebPageLoader.generate(set, diagnostics, readFile: (_) => null),
        isNull,
      );
      expect(WebPageLoader.hasSplash(set), isFalse);
    });

    test("a kind of the app's own: its web file and the CSS variables", () {
      final (:block, :diagnostics) = _block(
        _doors,
        files: {'web/loaders/neon-doors.html': _doorsHtml},
      );
      expect(diagnostics.warnings, isEmpty);
      final text = block!;
      expect(text, startsWith(WebPageLoader.startMarker));
      expect(text, endsWith(WebPageLoader.endMarker));
      expect(text, contains(_doorsHtml));
      for (final fragment in [
        'background:#0b0d14',
        '--door-color:#0b0d14',
        '--door-edge-color:#00e5ff',
        '--door-edge-width:2',
        '--door-edge-glow:12',
        '--seam-width:6',
        '--seam-fill:#ff2e97',
        '--seam-glow-color:rgba(255, 46, 151, 0.6)',
        '--seam-glow-blur:24',
        '--phases-close-duration:500ms',
        '--phases-close-curve:ease-in',
        '--phases-fill-progress:1',
        '--spring-logo-size:96px',
        'src="assets/assets/images/logo.png"',
        '<div class="sl-title">NEON</div>',
        'data-kind="doors"',
      ]) {
        expect(text, contains(fragment), reason: fragment);
      }
      expect(text, isNot(contains('--web')));
      expect(text, isNot(contains('--kind')));
      expect(text, contains('prefers-reduced-motion'));
    });

    test("the script follows Flutter's loader and hands over", () {
      final text = _block(
        _doors,
        files: {'web/loaders/neon-doors.html': ''},
      ).block!;
      expect(text, contains('_flutter'));
      expect(text, contains('onEntrypointLoaded'));
      expect(text, contains('window.springLoaderHandOff = remove'));
      expect(text, contains('flutter-first-frame'));
      // The page loader's clock, for the splash to go on from.
      expect(text, contains('get elapsed()'));
      expect(text, contains('setTimeout(remove, 60000)'));
      expect(text, contains(WebPageLoader.script));
      expect(WebPageLoader.scriptHash, startsWith("'sha256-"));
      // Nothing between the tags but the script: the browser hashes
      // exactly that text, and a policy allows it by scriptHash.
      expect(text, contains('<script>${WebPageLoader.script}</script>'));
    });

    test(
      "the script records the page's stages for the splash",
      () async {
        // A page of its own: the loader's element, Flutter's loader that
        // loads the app and starts the engine, then the hand-off.
        const page = '''
var attributes = {}, events = [];
var root = {
  getAttribute: function (n) { return attributes[n] || null; },
  setAttribute: function (n, v) { attributes[n] = v; },
  style: { setProperty: function () {} }
};
globalThis.window = globalThis;
globalThis.document = { getElementById: function (id) { return id === 'spring-loader' ? root : null; } };
globalThis.requestAnimationFrame = function () {};
globalThis.CustomEvent = function (type, init) { this.type = type; this.detail = init.detail; };
globalThis.addEventListener = function () {};
globalThis.removeEventListener = function () {};
globalThis.dispatchEvent = function (e) { events.push(e.type + ':' + e.detail.stage); };
''';
        const run = '''
window._flutter.loader = {
  load: function (options) {
    return options.onEntrypointLoaded({
      initializeEngine: function () { return Promise.resolve({ runApp: function () {} }); }
    });
  }
};
window._flutter.loader.load({}).then(function () {
  var stages = window.springLoader.stages.map(function (s) { return s.stage; });
  var timed = window.springLoader.stages.every(function (s) { return typeof s.at === 'number'; });
  window.springLoaderHandOff();
  console.log(JSON.stringify({ stages: stages, events: events, timed: timed, attribute: attributes['data-splash-stage'] }));
});
''';
        final result = await Process.run('node', [
          '-e',
          '$page\n${WebPageLoader.script}\n$run',
        ]);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        final out = jsonDecode(result.stdout as String) as Map<String, Object?>;
        expect(out['stages'], ['page', 'engine']);
        expect(out['events'], [
          'spring-splash-stage:page',
          'spring-splash-stage:engine',
        ]);
        expect(out['timed'], isTrue);
        expect(out['attribute'], 'engine');
      },
      skip: Process.runSync('which', ['node']).exitCode == 0
          ? false
          : 'node is not installed',
    );

    test('a fill with a min-duration: when it starts and its minimum', () {
      final text = _block(
        _doors.replaceFirst(
          'fill: { progress: true }',
          'fill: { progress: true, min-duration: 2.5s }',
        ),
        files: {'web/loaders/neon-doors.html': ''},
      ).block!;
      // After close (500 ms), 2.5 s at least; the script reads them.
      expect(text, contains('data-fill-at="500" data-fill-min="2500"'));
      expect(text, contains('--phases-fill-min-duration:2500ms'));
      expect(WebPageLoader.script, contains("getAttribute('data-fill-min')"));
      expect(
        WebPageLoader.script,
        contains('get progress() { return shown; }'),
      );
      // Without one, or after a looping phase, no attributes.
      final plain = _block(
        _doors,
        files: {'web/loaders/neon-doors.html': ''},
      ).block!;
      expect(plain, isNot(contains('data-fill-at="')));
      final looping = _block(
        _doors
            .replaceFirst(
              'close: { duration: 500ms, curve: ease-in }',
              'close: { duration: 500ms, repeat: loop }',
            )
            .replaceFirst(
              'fill: { progress: true }',
              'fill: { progress: true, min-duration: 2.5s }',
            ),
        files: {'web/loaders/neon-doors.html': ''},
      ).block!;
      expect(looping, isNot(contains('data-fill-at="')));
    });

    test("built-in kinds have a CSS form, from the theme's keys", () {
      for (final (kind, keys, marker) in [
        ('spinner', 'size: 48', 'sl-spinner'),
        ('dots', 'count: 4, size: 12', 'sl-dots'),
        ('pulse', 'size: 30', 'sl-pulse'),
        ('bar', 'height: 4', 'sl-bar'),
        ('skeleton', 'radius: 8', 'sl-skeleton'),
      ]) {
        final (:block, :diagnostics) = _block('''
spring.flutter.theme:
  seed-color: '#336699'
  loaders:
    l: { kind: $kind, color: '#ff0000', $keys }
  splash: { loader: l }
''');
        expect(diagnostics.warnings, isEmpty, reason: kind);
        expect(block, contains(marker), reason: kind);
        expect(block, contains('--color:#ff0000'), reason: kind);
      }
      final dots = _block('''
spring.flutter.theme:
  loaders: { l: { kind: dots, count: 4 } }
  splash: { loader: l }
''').block!;
      expect('<span></span>'.allMatches(dots).length, 4);
    });

    test('colors come from the seed when the theme does not declare them', () {
      final text = _block('''
spring.flutter.theme:
  seed-color: '#6750A4'
  loaders: { l: { kind: spinner } }
  splash: { loader: l }
''').block!;
      // The background is the surface role, the loader the primary one.
      expect(text, contains('background:#'));
      expect(text, contains('var(--color,#'));
    });

    test('a custom kind without a web file shows a bar and warns', () {
      final (:block, :diagnostics) = _block('''
spring.flutter.theme:
  loaders: { l: { kind: doors } }
  splash: { loader: l }
''');
      expect(block, contains('sl-bar'));
      expect(diagnostics.warnings.single, contains('no `web:` file'));
    });

    test('a missing or unsafe web file is a warning', () {
      for (final path in ['web/x.html', '../x.html', '/etc/x', r'C:\x.html']) {
        final (:block, :diagnostics) = _block('''
spring.flutter.theme:
  loaders: { l: { kind: doors, web: '${path.replaceAll(r'\', r'\\')}' } }
  splash: { loader: l }
''');
        expect(block, isNotNull);
        expect(diagnostics.warnings, isNotEmpty, reason: path);
      }
    });

    test('a loader the splash does not find is a warning', () {
      final (:block, :diagnostics) = _block('''
spring.flutter.theme:
  splash: { title: Hi, loader: nope }
''');
      expect(block, contains('Hi'));
      expect(diagnostics.warnings.single, contains('"nope"'));
    });

    test(
      'a system theme gets a dark override when the dark splash differs',
      () {
        final text = _block('''
spring.flutter.theme:
  splash: { background: { color: '#ffffff' }, title: Hi }
  themes:
    dark:
      splash: { background: { color: '#000000' } }
''').block!;
        expect(text, contains('background:#ffffff'));
        expect(
          text,
          contains(
            '@media (prefers-color-scheme:dark)'
            '{#spring-loader{background:#000000',
          ),
        );
      },
    );

    test('a named active theme is the only one', () {
      final text = _block('''
spring.flutter.theme:
  active: ocean
  splash: { background: { color: '#ffffff' } }
  themes:
    ocean:
      splash: { background: { color: '#003366' } }
''').block!;
      expect(text, contains('background:#003366'));
      expect(text, isNot(contains('prefers-color-scheme')));
    });

    test('a gradient background', () {
      final text = _block('''
spring.flutter.theme:
  splash:
    background:
      gradient: { type: linear, begin: top, end: bottom, colors: ['#000000', '#ffffff'], stops: [0, 1] }
''').block!;
      expect(text, contains('linear-gradient(180deg,#000000 0%,#ffffff 100%)'));
    });

    test('references and color objects are resolved', () {
      final text = _block(r'''
spring.flutter.theme:
  colors: { primary: '#102030' }
  loaders:
    l:
      kind: bar
      color: $colors.primary
      track: { color: $colors.primary, alpha: 20% }
  splash: { loader: l }
''').block!;
      expect(text, contains('--color:#102030'));
      expect(text, contains('--track:rgba(16, 32, 48, 0.2)'));
    });
  });

  group('no injection from the theme', () {
    const evil = '</style><script>alert(1)</script>';

    test('the title is HTML text', () {
      final text = _block('''
spring.flutter.theme:
  splash: { title: '$evil &amp; "quoted"' }
''').block!;
      expect(text, isNot(contains('<script>alert(1)')));
      expect(text, contains('&lt;/style&gt;&lt;script&gt;alert(1)'));
      expect(text, contains('&amp;amp;'));
    });

    test('a list of colors gives its first as well, to close a circle', () {
      final text = _block(
        '''
spring.flutter.theme:
  loaders:
    l: { kind: doors, edge: { colors: ['#ff0000', '#00ff00', '#0000ff'] }, web: web/x.html }
  splash: { loader: l }
''',
        files: {'web/x.html': ''},
      ).block!;
      expect(text, contains('--edge-colors:#ff0000,#00ff00,#0000ff'));
      expect(text, contains('--edge-colors-first:#ff0000'));
    });

    test('a text key of a loader is a CSS string', () {
      final text = _block(
        '''
spring.flutter.theme:
  loaders:
    l: { kind: doors, label: '$evil', quote: 'a"b\\c', web: web/x.html }
  splash: { loader: l }
''',
        files: {'web/x.html': ''},
      ).block!;
      expect(text, isNot(contains('<script>alert(1)')));
      expect(text, isNot(contains('</style><script>')));
      expect(text, contains(r'--label:"\3C /style\3E \3C script\3E alert(1)'));
      expect(text, contains(r'--quote:"a\22 b\5C c"'));
    });

    test('a key name cannot leave the property', () {
      final text = _block(
        '''
spring.flutter.theme:
  loaders:
    l: { kind: doors, 'a;b}c': 1, web: web/x.html }
  splash: { loader: l }
''',
        files: {'web/x.html': ''},
      ).block!;
      expect(text, isNot(contains('a;b')));
      expect(text, contains('--a-b-c:1'));
    });

    test('the logo is an asset, http(s) or an image data URL', () {
      for (final source in [
        'javascript:alert(1)',
        'file:///etc/passwd',
        '//evil.example/x.png',
        '../secret.png',
      ]) {
        final (:block, :diagnostics) = _block('''
spring.flutter.theme:
  splash: { logo: { source: '$source' }, title: T }
''');
        expect(block, isNot(contains('<img')), reason: source);
        expect(diagnostics.warnings.single, contains('no logo'));
      }
      final text = _block('''
spring.flutter.theme:
  splash: { logo: { source: 'https://cdn.example.com/a.png?x="1"&y=2' } }
''').block!;
      expect(
        text,
        contains(
          'src="https://cdn.example.com/a.png?x=&quot;1&quot;&amp;y=2"',
        ),
      );
    });

    test('the kind name is an attribute value', () {
      final text = _block(
        '''
spring.flutter.theme:
  loaders: { l: { kind: 'x" onload="alert(1)', web: web/x.html } }
  splash: { loader: l }
''',
        files: {'web/x.html': ''},
      ).block!;
      expect(text, isNot(contains('" onload="')));
    });
  });

  group('the builder', () {
    Future<(String?, List<String>)> run({
      required String? page,
      String? yaml,
      Map<String, String> web = const {},
      Map<String, String> packages = const {},
      String pubspec =
          'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n',
      BuildFetch? fetch,
      PackageDirectories? directories,
    }) async {
      final files = _Files({
        'web/index.html': ?page,
        ...web,
      });
      final logs = <String>[];
      await testBuilder(
        WebPageLoaderBuilder(
          files: files,
          fetch: fetch,
          packageDirectories: directories,
        ),
        {
          'app|pubspec.yaml': pubspec,
          'app|lib/app.dart': 'void main() {}',
          'app|lib/resources/application.yaml': ?yaml,
          ...packages,
        },
        rootPackage: 'app',
        onLog: (record) => logs.add('${record.level.name}: ${record.message}'),
      );
      return (files.files['web/index.html'], logs);
    }

    const yaml = '''
spring.flutter.theme:
  splash: { title: Hello }
''';

    test('writes the block, rewrites it, and removes it', () async {
      final (written, _) = await run(page: _page, yaml: yaml);
      expect(written, contains(WebPageLoader.startMarker));
      expect(written, contains('Hello'));
      expect(written, startsWith('<!DOCTYPE html>'));
      final (again, _) = await run(page: written, yaml: yaml);
      expect(again, written);
      final (removed, _) = await run(
        page: written,
        yaml: 'spring.flutter.theme: { seed-color: red }',
      );
      // The loader is gone; the theme's colors and Flutter's viewport stay
      // the page's.
      expect(
        removed!
            .replaceFirst(
              RegExp(
                '\\s*${WebPageHead.themeColorStart}[\\s\\S]*?'
                '${WebPageHead.themeColorEnd}',
              ),
              '',
            )
            .replaceFirst(
              '\n  <meta name="viewport" content="${WebPageHead.viewport}">',
              '',
            )
            .replaceFirst(
              RegExp(
                '\\s*${WebPageHead.backgroundStart}[\\s\\S]*?'
                '<!-- spring:page:background:end -->',
              ),
              '',
            )
            .replaceFirst(
              RegExp(
                '\\s*${WebPageHead.touchStart}[\\s\\S]*?'
                '${WebPageHead.touchEnd}',
              ),
              '',
            ),
        _page,
      );
    });

    test('the head and the manifest from spring.flutter.app.* and the '
        'theme', () async {
      const template = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="description" content="A new Flutter project.">
  <meta name="apple-mobile-web-app-title" content="app">
  <title>app</title>
</head>
<body></body>
</html>
''';
      final files = _Files({
        'web/index.html': template,
        'web/manifest.json':
            '{"name": "app", "short_name": "app", "start_url": ".", '
            '"description": "A new Flutter project.", '
            '"theme_color": "#0175C2", "background_color": "#0175C2"}',
      });
      await testBuilder(
        WebPageLoaderBuilder(files: files),
        {
          'app|pubspec.yaml':
              'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n',
          'app|lib/app.dart': 'void main() {}',
          'app|lib/resources/application.yaml': '''
spring.flutter.app:
  title: Books & more
  description: A shop of "books".
spring.flutter.theme:
  colors: { primary: '#336699', surface: '#fafafa' }
''',
        },
        rootPackage: 'app',
      );
      final page = files.files['web/index.html']!;
      expect(page, contains('<title>Books &amp; more</title>'));
      expect(
        page,
        contains(
          '<meta name="description" content="A shop of &quot;books&quot;.">',
        ),
      );
      expect(
        page,
        contains(
          '<meta name="apple-mobile-web-app-title" content="Books &amp; more">',
        ),
      );
      // The theme follows the system: a tag for the light and one for the
      // dark theme.
      expect(
        page,
        contains(
          '<meta name="theme-color" content="#336699" '
          'media="(prefers-color-scheme: light)">',
        ),
      );
      expect(page, contains('media="(prefers-color-scheme: dark)"'));
      expect(page, contains('@media (prefers-color-scheme:dark){html,body'));
      final manifest =
          jsonDecode(files.files['web/manifest.json']!) as Map<String, Object?>;
      expect(manifest, {
        'name': 'Books & more',
        'short_name': 'Books & more',
        'start_url': '.',
        'description': 'A shop of "books".',
        'theme_color': '#336699',
        'background_color': '#fafafa',
      });
    });

    test("the web profile's theme wins over the file without one, as in "
        'the browser', () async {
      final files = _Files({
        'web/index.html': '<!DOCTYPE html>\n<html>\n<head>\n</head>\n<body></body>\n</html>\n',
      });
      await testBuilder(
        WebPageLoaderBuilder(files: files),
        {
          'app|pubspec.yaml':
              'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n',
          'app|lib/app.dart': 'void main() {}',
          'app|lib/resources/application.yaml':
              "spring.flutter.theme.colors.primary: '#111111'\n",
          'app|lib/resources/application-web.yaml':
              "spring.flutter.theme.colors.primary: '#222222'\n",
        },
        rootPackage: 'app',
      );
      expect(
        files.files['web/index.html'],
        contains(
          '<meta name="theme-color" content="#222222" '
          'media="(prefers-color-scheme: light)">',
        ),
      );
    });

    test('a package that does not use the starter is left alone', () async {
      final (written, _) = await run(
        page: _page,
        yaml: yaml,
        pubspec: 'name: app\n',
      );
      expect(written, _page);
    });

    test('no page, nothing is created', () async {
      final (written, _) = await run(page: null, yaml: yaml);
      expect(written, isNull);
    });

    test('the web file is read from the app directory', () async {
      final (written, logs) = await run(
        page: _page,
        yaml: '''
spring.flutter.theme:
  loaders: { l: { kind: doors, web: web/l.html } }
  splash: { loader: l }
''',
        web: {'web/l.html': '<p class="mine"></p>'},
      );
      expect(written, contains('<p class="mine"></p>'));
      expect(logs.where((l) => l.startsWith('WARNING')), isEmpty);
    });

    test("the web file is read from the app's lib/resources/ first, as a "
        "dependency's", () async {
      final (written, logs) = await run(
        page: _page,
        yaml: '''
spring.flutter.theme:
  loaders: { l: { kind: doors, web: loaders/l.html } }
  splash: { loader: l }
''',
        web: {'lib/resources/loaders/l.html': '<p class="resource"></p>'},
      );
      expect(written, contains('<p class="resource"></p>'));
      expect(logs.where((l) => l.startsWith('WARNING')), isEmpty);
    });

    test('the web file may be of the package that ships the theme, which '
        'the app has through another one', () async {
      final (written, logs) = await run(
        page: _page,
        yaml: 'spring.config.import: resources:themes/neon.yml\n',
        pubspec:
            'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n'
            '  brand: any\n',
        packages: {
          'brand|pubspec.yaml': 'name: brand\ndependencies:\n  neon: any\n',
          'neon|pubspec.yaml': 'name: neon\n',
          'neon|lib/resources/themes/neon.yml':
              'spring.flutter.theme:\n'
              '  loaders: { l: { kind: doors, web: loaders/l.html } }\n'
              '  splash: { loader: l }\n',
          'neon|lib/resources/loaders/l.html': '<p class="neon"></p>',
        },
      );
      expect(written, contains('<p class="neon"></p>'));
      expect(logs.where((l) => l.startsWith('WARNING')), isEmpty);
    });

    group("the page has the look a browser's start gives it:", () {
      // What the last build of [pageOf] logged, each with its level.
      final logged = <String>[];
      setUp(logged.clear);

      // The page and `web/_headers` of an app with [own] files in
      // lib/resources/ and the package `kit` of [files], which every start
      // reads the `application` files of when it is [autoConfigured].
      Future<({String page, String headers})> pageOf(
        Map<String, String> own,
        Map<String, String> files, {
        bool autoConfigured = false,
      }) async {
        final kit = {
          'pubspec.yaml': 'name: kit\n',
          'lib/kit.dart': '',
          for (final MapEntry(key: path, value: text) in files.entries)
            'lib/resources/$path': text,
          if (autoConfigured) 'lib/spring_auto_configuration.dart': '',
        };
        final web = {'web/index.html': _page};
        await testBuilder(
          WebPageLoaderBuilder(
            files: _Files(web),
            packageDirectories: packagesOnDisk({'app': const {}, 'kit': kit}),
          ),
          {
            'app|pubspec.yaml':
                'name: app\ndependencies:\n'
                '  spring_boot_starter_flutter: any\n  kit: any\n',
            'app|lib/app.dart': 'void main() {}',
            for (final MapEntry(key: path, value: text) in own.entries)
              'app|lib/resources/$path': text,
            for (final MapEntry(key: path, value: text) in kit.entries)
              'kit|$path': text,
          },
          rootPackage: 'app',
          onLog: (record) =>
              logged.add('${record.level.name}: ${record.message}'),
        );
        return (
          page: web['web/index.html']!,
          headers: web['web/_headers'] ?? '',
        );
      }

      const policy = {
        'application-web.properties':
            "spring.flutter.web.content-security-policy=script-src 'self'\n",
      };
      const splash =
          'spring.flutter.theme:\n'
          '  colors: { primary: "#fafafa" }\n'
          '  loaders: { gate: { kind: doors, web: loaders/gate.html } }\n'
          '  splash: { loader: gate }\n';
      const theme = {
        'themes/neon.yml': 'spring.flutter.theme.colors.primary: "#101010"\n',
        'themes/neon-light.yml': splash,
        'loaders/gate.html': '<p class="gate"></p>',
      };
      const themeColor = '<meta name="theme-color" content=';
      String primary(String value) =>
          'spring.flutter.theme.colors.primary: $value\n';

      test("a theme beside the package's one that the app imports is not "
          'taken', () async {
        final (:page, :headers) = await pageOf({
          'application.yml':
              'spring.config.import: resources:themes/neon.yml\n',
          ...policy,
        }, theme);
        expect(page, contains('$themeColor"#101010"'));
        expect(page, isNot(contains('#fafafa')));
        expect(page, isNot(contains(WebPageLoader.startMarker)));
        expect(headers, isNot(contains('sha256-')));
      });

      test('nor when a profile of the app names it, which no browser '
          'starts with', () async {
        final (:page, :headers) = await pageOf({
          'application.yml':
              'spring.config.import: resources:themes/neon.yml\n',
          'application-light.yml': 'app.a: 1\n',
          ...policy,
        }, theme);
        expect(page, contains('$themeColor"#101010"'));
        expect(page, isNot(contains(WebPageLoader.startMarker)));
        expect(headers, isNot(contains('sha256-')));
      });

      test('it is when the app switches the profile on', () async {
        final (:page, :headers) = await pageOf({
          'application.yml':
              'spring.config.import: resources:themes/neon.yml\n'
              'spring.profiles.include: light\n',
          ...policy,
        }, theme);
        expect(page, contains('$themeColor"#fafafa"'));
        expect(page, contains('class="gate"'));
        expect(headers, contains('sha256-'));
      });

      test('of the files it reads the one that wins is taken, whatever their '
          'names, and none wins that it does not read', () async {
        String color(String value) =>
            'spring.flutter.theme.colors.primary: "$value"\n';
        for (final own in [
          {
            'themes/neon.yml': color('#202020'),
            'themes/neon-web.yml': color('#101010'),
          },
          {
            'themes/neon.yml': color('#101010'),
            'themes/neon-light.yml': color('#202020'),
            'themes/ocean.yml': color('#303030'),
          },
          {
            'themes/neon.yml': color('#202020'),
            'application-web.yml': color('#101010'),
            'application-windows.yml': color('#303030'),
          },
        ]) {
          final (:page, headers: _) = await pageOf({
            'application.yml': 'spring.config.import: themes/neon.yml\n',
            ...policy,
            ...own,
          }, const {});
          expect(page, contains('$themeColor"#101010"'), reason: '${own.keys}');
        }
      });

      test('a document takes its colors from what it imports, and a later '
          'one wins over both', () async {
        String color(String value) =>
            'spring.flutter.theme.colors.primary: "$value"\n';
        String import(String location) => 'spring.config.import: $location\n';
        String of(String profile) =>
            'spring.config.activate.on-profile: "$profile"\n';
        final light = color('#fafafa');
        final dark = color('#101010');
        for (final MapEntry(key: reason, value: own) in {
          'a path with dots': {
            'application.yml': import('./themes/neon.yml') + light,
            'themes/neon.yml': import('../palette.yml') + light,
            'palette.yml': dark,
          },
          'a location with dots': {
            'application.yml': import('resources:./themes//neon.yml') + light,
            'themes/neon.yml': dark,
          },
          'a later document': {
            'application.yml': '${import('themes/neon.yml')}---\n$dark',
            'themes/neon.yml': light,
          },
          'an import of a later document': {
            'application.yml': '$light---\n${import('app.yml')}',
            'app.yml': dark,
          },
          'the last of two imports': {
            'application.yml': import('b.yml, a.yml'),
            'a.yml': dark,
            'b.yml': light,
          },
          'an import for the released app': {
            'application.yml': light,
            'application-release.yml': import('app.yml'),
            'application-web.yml': light,
            'app.yml': dark,
          },
          'a document for the released app': {
            'application.yml':
                '$light---\n${of('web & release')}${import('app.yml')}',
            'app.yml': dark,
          },
          'an import for a profile of the app': {
            'application.yml': light,
            'application-prod.yml': import('app.yml'),
            'app.yml': dark,
          },
          "the web's variant of what a profile of the app imports": {
            'application.yml': light,
            'application-prod.yml': import('themes/neon.yml') + light,
            'themes/neon.yml': light,
            'themes/neon-web.yml': dark,
          },
          'web over a profile of the app': {
            'application.yml': light,
            'application-windows.yml': import('app.yml'),
            'application-web.yml': dark,
            'app.yml': light,
          },
          'a document for any profile but one of the app': {
            'application.yml': '$light---\n${of('!dev')}$dark',
            'application-dev.yml': 'app.a: 1\n',
          },
          'a document for any other profile over that of a profile': {
            'application.yml':
                'app.a: 1\n---\n${of('dev')}$light---\n${of('!dev')}$dark',
            'application-dev.yml': light,
          },
          'what is imported for any other profile': {
            'application.yml':
                '${of('dev')}${import('zz.yml')}---\n'
                '${of('!dev')}${import('app.yml')}',
            'app.yml': dark,
            'zz.yml': light,
          },
          'no import for another platform': {
            'application.yml': import('app.yml'),
            'application-ios.yml': import('zz.yml') + light,
            'app.yml': dark,
            'zz.yml': light,
          },
          'no document for another platform or build mode': {
            'application.yml':
                '$dark---\n${of('mobile | desktop | debug')}'
                '${import('zz.yml')}$light',
            'zz.yml': light,
          },
          'a profile the files switch on over the released app': {
            'application.yml': 'spring.profiles.active: staging\n$light',
            'application-release.yml': light,
            'application-staging.yml': dark,
          },
          'a profile of the group of web over it': {
            'application.yml': 'spring.profiles.group.web: wide\n$light',
            'application-web.yml': light,
            'application-wide.yml': dark,
          },
          'the released app over a profile of the app': {
            'application.yml': light,
            'application-prod.yml': light,
            'application-release.yml': dark,
          },
          'the released app over a profile of the app, whatever profile the '
              'files switch on': {
            'application.yml': 'spring.profiles.include: common\n$light',
            'application-common.yml': 'app.a: 1\n',
            'application-dev.yml': light,
            'application-release.yml': dark,
          },
          'a profile of the app over a document for any other profile': {
            'application.yml': 'app.a: 1\n---\n${of('!dev')}$light',
            'application-dev.yml': 'app.a: 1\n',
            'application-prod.yml': dark,
          },
          'a theme file of the app for a profile of it': {
            'application.yml': import('themes/neon.yml') + light,
            'application-prod.yml': 'app.a: 1\n',
            'themes/neon.yml': light,
            'themes/neon-prod.yml': dark,
          },
          'a document that wants two profiles of the app': {
            'application.yml':
                '$light---\n${of('eu & prod')}${import('app.yml')}',
            'app.yml': dark,
          },
          'a profile that a document of the app is for': {
            'application.yml': '$light---\n${of('eu')}${import('app.yml')}',
            'app.yml': dark,
          },
          'no document that is not for the released app': {
            'application.yml': '$dark---\n${of('!release')}$light',
          },
          'the last of the profiles, when the files of one are broken': {
            'application.yml': light,
            'application-dev.yml': import('broken.yml'),
            'application-eu.yml': light,
            'application-prod.yml': import('app.yml'),
            'app.yml': dark,
            'broken.yml': 'spring: [\n',
          },
          'by the names, when no start can read the files': {
            'application.yml': import('broken.yml') + light,
            'application-web.yml': dark,
            'broken.yml': 'spring: [\n',
            'zz.yml': light,
          },
          'no file above the root, which no start finds': {
            'application.yml': '${import('"optional:../app.yml"')}$dark',
            'app.yml': light,
          },
        }.entries) {
          final (:page, headers: _) = await pageOf({
            ...policy,
            ...own,
          }, const {});
          expect(page, contains('$themeColor"#101010"'), reason: reason);
        }
      });

      test("a package's theme that a profile of the app imports by its name is "
          'taken, though it is beside another one', () async {
        final (:page, headers: _) = await pageOf({
          'application.yml':
              'spring.config.import: resources:themes/neon.yml\n',
          'application-prod.yml':
              'spring.config.import: resources:themes/neon-light.yml\n',
        }, theme);
        expect(page, contains('$themeColor"#fafafa"'));
        expect(page, contains('class="gate"'));
      });

      test("a package's theme that a profile of an app imports, which says "
          'nothing else, is on the page', () async {
        final (:page, headers: _) = await pageOf({
          'application-prod.yml':
              'spring.config.import: resources:themes/neon-light.yml\n',
        }, theme);
        expect(page, contains('$themeColor"#fafafa"'));
        expect(page, contains('class="gate"'));
      });

      test(
        "a package's theme that only a released app imports has its splash "
        'on the page, and its script in the headers',
        () async {
          for (final own in [
            {
              'application-release.yml':
                  'spring.config.import: resources:themes/neon-light.yml\n',
            },
            {
              'application.yml':
                  'spring.config.activate.on-profile: release\n'
                  'spring.config.import: ./themes/neon-light.yml\n',
            },
          ]) {
            final (:page, :headers) = await pageOf({...policy, ...own}, theme);
            expect(page, contains('$themeColor"#fafafa"'), reason: '$own');
            expect(page, contains('class="gate"'), reason: '$own');
            expect(headers, contains('sha256-'), reason: '$own');
          }
        },
      );

      test("a package's file for another profile is not taken", () async {
        final (:page, headers: _) = await pageOf(
          {
            'application.yml':
                'spring.flutter.theme.colors.primary: "#101010"\n',
            ...policy,
          },
          {
            'application.yml': 'kit.timeout: 5s\n',
            'application-dev.yml':
                'spring.flutter.theme.colors.primary: "#fafafa"\n',
          },
          autoConfigured: true,
        );
        expect(page, contains('$themeColor"#101010"'));
        expect(page, isNot(contains('#fafafa')));
      });

      test("a package's theme that a profile of the app imports has its file "
          'for the web too, and no document for a profile the app does not '
          'name', () async {
        const light = 'spring.flutter.theme.colors.primary: "#fafafa"\n';
        const dark = 'spring.flutter.theme.colors.primary: "#101010"\n';
        for (final theme in [
          {'themes/kit.yml': light, 'themes/kit-web.yml': dark},
          {
            'themes/kit.yml':
                '$dark---\nspring.config.activate.on-profile: lab\n$light',
          },
        ]) {
          final (:page, headers: _) = await pageOf({
            'application.yml': light,
            'application-prod.yml':
                'spring.config.import: resources:themes/kit.yml\n',
            ...policy,
          }, theme);
          expect(page, contains('$themeColor"#101010"'), reason: '$theme');
        }
      });

      test('a color that is a placeholder has the value that the documents '
          'such a start reads give it, as the start takes them', () async {
        const light = 'brand.color: "#fafafa"\n';
        const dark = 'brand.color: "#101010"\n';
        const notReleased =
            '---\nspring.config.activate.on-profile: "!release"\n';
        for (final MapEntry(key: reason, value: own) in {
          'a property of the same file': {
            'application.yml': dark + primary(r'${brand.color}'),
          },
          'a default': {
            'application.yml': primary(r'"${BRAND_COLOR:#101010}"'),
          },
          'a property of a file for the web': {
            'application.yml': light + primary(r'${brand.color}'),
            'application-web.yml': dark,
          },
          'a property of a profile of the app': {
            'application.yml': light + primary(r'${brand.color}'),
            'application-prod.yml': dark,
          },
          'a placeholder in the value of another': {
            'application.yml':
                'brand.dark: "#101010"\n'
                '${primary(r'${brand.color}')}'
                r'brand.color: ${brand.dark}',
          },
          'a name written another way in the document that wins': {
            'application.yml':
                'brand.primary-color: "#fafafa"\n'
                '${primary(r'${brand.primary-color}')}',
            'application-web.yml': 'brand.primaryColor: "#101010"\n',
          },
          'its default, over the documents no such start reads': {
            'application.yml':
                primary(r'"${brand.color:#101010}"') + notReleased + light,
            'application-debug.yml': light,
            'application-ios.yml': light,
            'samples/other.yml': light,
          },
        }.entries) {
          final (:page, headers: _) = await pageOf({
            ...policy,
            ...own,
          }, const {});
          expect(page, contains('$themeColor"#101010"'), reason: reason);
        }
      });

      test('a color that only the start knows, or that names itself, is the '
          "theme's default on the page", () async {
        for (final value in [r'${BRAND_COLOR}', r'${brand.color}']) {
          final (:page, headers: _) = await pageOf({
            'application.yml': primary(value) + r'brand.color: ${brand.color}',
            ...policy,
          }, const {});
          expect(page, contains(themeColor), reason: value);
          expect(page, isNot(contains(r'${')), reason: value);
        }
      });

      test('a color that only a document no such start reads gives is the '
          "theme's default on the page", () async {
        const light = 'brand.color: "#fafafa"\n';
        for (final MapEntry(key: reason, value: own) in {
          'a file of a debug run': {
            'application.yml': primary(r'${brand.color}'),
            'application-debug.yml': light,
          },
          'a file of another platform': {
            'application.yml': primary(r'${brand.color}'),
            'application-ios.yml': light,
          },
          'a document that is not for a released app': {
            'application.yml':
                '${primary(r'${brand.color}')}---\n'
                'spring.config.activate.on-profile: "!release"\n$light',
          },
        }.entries) {
          final (:page, headers: _) = await pageOf({
            ...policy,
            ...own,
          }, const {});
          expect(page, contains(themeColor), reason: reason);
          expect(page, isNot(contains('#fafafa')), reason: reason);
          expect(page, isNot(contains(r'${')), reason: reason);
        }
      });

      test('the title, the description and the settings of the page are '
          'those of a released app', () async {
        final (:page, :headers) = await pageOf({
          'application.yml':
              'spring.flutter.app.title: Draft\n'
              '---\n'
              'spring.config.activate.on-profile: "!release"\n'
              'spring.flutter.app.description: A draft\n',
          'application-web.yml': 'spring.flutter.app.description: Books\n',
          'application-release.yml':
              'spring.flutter.app.title: Shop\n'
              'spring.flutter.web.page.translate: false\n'
              'spring.flutter.web.page.swipe-to-close: false\n',
          ...policy,
        }, const {});
        expect(page, contains('<title>Shop</title>'));
        expect(page, contains('<meta name="description" content="Books">'));
        expect(page, contains('translate="no"'));
        expect(page, contains(WebPageHead.swipeScript));
        expect(headers, contains(WebPageHead.hashOf(WebPageHead.swipeScript)));
        expect(logged.where((line) => line.startsWith('WARNING')), isEmpty);
      });

      test('a setting that only the start knows is not set, the others '
          'are', () async {
        final (:page, :headers) = await pageOf({
          'application.yml':
              'spring.flutter.app.description: Books\n'
              'spring.flutter.web.page.swipe-to-close: false\n'
              'spring.flutter.web.page.max-pixel-ratio: 2\n',
          'application-release.yml':
              r'spring.flutter.app.title: ${APP_TITLE}'
              '\n',
          ...policy,
        }, const {});
        expect(page, isNot(contains(r'${APP_TITLE}')));
        expect(page, contains('<meta name="description" content="Books">'));
        expect(page, contains(WebPageHead.swipeScript));
        expect(page, contains(WebPageHead.pixelRatioScript(2)));
        expect(headers, contains(WebPageHead.hashOf(WebPageHead.swipeScript)));
        expect(
          headers,
          contains(WebPageHead.hashOf(WebPageHead.pixelRatioScript(2))),
        );
      });

      test(
        'files that a released app cannot read leave the title, the '
        'description and the settings unset, and the build says why',
        () async {
          final (:page, :headers) = await pageOf({
            'application.yml':
                'spring.flutter.app.title: Shop\n'
                'spring.flutter.web.page.swipe-to-close: false\n',
            'application-release.yml': 'spring.profiles.active: prod\n',
            ...policy,
          }, const {});
          expect(page, isNot(contains('<title>Shop</title>')));
          expect(page, isNot(contains(WebPageHead.swipeScript)));
          expect(
            headers,
            isNot(contains(WebPageHead.hashOf(WebPageHead.swipeScript))),
          );
          expect(
            logged.join('\n'),
            allOf(
              contains('WARNING'),
              contains('a released app cannot read the configuration'),
              contains("'spring.profiles.active'"),
              contains('application-release.yml'),
            ),
          );
        },
      );

      test("the app's properties win over a package's YAML", () async {
        final (:page, headers: _) = await pageOf(
          {
            'application.properties':
                'spring.flutter.app.title=Mine\n'
                'spring.flutter.theme.colors.primary=#101010\n',
            ...policy,
          },
          {
            'application.yml':
                'spring.flutter.app.title: Kit\n'
                'spring.flutter.theme.colors.primary: "#fafafa"\n',
          },
          autoConfigured: true,
        );
        expect(page, contains('<title>Mine</title>'));
        expect(page, contains('$themeColor"#101010"'));
      });
    });

    group('a web: address, downloaded at build time', () {
      String yamlOf(String web, [String? pin]) =>
          '''
spring.flutter.theme:
  loaders:
    l:
      kind: doors
      web: '$web'
${pin == null ? '' : "      sha256: '$pin'"}
  splash: { loader: l }
''';
      const html = '<p class="shared"></p>';
      final digest = sha256.convert(utf8.encode(html)).toString();
      final stamp = DateTime.now().microsecondsSinceEpoch;

      test('https and github:, without a pin', () async {
        final asked = <Uri>[];
        Future<String?> fetch(Uri uri) async {
          asked.add(uri);
          return html;
        }

        var (written, logs) = await run(
          page: _page,
          yaml: yamlOf('https://loaders.example/$stamp/a.html'),
          fetch: fetch,
        );
        expect(written, contains(html));
        expect(logs.where((l) => l.startsWith('WARNING')), isEmpty);
        (written, logs) = await run(
          page: _page,
          yaml: yamlOf('github:farum-azula/themes/loaders/$stamp.html@v1'),
          fetch: fetch,
        );
        expect(written, contains(html));
        expect(
          asked.last.toString(),
          'https://raw.githubusercontent.com/farum-azula/themes/v1/loaders/$stamp.html',
        );
        expect(written, isNot(contains('--sha256')));
      });

      test('a pin: the right digest is used, another one refused', () async {
        var (written, logs) = await run(
          page: _page,
          yaml: yamlOf('https://loaders.example/$stamp/b.html', digest),
          fetch: (_) async => html,
        );
        expect(written, contains(html));
        expect(written, isNot(contains('--sha256')));
        (written, logs) = await run(
          page: _page,
          yaml: yamlOf('https://loaders.example/$stamp/c.html', digest),
          fetch: (_) async => '<p class="changed"></p>',
        );
        expect(written, isNot(contains('changed')));
        expect(logs.join('\n'), contains('does not have the SHA-256'));
      });

      test('http: refused unless spring.remote.allow-insecure', () async {
        final web = 'http://loaders.lan/$stamp/e.html';
        var (written, logs) = await run(
          page: _page,
          yaml: yamlOf(web),
          fetch: (_) async => html,
        );
        expect(written, isNot(contains(html)));
        expect(
          logs.where((l) => l.startsWith('SEVERE')).join('\n'),
          allOf(contains('not secure'), contains(web)),
        );
        for (final value in ['true', 'on', 'yes', '"1"']) {
          (written, logs) = await run(
            page: _page,
            yaml: 'spring.remote.allow-insecure: $value\n${yamlOf(web)}',
            fetch: (_) async => html,
          );
          expect(written, contains(html), reason: value);
          expect(logs.where((l) => l.startsWith('SEVERE')), isEmpty);
        }
        // The build reads the address: what the environment says of the
        // start does not allow it.
        (written, logs) = await run(
          page: _page,
          yaml:
              'spring.remote.allow-insecure: \${ALLOW_INSECURE:true}\n'
              '${yamlOf(web)}',
          fetch: (_) async => html,
        );
        expect(written, isNot(contains(html)));
        expect(logs.join('\n'), contains('not secure'));
      });

      test('offline: the copy of an earlier build', () async {
        final web = 'https://loaders.example/$stamp/d.html';
        await run(page: _page, yaml: yamlOf(web), fetch: (_) async => html);
        final (written, logs) = await run(
          page: _page,
          yaml: yamlOf(web),
          fetch: (_) async => throw const SocketException('offline'),
        );
        expect(written, contains(html));
        expect(logs.join('\n'), contains('the copy of an earlier build'));
      });
    });

    test('a broken pair of markers is a warning, the page is kept', () async {
      const broken = '$_page${WebPageLoader.endMarker}';
      final (written, logs) = await run(page: broken, yaml: yaml);
      expect(written, broken);
      expect(logs.join('\n'), contains('not one pair'));
    });
  });
}

// web/ files held in memory.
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
