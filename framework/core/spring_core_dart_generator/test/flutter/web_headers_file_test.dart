// web/_headers keeps one rule per path pattern (Cloudflare Pages reads it
// into an object keyed by the pattern): the build's lines go into the app's
// own rule of a pattern, between comment markers, and only the rules of
// patterns the app has none of go into a block. Every build replaces
// exactly the marked lines, removes them when nothing is configured, and
// gives the same bytes.
import 'package:spring_core_dart_generator/src/flutter/web_cache_headers.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers_file.dart';
import 'package:test/test.dart';

const _value = 'max-age=2592000, public';

const _comment =
    '# Generated from spring.web.resources.cache.cachecontrol.* on every '
    'build: change the configuration, not these lines.';

// The cache rules of the assets, after /* and /assets/*.
const _changing = '''
/assets/AssetManifest*
  ! Cache-Control
  Cache-Control: no-cache
/assets/FontManifest.json
  ! Cache-Control
  Cache-Control: no-cache
/assets/NOTICES
  ! Cache-Control
  Cache-Control: no-cache
/assets/*/manifest.json
  ! Cache-Control
  Cache-Control: no-cache
/assets/shaders/*
  ! Cache-Control
  Cache-Control: no-cache
/assets/fonts/MaterialIcons-Regular.otf
  ! Cache-Control
  Cache-Control: no-cache
/assets/packages/cupertino_icons/*
  ! Cache-Control
  Cache-Control: no-cache
/assets/lib/resources/*
  ! Cache-Control
  Cache-Control: no-cache
''';

// The block of every cache rule, as a file without rules of its own gets.
const _all =
    '''
# spring:headers:start
$_comment
/*
  ! Cache-Control
  Cache-Control: no-cache
/assets/*
  ! Cache-Control
  Cache-Control: $_value
$_changing# spring:headers:end
''';

// The block of the 0.11 build: a second /*, which replaced the app's.
const _oldBlock =
    '''
# spring:cache:start
$_comment
/*
  ! Cache-Control
  Cache-Control: no-cache
/assets/*
  ! Cache-Control
  Cache-Control: no-cache
$_changing# spring:cache:end''';

final List<HeadersRule> _cache = WebCacheHeaders.rules(_value);

// [file] with [rules]; the problems and warnings go to the lists given.
String? _apply(
  String? file,
  List<HeadersRule> rules, {
  List<String>? problems,
  List<String>? warnings,
}) => WebHeadersFile.apply(
  file,
  rules,
  problem: problems?.add ?? (message) => fail('a problem: $message'),
  warning: warnings?.add ?? (message) => fail('a warning: $message'),
);

// The rules of a pattern in [text]: the host keeps one per pattern.
int _rulesOf(String text, String path) =>
    text.split('\n').where((line) => line.trim() == path).length;

// The app's files of the tests: written, built again and removed.
const _files = {
  'only /*': '/*\n  X-Frame-Options: DENY\n',
  'several rules with comments': '''
# The app's own rules.
/*
  X-Frame-Options: DENY

  # Not embedded in other sites.
  Content-Security-Policy: frame-ancestors 'none'

# Fonts of its own, under another folder.
/fonts/*
  Cache-Control: max-age=31536000, immutable
https://:project.pages.dev/*
  X-Robots-Tag: noindex
''',
  '/* and /assets/*': '''
/*
  X-Frame-Options: DENY
/assets/*
  Access-Control-Allow-Origin: *
''',
  'only /assets/*, under a comment': '''
# Headers of the site

# Assets for other sites too.
/assets/*
  Access-Control-Allow-Origin: *
''',
  'a rule without headers': '/*\n/api/*\n  X-Robots-Tag: noindex\n',
  'no line break at the end': '/*\n  X-Frame-Options: DENY',
  'tabs': '/*\n\tX-Frame-Options: DENY\n',
  'CRLF': '/*\r\n  X-Frame-Options: DENY\r\n',
  'CRLF, no line break at the end': '/*\r\n  X-Frame-Options: DENY',
};

