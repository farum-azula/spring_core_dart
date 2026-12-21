// The function built for Supabase, compiled to JavaScript (`ffi-test`) and
// to WebAssembly (`ffi-test-wasm`, by EDGE_WASM_DART: Dart 3.13's dart,
// since Supabase's Edge Runtime runs no WebAssembly of a later Dart), run
// by the Edge Runtime of the stack of
// framework/starters/spring_boot_starter_supabase/test/stack. Its module
// is uploaded to the private bucket `modules` first; the function reads it
// by supabase-storage: as the service role and checks its sha256.
@TestOn('vm')
@Tags(['supabase-stack'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_edge/build.dart';
import 'package:test/test.dart';

String? _env(String name) {
  var value = Platform.environment[name]?.trim();
  if (value == null) {
    return null;
  }
  if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
    value = value.substring(1, value.length - 1);
  }
  return value.isEmpty ? null : value;
}

final _workspace = Directory.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_ffi_core/spring_ffi_core.dart'),
  )!.resolve('../../../../'),
);

final _package = Directory('${_workspace.path}tool/ffi_checks');

final _module = File(
  '${_workspace.path}framework/core/spring_ffi_core/example/lib/resources/'
  'modules/greeter.wasm',
);

void main() {
  final url = _env('SUPABASE_URL');
  final anonKey = _env('SUPABASE_ANON_KEY');
  final serviceKey = _env('SUPABASE_SERVICE_ROLE_KEY');
  final functions =
      _env('SUPABASE_FUNCTIONS') ??
      '${_workspace.path}framework/starters/spring_boot_starter_supabase/'
          'test/stack/supabase/functions';
  final skip = url == null || anonKey == null || serviceKey == null
      ? 'no Supabase stack (SUPABASE_URL, SUPABASE_ANON_KEY, '
            'SUPABASE_SERVICE_ROLE_KEY)'
      : null;
  final wasmDart = _env('EDGE_WASM_DART');
  final skipWasm =
      skip ??
      (wasmDart == null
          ? "no EDGE_WASM_DART (Dart 3.13's dart): Supabase runs no "
                'WebAssembly of a later Dart'
          : null);
  final client = HttpClient();

  Future<(int, Object?)> send(
    String method,
    String address, {
    List<int>? body,
    Map<String, String> headers = const {},
  }) async {
    final request = await client.openUrl(method, Uri.parse(address));
    headers.forEach(request.headers.set);
    if (body != null) {
      request.add(body);
    }
    final response = await request.close();
    final text = await utf8.decoder.bind(response).join();
    final json = text.isEmpty ? null : jsonDecode(text);
    return (response.statusCode, json);
  }

  Map<String, String> asServiceRole(String type) => {
    'apikey': serviceKey!,
    'authorization': 'Bearer $serviceKey',
    'content-type': type,
  };

  Future<void> upload() async {
    final (created, answer) = await send(
      'POST',
      '$url/storage/v1/bucket',
      headers: asServiceRole('application/json'),
      body: utf8.encode(
        jsonEncode({'id': 'modules', 'name': 'modules', 'public': false}),
      ),
    );
    if (created != 200 && !'$answer'.contains('exists')) {
      fail('the bucket modules could not be created: $created $answer');
    }
    final bytes = await _module.readAsBytes();
    final (status, uploaded) = await send(
      'POST',
      '$url/storage/v1/object/modules/greeter.wasm',
      headers: {...asServiceRole('application/wasm'), 'x-upsert': 'true'},
      body: bytes,
    );
    if (status != 200) {
      fail('the module could not be uploaded: $status $uploaded');
    }
  }

  Future<void> ready(String function) async {
    for (var i = 0; i < 60; i++) {
      final (status, _) = await send(
        'GET',
        '$url/functions/v1/$function/add?a=1&b=1',
        headers: {'apikey': anonKey!},
      );
      if (status == 200) {
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    fail('The function $function does not answer');
  }

  setUpAll(() async {
    if (skip != null) {
      return;
    }
    await upload();
    await EdgeBuild(
      platform: EdgePlatform.supabase,
      name: 'ffi-test',
      application: _package,
      output: Directory('$functions/ffi-test').absolute.path,
    ).run();
    await ready('ffi-test');
    if (skipWasm == null) {
      await EdgeBuild(
        platform: EdgePlatform.supabase,
        name: 'ffi-test-wasm',
        application: _package,
        output: Directory('$functions/ffi-test-wasm').absolute.path,
        target: EdgeTarget.wasm,
        dart: wasmDart!,
      ).run();
      await ready('ffi-test-wasm');
    }
  });

  tearDownAll(() async {
    if (skip == null) {
      await send(
        'DELETE',
        '$url/storage/v1/object/modules/greeter.wasm',
        headers: asServiceRole('application/json'),
      );
    }
    client.close(force: true);
  });

  void checks(String function) {
    Future<Object?> get(String path) async {
      final (status, json) = await send(
        'GET',
        '$url/functions/v1/$function$path',
        headers: {'apikey': anonKey!},
      );
      expect(status, 200, reason: '$path answered $json');
      return json;
    }

    test('calls a function with numbers', () async {
      final answer = await get('/add?a=40&b=2');
      expect(answer, {'sum': 42});
    });

    test('passes a class and gets one back as JSON', () async {
      final answer = await get('/greet?name=Ada&age=36');
      expect(answer, {'text': 'Hello, Ada!', 'adult': true});
    });

    test('pulls a stream to its end', () async {
      final answer = await get('/count?limit=5');
      expect(answer, [1, 2, 3, 4, 5]);
    });

    test("gets the function's error", () async {
      final quotient = await get('/divide?a=7&b=2');
      final error = await get('/divide?a=1&b=0');
      expect(quotient, {'quotient': 3});
      expect(error, {'error': 'division by zero'});
    });

    test('after a trap the next call runs on a new instance', () async {
      final answer = await get('/crash');
      expect(answer, {'trapped': true, 'callsOfTheNewInstance': 1});
    });
  }

  group(
    'a module from Storage in a function compiled to JavaScript',
    skip: skip,
    () => checks('ffi-test'),
  );

  group(
    'a module from Storage in a function compiled to WebAssembly by '
    'Dart 3.13',
    skip: skipWasm,
    () => checks('ffi-test-wasm'),
  );
}
