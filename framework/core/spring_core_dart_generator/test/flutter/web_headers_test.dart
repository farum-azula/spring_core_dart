// The headers of a web build from spring.flutter.web.headers.* and
// spring.flutter.web.content-security-policy: read as the app reads its
// config in a browser, the policy given what the build's scripts need, and
// written by the page loader's builder into the rule of /* of web/_headers,
// the app's own when it has one.
@Timeout(Duration(minutes: 2))
library;

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers_file.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader_builder.dart';
import 'package:test/test.dart';

const _hash = "'sha256-AAAA'";

// The rules the config [files] of lib/resources/ give, the script sources
// [_hash]; [asked] counts the reads of the script sources.
Future<List<HeadersRule>> _rules(
  Map<String, String> files, {
  List<String>? asked,
}) => WebHeaders.rules(
  readPlatformEnvironment(files, profiles: const ['web']),
  scriptSources: () async {
    asked?.add('sources');
    return const [_hash];
  },
);

// The lines of the rules of [files], `Name: value`.
Future<List<String>> _lines(Map<String, String> files) async => [
  for (final rule in await _rules(files))
    for (final line in rule.lines) line.text,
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

Future<List<String>> _build(_Files files, String yaml) async {
  final logs = <String>[];
  await testBuilder(
    WebPageLoaderBuilder(files: files),
    {
      'app|pubspec.yaml':
          'name: app\ndependencies:\n  spring_boot_starter_flutter: any\n',
      'app|lib/app.dart': 'void main() {}',
      'app|lib/resources/application-web.yaml': yaml,
    },
    rootPackage: 'app',
    onLog: (record) => logs.add('${record.level.name}: ${record.message}'),
  );
  return logs;
}

const _page = '<html>\n<head>\n</head>\n<body>\n</body>\n</html>\n';

void main() {
  group('ContentSecurityPolicy.allowScripts', () {
    const sources = [_hash, 'https://telegram.org'];

    test('adds the sources to script-src, and to script-src-elem when the '
        'policy has it', () {
      expect(
        ContentSecurityPolicy.allowScripts(
          "default-src 'self'; script-src 'self'; frame-ancestors 'none'",
          sources,
        ),
        "default-src 'self'; script-src 'self' $_hash https://telegram.org; "
        "frame-ancestors 'none'",
      );
      expect(
        ContentSecurityPolicy.allowScripts(
          "script-src-elem 'self';script-src 'self' 'wasm-unsafe-eval'",
          sources,
        ),
        "script-src-elem 'self' $_hash https://telegram.org; "
        "script-src 'self' 'wasm-unsafe-eval' $_hash https://telegram.org",
      );
    });

    test('makes a script-src of default-src and the sources when the policy '
        'has neither', () {
      expect(
        ContentSecurityPolicy.allowScripts(
          "default-src 'self' https://cdn.example.com; img-src *",
          sources,
        ),
        "default-src 'self' https://cdn.example.com; img-src *; "
        "script-src 'self' https://cdn.example.com $_hash "
        'https://telegram.org',
      );
    });

    test('leaves a policy that restricts no script, or allows none, as it '
        'is', () {
      for (final policy in [
        "frame-ancestors 'none'",
        "default-src 'self'; script-src 'none'",
        "script-src  'self'  $_hash https://telegram.org",
      ]) {
        expect(
          ContentSecurityPolicy.allowScripts(policy, sources),
          policy,
          reason: policy,
        );
      }
      expect(
        ContentSecurityPolicy.allowScripts("script-src 'self'", const []),
        "script-src 'self'",
      );
    });

    test('adds no hash to a directive that allows inline scripts by '
        "'unsafe-inline' alone, which a hash would turn off", () {
      expect(
        ContentSecurityPolicy.allowScripts(
          "script-src 'self' 'unsafe-inline'",
          sources,
        ),
        "script-src 'self' 'unsafe-inline' https://telegram.org",
      );
      expect(
        ContentSecurityPolicy.allowScripts(
          "script-src 'self' 'unsafe-inline' 'nonce-abc'",
          sources,
        ),
        "script-src 'self' 'unsafe-inline' 'nonce-abc' $_hash "
        'https://telegram.org',
      );
    });

    test('the first directive of a name counts, as browsers read it', () {
      expect(
        ContentSecurityPolicy.allowScripts(
          "script-src 'self'; script-src https://other.example.com",
          const [_hash],
        ),
        "script-src 'self' $_hash; script-src https://other.example.com",
      );
    });
  });

  group('WebHeaders.rules', () {
    test('nothing set: no rule, and the scripts are not read', () async {
      final asked = <String>[];
      expect(
        await _rules({
          'application.yaml': 'spring.flutter.web.page.translate: false\n',
        }, asked: asked),
        isEmpty,
      );
      expect(asked, isEmpty);
    });

    test('the headers of every file, the most specific winning per header, '
        'for /*', () async {
      final rules = await _rules({
        'application.yaml':
            'spring.flutter.web.headers:\n'
            '  X-Content-Type-Options: nosniff\n'
            '  Referrer-Policy: no-referrer\n',
        'application-web.properties':
            'spring.flutter.web.headers.referrer-policy='
            'strict-origin-when-cross-origin\n',
      });
      expect(rules.single.path, '/*');
      expect(rules.single.level, 0);
      expect(
        [for (final line in rules.single.lines) line],
        [
          (
            text: 'referrer-policy: strict-origin-when-cross-origin',
            source: 'spring.flutter.web.headers.*',
          ),
          (
            text: 'X-Content-Type-Options: nosniff',
            source: 'spring.flutter.web.headers.*',
          ),
        ],
      );
    });

    test('the policy, on one line, allowing the scripts of the build; sent '
        'as Content-Security-Policy-Report-Only when report-only', () async {
      final asked = <String>[];
      const yaml =
          'spring.flutter.web:\n'
          '  content-security-policy: >-\n'
          "    default-src 'self';\n"
          "    script-src 'self' 'wasm-unsafe-eval';\n"
          "    frame-ancestors 'none'\n";
      final rules = await _rules({'application.yaml': yaml}, asked: asked);
      expect(rules.single.lines.single, (
        text:
            "Content-Security-Policy: default-src 'self'; script-src 'self' "
            "'wasm-unsafe-eval' $_hash; frame-ancestors 'none'",
        source: 'spring.flutter.web.content-security-policy',
      ));
      expect(asked, hasLength(1));
      expect(
        await _lines({
          'application.yaml': yaml,
          'application-web.properties':
              'spring.flutter.web.content-security-policy-report-only=true\n',
        }),
        [
          startsWith(
            "Content-Security-Policy-Report-Only: default-src 'self';",
          ),
        ],
      );
    });

    test('a policy written as a header is written as it is', () async {
      expect(
        await _lines({
          'application.properties':
              'spring.flutter.web.headers.Content-Security-Policy='
              "script-src 'self'\n",
        }),
        ["Content-Security-Policy: script-src 'self'"],
      );
    });

    test('an empty value leaves a header out, as a more specific file may '
        'give it', () async {
      expect(
        await _lines({
          'application.yaml':
              'spring.flutter.web.headers:\n'
              '  Strict-Transport-Security: max-age=31536000\n'
              '  X-Frame-Options: DENY\n',
          'application-web.properties':
              'spring.flutter.web.headers.Strict-Transport-Security=\n',
        }),
        ['X-Frame-Options: DENY'],
      );
      expect(
        await _rules({
          'application.properties': 'spring.flutter.web.headers.X-A=\n',
        }),
        isEmpty,
      );
    });

    test('a value on several lines is one line; placeholders resolve from '
        'the config files', () async {
      expect(
        await _lines({
          'application.yaml':
              'site.origin: https://example.com\n'
              'spring.flutter.web.headers:\n'
              '  Permissions-Policy: |\n'
              '    camera=(),\n'
              '    microphone=()\n'
              r'  Access-Control-Allow-Origin: ${site.origin}'
              '\n',
        }),
        [
          'Permissions-Policy: camera=(), microphone=()',
          'Access-Control-Allow-Origin: https://example.com',
        ],
      );
    });

    test('a value the keys cannot have is a build error naming the key', () {
      for (final (properties, message) in [
        (
          "spring.flutter.web.content-security-policy=default-src 'self'\n"
              'spring.flutter.web.headers.Content-Security-Policy-Report-Only='
              "default-src 'none'\n",
          'spring.flutter.web.content-security-policy and '
              'spring.flutter.web.headers.Content-Security-Policy-Report-Only '
              'are both set: keep one of them.',
        ),
        (
          'spring.flutter.web.content-security-policy= \n',
          'spring.flutter.web.content-security-policy is empty',
        ),
        (
          "spring.flutter.web.content-security-policy=default-src 'self'\n"
              'spring.flutter.web.content-security-policy-report-only=yes\n',
          "spring.flutter.web.content-security-policy-report-only: 'yes' is "
              'not true or false.',
        ),
        (
          'spring.flutter.web.headers[X(Frame)]=DENY\n',
          "'X(Frame)' is no header name",
        ),
        (
          r'spring.flutter.web.headers.X-Origin=${ORIGIN}'
              '\n',
          'only config files count',
        ),
      ]) {
        expect(
          () => _rules({'application.properties': properties}),
          throwsA(
            isA<BuildConfigException>().having(
              (e) => e.message,
              'message',
              contains(message),
            ),
          ),
          reason: properties,
        );
      }
    });
  });

  group('the page loader builder', () {
    const yaml = '''
spring:
  flutter:
    web:
      headers:
        Strict-Transport-Security: max-age=31536000; includeSubDomains
        X-Content-Type-Options: nosniff
      content-security-policy: "default-src 'self'; frame-ancestors 'none'"
  web.resources.cache.cachecontrol.max-age: 30d
''';

    test("writes the headers into the app's /*, with the cache lines, the "
        'policy allowing what the page needs', () async {
      final files = _Files({
        'web/index.html': _page,
        WebHeadersFile.path: '/*\n  X-Frame-Options: DENY\n',
      });
      final logs = await _build(files, yaml);
      expect(logs.where((log) => log.startsWith('SEVERE')), isEmpty);
      const comment =
          '# Generated from spring.flutter.web.headers.*, '
          'spring.flutter.web.content-security-policy and '
          'spring.web.resources.cache.cachecontrol.* on every build: change '
          'the configuration, not these lines.';
      final written = files.files[WebHeadersFile.path]!;
      expect(
        written,
        startsWith(
          '/*\n'
          '  X-Frame-Options: DENY\n'
          '  # spring:headers:start\n'
          '  $comment\n'
          '  Strict-Transport-Security: max-age=31536000; includeSubDomains\n'
          '  X-Content-Type-Options: nosniff\n'
          "  Content-Security-Policy: default-src 'self'; frame-ancestors "
          "'none'\n"
          '  ! Cache-Control\n'
          '  Cache-Control: no-cache\n'
          '  # spring:headers:end\n'
          '\n'
          '# spring:headers:start\n',
        ),
      );
      expect(written.split('\n').where((line) => line == '/*'), hasLength(1));
      await _build(files, yaml);
      expect(files.files[WebHeadersFile.path], written, reason: 'again');
      await _build(files, 'spring.flutter.app.title: App\n');
      expect(files.files[WebHeadersFile.path], '/*\n  X-Frame-Options: DENY\n');
    });

    test('the headers alone, without a file: a block of /*', () async {
      final files = _Files({'web/index.html': _page});
      await _build(
        files,
        'spring.flutter.web.headers.X-Content-Type-Options: nosniff\n',
      );
      expect(
        files.files[WebHeadersFile.path],
        '# spring:headers:start\n'
        '# Generated from spring.flutter.web.headers.* on every build: change '
        'the configuration, not these lines.\n'
        '/*\n'
        '  X-Content-Type-Options: nosniff\n'
        '# spring:headers:end\n',
      );
    });

    test('a header from the headers and the cache keys both, or a policy '
        'given twice, fails the build and leaves the file as it is', () async {
      for (final (config, message) in [
        (
          'spring.flutter.web.headers.Cache-Control: no-store\n'
              'spring.web.resources.cache.cachecontrol.max-age: 1d\n',
          'web/_headers: Cache-Control of /* comes from '
              'spring.flutter.web.headers.* and from '
              'spring.web.resources.cache.cachecontrol.*: keep one of them.',
        ),
        (
          "spring.flutter.web.content-security-policy: default-src 'self'\n"
              'spring.flutter.web.headers.content-security-policy: '
              "script-src 'none'\n",
          'web/_headers: spring.flutter.web.content-security-policy and '
              'spring.flutter.web.headers.content-security-policy are both '
              'set: keep one of them.',
        ),
      ]) {
        const app = '/*\n  X-Frame-Options: DENY\n';
        final files = _Files({
          'web/index.html': _page,
          WebHeadersFile.path: app,
        });
        final logs = await _build(files, config);
        expect(files.files[WebHeadersFile.path], app, reason: config);
        expect(
          logs.where((log) => log.startsWith('SEVERE: ')).single,
          allOf(contains(message), endsWith('web/_headers is left as it is.')),
          reason: config,
        );
      }
    });
  });
}
