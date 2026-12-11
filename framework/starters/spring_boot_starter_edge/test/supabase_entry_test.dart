// The entry of a Supabase Edge Function (index.ts) run by Node, with
// stand-ins for Deno and for the application: the address the
// application sees for the X-Forwarded headers a request comes with.
// Only the gateway's host, or one the function is set to be called at,
// may reach the links the application builds.
@Tags(['edge-node', 'integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_edge/build.dart';
import 'package:test/test.dart';

import 'platform_support.dart';

// Deno's serve and env, an application that answers the address it was
// given, and each request of REQUESTS (its headers) through the entry.
const _driver = r'''
const requests = JSON.parse(process.env.REQUESTS);
globalThis.Deno = {
  env: { toObject: () => JSON.parse(process.env.FUNCTION_ENV) },
  serve: (handler) => {
    globalThis.handler = handler;
  },
};
globalThis.__springEdge = {
  start: async () => {},
  fetch: (request) => new Response(request.url),
};
await import("./index.ts");
const answers = [];
for (const headers of requests) {
  const response = await globalThis.handler(
    new Request("http://127.0.0.1:8081/api/hello?x=1", { headers }),
    { remoteAddr: { hostname: "198.51.100.1" } },
  );
  answers.push(`${response.status} ${await response.text()}`);
}
console.log(JSON.stringify(answers));
''';

const _hosted = {'SUPABASE_URL': 'https://abcd.supabase.co'};
const _project = '200 https://abcd.supabase.co/functions/v1/api/hello?x=1';

void main() {
  group('the address a Supabase function sees', () {
    late Directory dir;

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('supabase_entry');
      await File('${dir.path}/package.json')
          .writeAsString('{"type": "module"}');
      await File('${dir.path}/prelude.js').writeAsString(preludeScript);
      await File('${dir.path}/main.js').writeAsString('');
      await File('${dir.path}/index.ts').writeAsString(supabaseEntry('api'));
      await File('${dir.path}/driver.mjs').writeAsString(_driver);
    });

    tearDownAll(() => dir.delete(recursive: true));

    // What the application sees for each of [requests] (their headers),
    // in a function whose environment is [environment].
    Future<List<String>> seen(
      Map<String, String> environment,
      List<Map<String, String>> requests,
    ) async {
      final result = await Process.run(
        'node',
        ['driver.mjs'],
        workingDirectory: dir.path,
        environment: {
          'FUNCTION_ENV': jsonEncode(environment),
          'REQUESTS': jsonEncode(requests),
        },
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final answers = jsonDecode((result.stdout as String).trim()) as List;
      return answers.cast<String>();
    }

    test("the gateway's host is the address", () async {
      expect(
        await seen(_hosted, [
          {
            'x-forwarded-proto': 'https',
            'x-forwarded-host': 'abcd.supabase.co',
            'x-forwarded-port': '443',
          },
        ]),
        [_project],
      );
    });

    test("a host a client claims is not: the project's address", () async {
      expect(
        await seen(_hosted, [
          // A gateway that adds its own values after the client's.
          {
            'x-forwarded-proto': 'http, https',
            'x-forwarded-host': 'evil.example, abcd.supabase.co',
          },
          // The client's headers alone, as without a gateway.
          {'x-forwarded-proto': 'https', 'x-forwarded-host': 'evil.example'},
          {'x-forwarded-proto': 'http', 'x-forwarded-host': 'evil.example'},
          // The project's host on a port it is not called at.
          {'x-forwarded-host': 'abcd.supabase.co', 'x-forwarded-port': '8443'},
        ]),
        [_project, _project, _project, _project],
      );
    });

    test('a host that is no host is answered 400', () async {
      expect(
        await seen(_hosted, [
          {'x-forwarded-host': 'evil.example/path'},
          {'x-forwarded-host': 'user@evil.example'},
        ]),
        everyElement(startsWith('400 ')),
      );
    });

    test('a custom domain is one of SPRING_EDGE_PUBLIC_HOSTS', () async {
      expect(
        await seen(
          {
            ..._hosted,
            'SPRING_EDGE_PUBLIC_HOSTS': 'api.example.com, www.example.com:8443',
          },
          [
            {'x-forwarded-host': 'api.example.com'},
            {'x-forwarded-host': 'WWW.example.com', 'x-forwarded-port': '8443'},
            {'x-forwarded-host': 'other.example.com'},
          ],
        ),
        [
          '200 https://api.example.com/functions/v1/api/hello?x=1',
          '200 https://www.example.com:8443/functions/v1/api/hello?x=1',
          _project,
        ],
      );
    });

    test("a local stack's gateway is on the machine's own host", () async {
      expect(
        await seen(
          {'SUPABASE_URL': 'http://kong:8000'},
          [
            {
              'x-forwarded-proto': 'http',
              'x-forwarded-host': '127.0.0.1:54321',
            },
            {
              'x-forwarded-proto': 'http',
              'x-forwarded-host': 'localhost',
              'x-forwarded-port': '54321',
            },
            // No gateway: the Edge Runtime's own address.
            {},
            {'x-forwarded-host': 'evil.example'},
          ],
        ),
        [
          '200 http://127.0.0.1:54321/functions/v1/api/hello?x=1',
          '200 http://localhost:54321/functions/v1/api/hello?x=1',
          '200 https://127.0.0.1:8081/functions/v1/api/hello?x=1',
          '200 http://kong:8000/functions/v1/api/hello?x=1',
        ],
      );
    });

    test("on a hosted project the machine's own host is a client's claim: "
        "the project's address", () async {
      expect(
        await seen(_hosted, [
          {'x-forwarded-proto': 'http', 'x-forwarded-host': 'localhost'},
          {'x-forwarded-host': '127.0.0.1:54321'},
          {'x-forwarded-host': 'LOCALHOST', 'x-forwarded-port': '8080'},
          {'x-forwarded-host': '[::1]'},
          // No X-Forwarded-Host: the Edge Runtime's own address.
          {},
        ]),
        [_project, _project, _project, _project, _project],
      );
    });

    test('a local stack is one whose SUPABASE_URL is http, or on the '
        "machine's own or an internal host", () async {
      const local = {'x-forwarded-proto': 'http', 'x-forwarded-host': '[::1]'};
      for (final url in [
        'http://kong:8000',
        'http://abcd.example.com',
        'https://127.0.0.1:54321',
        'https://localhost:54321',
        'https://kong:8000',
        'https://supabase.local',
        'https://host.docker.internal:54321',
      ]) {
        expect(
          await seen({'SUPABASE_URL': url}, [local]),
          ['200 http://[::1]/functions/v1/api/hello?x=1'],
          reason: url,
        );
      }
      for (final url in [
        'https://abcd.supabase.co',
        'https://api.example.com',
        'https://local.example.com',
      ]) {
        expect(
          await seen({'SUPABASE_URL': url}, [local]),
          ['200 $url/functions/v1/api/hello?x=1'],
          reason: url,
        );
      }
    });

    test('without SUPABASE_URL, a claimed host is answered 400', () async {
      expect(
        await seen(const {}, [
          {'x-forwarded-host': 'evil.example'},
          {'x-forwarded-host': 'localhost'},
        ]),
        [startsWith('400 '), startsWith('400 ')],
      );
    });
  }, skip: hasNode ? false : 'node is not on the PATH');
}