void main() {
  group('one rule per pattern', () {
    test("the app's /* takes the build's lines of /*, so no second /* takes "
        'its place', () {
      const app = '/*\n  X-Frame-Options: DENY\n';
      final written = _apply(app, _cache)!;
      expect(written, '''
/*
  X-Frame-Options: DENY
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: no-cache
  # spring:headers:end

# spring:headers:start
$_comment
/assets/*
  ! Cache-Control
  Cache-Control: $_value
$_changing# spring:headers:end
''');
      expect(_rulesOf(written, '/*'), 1);
    });

    test('no file: one block of every rule', () {
      expect(_apply(null, _cache), _all);
      expect(_apply('', _cache), _all);
    });

    test("several rules of the app: /* gets its lines after the rule's last "
        'header, the rest goes after them, comments and blank lines kept', () {
      final app = _files['several rules with comments']!;
      expect(_apply(app, _cache), '''
# The app's own rules.
/*
  X-Frame-Options: DENY

  # Not embedded in other sites.
  Content-Security-Policy: frame-ancestors 'none'
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: no-cache
  # spring:headers:end

# Fonts of its own, under another folder.
/fonts/*
  Cache-Control: max-age=31536000, immutable
https://:project.pages.dev/*
  X-Robots-Tag: noindex

# spring:headers:start
$_comment
/assets/*
  ! Cache-Control
  Cache-Control: $_value
$_changing# spring:headers:end
''');
    });

    test('another pattern the app has (/assets/*) gets its lines too; the '
        'patterns it has none of come after it', () {
      final written = _apply(_files['/* and /assets/*'], _cache)!;
      expect(written, '''
/*
  X-Frame-Options: DENY
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: no-cache
  # spring:headers:end
/assets/*
  Access-Control-Allow-Origin: *
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: $_value
  # spring:headers:end

# spring:headers:start
$_comment
$_changing# spring:headers:end
''');
      expect(_rulesOf(written, '/assets/*'), 1);
    });

    test("a rule of a more general pattern goes before the app's rule, "
        'above the comments over it', () {
      expect(_apply(_files['only /assets/*, under a comment'], _cache), '''
# Headers of the site

# spring:headers:start
$_comment
/*
  ! Cache-Control
  Cache-Control: no-cache
# spring:headers:end

# Assets for other sites too.
/assets/*
  Access-Control-Allow-Origin: *
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: $_value
  # spring:headers:end

# spring:headers:start
$_comment
$_changing# spring:headers:end
''');
    });

    test("a rule of the app without headers, and the indent of the app's "
        'headers', () {
      final written = _apply(_files['a rule without headers'], [_cache.first])!;
      expect(written, '''
/*
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: no-cache
  # spring:headers:end
/api/*
  X-Robots-Tag: noindex
''');
      expect(
        _apply(_files['tabs'], [_cache.first]),
        '/*\n\tX-Frame-Options: DENY\n\t# spring:headers:start\n\t$_comment\n'
        '\t! Cache-Control\n\tCache-Control: no-cache\n'
        '\t# spring:headers:end\n',
      );
    });

    test('the rules of one pattern are one rule, the lines in order, each '
        'source named in the comment', () {
      final written = _apply(null, [
        const HeadersRule('/*', [
          (text: 'X-Content-Type-Options: nosniff', source: 'a.headers.*'),
        ]),
        const HeadersRule('/*', [
          (text: "Content-Security-Policy: default-src 'self'", source: 'b'),
        ]),
        const HeadersRule('/*', [(text: 'X-Frame-Options: DENY', source: 'c')]),
      ]);
      expect(written, '''
# spring:headers:start
# Generated from a.headers.*, b and c on every build: change the configuration, not these lines.
/*
  X-Content-Type-Options: nosniff
  Content-Security-Policy: default-src 'self'
  X-Frame-Options: DENY
# spring:headers:end
''');
    });
  });

  group('every build', () {
    test('gives the same bytes when built again', () {
      for (final MapEntry(key: name, value: app) in _files.entries) {
        final written = _apply(app, _cache)!;
        expect(_apply(written, _cache), written, reason: name);
        expect(_apply(_apply(written, _cache), _cache), written, reason: name);
      }
      expect(_apply(_all, _cache), _all);
    });

    test('replaces exactly its lines when the configuration changes, and '
        'back', () {
      for (final MapEntry(key: name, value: app) in _files.entries) {
        final written = _apply(app, _cache)!;
        final other = _apply(written, WebCacheHeaders.rules('no-cache'))!;
        expect(other, isNot(written), reason: name);
        expect(other, isNot(contains(_value)), reason: name);
        expect(_apply(other, _cache), written, reason: name);
      }
    });

    test('removes its lines when the configuration has none, leaving the '
        "app's file as it was", () {
      for (final MapEntry(key: name, value: app) in _files.entries) {
        final written = _apply(app, _cache)!;
        final removed = _apply(written, const [])!;
        // A file without a line break at the end gets one with the lines.
        expect(
          removed,
          app.endsWith('\n') ? app : '$app${app.contains('\r') ? '\r' : ''}\n',
          reason: name,
        );
      }
    });

    test('leaves a file with only its lines empty, so it can go, and a file '
        'without them untouched', () {
      expect(_apply(_all, const []), '');
      expect(_apply('\n$_all\n', const []), '');
      expect(_apply(null, const []), '');
      expect(_apply('/*\n  X-A: 1\n\n\n', const []), '/*\n  X-A: 1\n\n\n');
      expect(_apply('\n', const []), '\n');
    });

    test("writes CRLF into a CRLF file, the app's lines as they were", () {
      final written = _apply(_files['CRLF'], _cache)!;
      expect(written.replaceAll('\r\n', ''), isNot(contains('\n')));
      expect(
        written.replaceAll('\r\n', '\n'),
        _apply(_files['only /*'], _cache),
      );
    });
  });

  test("the block of 0.11 is replaced, and its /* goes into the app's", () {
    const app = "# The app's own rules.\n/*\n  X-Frame-Options: DENY\n";
    final written = _apply('$app\n$_oldBlock\n', _cache)!;
    expect(written, _apply(app, _cache));
    expect(written, isNot(contains('spring:cache')));
    expect(_rulesOf(written, '/*'), 1);
    // Alone in the file, and removed.
    expect(_apply('$_oldBlock\n', _cache), _all);
    expect(_apply('$_oldBlock\n', const []), '');
  });

  group('a file the build cannot take is left as it is, each reason a '
      'problem', () {
    test("a header the app's rule sets itself", () {
      final problems = <String>[];
      expect(
        _apply(
          '/*\n  X-Frame-Options: DENY\n  cache-control: no-store\n',
          _cache,
          problems: problems,
        ),
        isNull,
      );
      expect(
        problems.single,
        'line 3 sets Cache-Control for /* itself, and the build writes it '
        'there from spring.web.resources.cache.cachecontrol.*: keep one of '
        'them.',
      );
    });

    test("the app's rules of two of the build's patterns in the wrong "
        'order', () {
      final problems = <String>[];
      expect(
        _apply(
          '/assets/*\n  Access-Control-Allow-Origin: *\n'
          '/*\n  X-Frame-Options: DENY\n',
          _cache,
          problems: problems,
        ),
        isNull,
      );
      expect(
        problems.single,
        'the rule of /* (line 3) must come before the rule of /assets/* (line '
        '1): it matches the files of /assets/* too, and its Cache-Control, '
        'coming later, would take the place of what the build writes into '
        '/assets/*. Move the rule of /* above line 1.',
      );
      // With the /* rule's lines alone, the order does not matter.
      expect(
        _apply(
          '/assets/*\n  Access-Control-Allow-Origin: *\n'
          '/*\n  X-Frame-Options: DENY\n',
          [_cache.first],
        ),
        isNotNull,
      );
    });

    test('a marker without its pair, or inside the lines of the build', () {
      for (final (file, message) in [
        ('/*\n  # spring:headers:end\n', 'line 2 has # spring:headers:end'),
        ('/*\n  # spring:headers:start\n', 'without # spring:headers:end'),
        (
          '# spring:headers:start\n# spring:cache:start\n# spring:headers:end',
          'line 2 has # spring:cache:start inside',
        ),
      ]) {
        final problems = <String>[];
        expect(_apply(file, _cache, problems: problems), isNull);
        expect(problems.single, contains(message), reason: file);
      }
    });

    test('one header from two sources of the configuration', () {
      final problems = <String>[];
      expect(
        _apply(null, [
          const HeadersRule('/*', [
            (text: 'Cache-Control: no-store', source: 'spring.flutter.web.h.*'),
          ]),
          ..._cache,
        ], problems: problems),
        isNull,
      );
      expect(
        problems.single,
        'Cache-Control of /* comes from spring.flutter.web.h.* and from '
        'spring.web.resources.cache.cachecontrol.*: keep one of them.',
      );
    });

    test('a line longer than the host reads', () {
      final problems = <String>[];
      final long = 'X-Long: ${'a' * WebHeadersFile.maxLineLength}';
      expect(
        _apply(null, [
          HeadersRule('/*', [(text: long, source: 'k')]),
        ], problems: problems),
        isNull,
      );
      expect(problems.single, contains('2008 characters long'));
    });
  });

  test('two rules of one pattern in the app: a warning, and the build writes '
      'into the last, which the host keeps', () {
    final warnings = <String>[];
    final written = _apply(
      '/*\n  X-A: 1\n/api/*\n  X-B: 2\n/*\n  X-C: 3\n',
      [_cache.first],
      warnings: warnings,
    );
    expect(written, '''
/*
  X-A: 1
/api/*
  X-B: 2
/*
  X-C: 3
  # spring:headers:start
  $_comment
  ! Cache-Control
  Cache-Control: no-cache
  # spring:headers:end
''');
    expect(warnings.single, contains('the rules of /* at lines 1, 5'));
  });
}
