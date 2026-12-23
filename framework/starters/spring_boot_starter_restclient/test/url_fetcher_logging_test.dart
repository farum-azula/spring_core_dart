// A location is read by a RestClient, so its request and status are in the
// client's log as every other call's.
import 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

void main() {
  // What the client logs at debug while [location] is read.
  Future<List<String>> read(String location) async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, location).respond(200, body: 'name: ocean');
    final lines = <String>[];
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withBeanOverride<HttpTransport>(server)
        .runAsync((context) async {
          const logger = 'web.client.RestClient';
          SpringLog.setLevel(logger, SpringLogLevel.debug);
          addTearDown(() => SpringLog.setLevel(logger, null));
          addTearDown(
            SpringLog.listen((record) {
              if (record.loggerName == logger) {
                lines.add(record.message);
              }
            }),
          );
          await context.getBean<UrlFetcher>().fetch(
            UrlRequest(
              Uri.parse(location),
              configured: true,
              maxBytes: 1000,
            ),
          );
        });
    return lines;
  }

  test('reading a location logs the request and its status', () async {
    final lines = await read('https://cdn.example.com/ocean.yml');
    expect(lines, [
      '---> GET https://cdn.example.com/ocean.yml',
      startsWith('<--- 200'),
    ]);
  });

  test(
    'the password and the signature of its address are not logged',
    () async {
      final lines = await read(
        'https://ada:pa55w0rd@cdn.example.com/ocean.yml?sp=r&sig=s3cr3t',
      );
      expect(
        lines.first,
        '---> GET https://ada:***@cdn.example.com/ocean.yml?sp=r&sig=***',
      );
    },
  );
}
