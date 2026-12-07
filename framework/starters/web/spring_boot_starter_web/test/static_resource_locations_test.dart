// StaticResourceLocations: a library's bean adds its directories to the
// default static resources, after spring.web.resources.static-locations
// (the first location with the file wins).
import 'dart:io' as io;

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late io.Directory root;

  setUp(() {
    root = io.Directory.systemTemp.createTempSync('static_locations');
    io.Directory('${root.path}/own').createSync();
    io.Directory('${root.path}/front').createSync();
    io.File('${root.path}/own/both.txt').writeAsStringSync('own');
    io.File('${root.path}/front/both.txt').writeAsStringSync('front');
    io.File('${root.path}/front/main.dart.js').writeAsStringSync('front js');
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('served after the configured locations', () async {
    await webRunner([
          'spring.test.web-environment=mock',
          'spring.web.resources.static-locations=file:${root.path}/own/',
        ])
        .withBean<StaticResourceLocations>(
          () => StaticResourceLocations(['file:${root.path}/front/']),
        )
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final dispatcher =
              context.context.getBeanByName('dispatcherHandler') as HttpHandler;
          Future<String> get(String path) async {
            final response = MockServerHttpResponse();
            await dispatcher.handle(
              MockServerHttpRequest(HttpMethod.get, path),
              response,
            );
            expect(response.statusCode, 200, reason: path);
            return response.bodyText;
          }

          expect(await get('/both.txt'), 'own');
          expect(await get('/main.dart.js'), 'front js');
        });
  });
}
