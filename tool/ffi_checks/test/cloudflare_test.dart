// The function built for Cloudflare Workers, compiled to JavaScript and to
// WebAssembly, run by Cloudflare's own runtime (workerd) through `npx
// wrangler dev`. A Worker compiles no WebAssembly at run time: the edge
// build makes lib/resources/modules/greeter.wasm a module of the Worker,
// which wrangler compiles, and the module bean runs that one. Needs Node
// and, the first time, the network (npx downloads wrangler); on with
// EDGE_CLOUDFLARE=true.
@TestOn('vm')
@Tags(['edge-cloudflare', 'integration'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_edge/build.dart';
import 'package:test/test.dart';

/// The sha256 of lib/resources/modules/greeter.wasm, which the Worker is
/// configured with (test/module_test.dart checks it).
const workerModuleSha256 =
    '23ea7aa0fb25269d83984b1bf9489d4f8d2e81617c3f2905bc6ba029269ae418';

const _wrangler =
    '''
name = "ffi-test"
main = "worker.mjs"
compatibility_date = "2026-11-01"

[vars]
FFI_MODULE_LOCATION = "resources:modules/greeter.wasm"
FFI_MODULE_SHA256 = "$workerModuleSha256"
''';

final _package = Directory.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_ffi_core/spring_ffi_core.dart'),
  )!.resolve('../../../../tool/ffi_checks'),
);

Future<int> _freePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

void main() {
  final skip = Platform.environment['EDGE_CLOUDFLARE'] != 'true'
      ? 'set EDGE_CLOUDFLARE=true to run the function in workerd'
      : null;
  final directories = <Directory>[];
  final processes = <Process>[];
  final client = HttpClient();

  // The Worker of [target], started by wrangler: its address.
  Future<String> worker(EdgeTarget target) async {
    final directory = Directory.systemTemp.createTempSync('spring_ffi_cf_');
    directories.add(directory);
    // Written before the build, which keeps a wrangler.toml it finds.
    File('${directory.path}/wrangler.toml').writeAsStringSync(_wrangler);
    final result = await EdgeBuild(
      platform: EdgePlatform.cloudflare,
      name: 'ffi-test',
      application: _package,
      output: directory.path,
      target: target,
    ).run();
    expect(result.files, contains('modules.js'));
    expect(result.files, contains('modules/modules/greeter.wasm'));
    final port = await _freePort();
    final process = await Process.start(
      'npx',
      [
        '--yes',
        'wrangler@4',
        'dev',
        '--port',
        '$port',
        '--ip',
        '127.0.0.1',
      ],
      workingDirectory: directory.path,
      environment: {'WRANGLER_SEND_METRICS': 'false', 'CI': 'true'},
    );
    processes.add(process);
    final ready = Completer<void>();
    final output = StringBuffer();
    void listen(Stream<List<int>> stream) =>
        stream.transform(utf8.decoder).listen((text) {
          output.write(text);
          if (!ready.isCompleted && text.contains('Ready on')) {
            ready.complete();
          }
        });
    listen(process.stdout);
    listen(process.stderr);
    await ready.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => fail('wrangler dev did not start:\n$output'),
    );
    return 'http://127.0.0.1:$port';
  }

  tearDownAll(() async {
    for (final process in processes) {
      process.kill();
      await process.exitCode;
    }
    for (final directory in directories) {
      if (directory.existsSync()) {
        directory.deleteSync(recursive: true);
      }
    }
    client.close(force: true);
  });

  void checks(EdgeTarget target) {
    late String base;

    setUpAll(() async {
      base = await worker(target);
    });

    Future<Object?> get(String path) async {
      final request = await client.getUrl(Uri.parse('$base$path'));
      final response = await request.close();
      final text = await utf8.decoder.bind(response).join();
      expect(response.statusCode, 200, reason: '$path answered $text');
      return jsonDecode(text);
    }

    test('calls a function of the module the build compiled', () async {
      final sum = await get('/add?a=40&b=2');
      final greeting = await get('/greet?name=Ada&age=36');
      expect(sum, {'sum': 42});
      expect(greeting, {'text': 'Hello, Ada!', 'adult': true});
    });

    test('pulls a stream and gets an error', () async {
      final numbers = await get('/count?limit=3');
      final error = await get('/divide?a=1&b=0');
      expect(numbers, [1, 2, 3]);
      expect(error, {'error': 'division by zero'});
    });

    test('after a trap the next call runs on a new instance of the same '
        'compiled module', () async {
      final answer = await get('/crash');
      expect(answer, {'trapped': true, 'callsOfTheNewInstance': 1});
    });
  }

  group(
    'a module of the build in a Worker compiled to JavaScript',
    skip: skip,
    () => checks(EdgeTarget.js),
  );

  group(
    'a module of the build in a Worker compiled to WebAssembly',
    skip: skip,
    () => checks(EdgeTarget.wasm),
  );
}
