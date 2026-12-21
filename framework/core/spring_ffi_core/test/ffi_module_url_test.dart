// A module whose location is a URL, read by the core's UrlResource (fetch
// on node) and run by node's engine:
//
//   dart test -p node -c dart2js,dart2wasm test/ffi_module_url_test.dart
@TestOn('node')
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show prepareTestPlatform;
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _server = '''
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final module = File('example/lib/resources/modules/greeter.wasm');
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final response = request.response;
    if (request.uri.path == '/modules/greeter.wasm') {
      response.headers.contentType = ContentType('application', 'wasm');
      response.add(await module.readAsBytes());
    } else {
      response.statusCode = 404;
    }
    await response.close();
  });
  channel.sink.add(server.port);
  await channel.stream.drain<void>();
  await server.close(force: true);
}
''';

void main() {
  late String base;

  setUpAll(() async {
    prepareTestPlatform();
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final port = await channel.stream.first;
    base = 'http://127.0.0.1:$port';
  });

  FfiModule module(String location, {String? sha256}) => FfiModule(
    'greeter',
    FfiModuleSettings(
      location: location,
      sha256: sha256 ?? Sha256.hex(Sha256.digest(testModuleBytes())),
    ),
    engine: hostWasmEngine(),
    locations: ResourceLocations(
      DefaultResourceLoader(),
      policy: const RemoteAddressPolicy(allowInsecure: true),
    ),
    objectMapper: moduleMapper(),
  );

  test('a module at an http: location is read, checked and run', () async {
    final greeter = module('$base/modules/greeter.wasm');
    addTearDown(greeter.close);
    final sum = await greeter.call<int>('add', arguments: {'a': 40, 'b': 2});
    expect(sum, 42);
  });

  test('a module the server does not have fails the load with the '
      'status', () async {
    final greeter = module('$base/modules/missing.wasm');
    addTearDown(greeter.close);
    await expectLater(
      greeter.load(),
      throwsA(
        isA<FfiModuleLoadException>().having(
          (error) => error.message,
          'message',
          allOf(contains('could not be read'), contains('HTTP 404')),
        ),
      ),
    );
  });

  test('a module whose bytes differ from its sha256 fails the load', () async {
    final greeter = module('$base/modules/greeter.wasm', sha256: 'ab' * 32);
    addTearDown(greeter.close);
    await expectLater(greeter.load(), throwsA(isA<FfiModuleLoadException>()));
  });
}
