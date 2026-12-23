// A resource beside a location (`createRelative`) keeps the location's size
// limit, whether the download cache keeps it or not.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

// Reads its body as every fetcher does: up to the request's limit.
class _Server implements UrlFetcher {
  const _Server();

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    final bytes = await request.readBody(Stream.value(Uint8List(5000)));
    return UrlAnswer(status: 200, bytes: bytes);
  }
}

void main() {
  for (final cached in [true, false]) {
    test('a file beside a location stops at spring.remote.max-size, the '
        'cache ${cached ? 'on' : 'off'}', () async {
      await const ApplicationContextRunner()
          .withAutoConfiguration(springBootStarterFlutterAutoConfiguration)
          .withBean<FileStore>(InMemoryFileStore.new)
          .withBean<UrlFetcher>(() => const _Server())
          .withPropertyValues([
            'spring.remote.max-size=1000B',
            'spring.flutter.resources.cache.enabled=$cached',
          ])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final index = context.getBean<ResourceLocations>().resource(
              const ResourceLocation(
                location: 'https://cdn.example.com/pack/index.json',
              ),
              property: 'app.pack',
            );
            await expectLater(
              index.createRelative('big.bin').readAsBytes(),
              throwsA(isA<DataBufferLimitException>()),
            );
          });
    });
  }
}
