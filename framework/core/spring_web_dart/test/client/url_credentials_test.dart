// The user and password of an address go out as Basic authentication on
// every platform, `fetch` too, which refuses an address that carries them:
//
//   dart test -p vm,node test/client/url_credentials_test.dart
@TestOn('vm || node')
library;

import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

// Sends its port. `/who` answers with the credentials of the request; any
// other path leads to it, `/whole` by its whole address and `/away` on
// another origin.
const _server = r'''
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
  server.listen((request) async {
    final response = request.response;
    if (request.uri.path == '/who') {
      final credentials = request.headers.value('authorization');
      response.write(credentials ?? 'nobody');
    } else {
      response.statusCode = 302;
      response.headers.set('Location', switch (request.uri.path) {
        '/away' => 'http://localhost:${server.port}/who',
        '/whole' => 'http://127.0.0.1:${server.port}/who',
        _ => '/who',
      });
    }
    await response.close();
  });
  channel.sink.add(server.port);
  await channel.stream.drain<void>();
  await server.close(force: true);
}
''';

// ada:pa55w0rd
const _basic = 'Basic YWRhOnBhNTV3MHJk';

void main() {
  late Uri base;
  late HttpTransport transport;

  setUp(() async {
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final port = await channel.stream.first;
    base = Uri.parse('http://ada:pa55w0rd@127.0.0.1:$port');
    transport = platformHttpTransport();
    addTearDown(transport.close);
  });

  Future<String> ask(String path, {Map<String, String> headers = const {}}) =>
      transport
          .send(
            HttpRequest(
              method: HttpMethod.get,
              url: base.resolve(path),
              headers: HttpHeaders(headers),
            ),
          )
          .then((response) => response.bodyText);

  test('they are sent as Basic authentication', () async {
    final who = await ask('/who');
    expect(who, _basic);
  });

  test("the request's own Authorization wins", () async {
    final who = await ask('/who', headers: {'Authorization': 'Bearer abc'});
    expect(who, 'Bearer abc');
  });

  test('a redirect keeps them on the origin, and drops them for '
      'another', () async {
    final here = await ask('/here');
    expect(here, _basic);
    final whole = await ask('/whole');
    expect(whole, _basic);
    final away = await ask('/away');
    expect(away, 'nobody');
  });

  test('a failure does not show them', () async {
    final nobody = Uri.parse('http://ada:pa55w0rd@127.0.0.1:1/a?token=s3cr3t');
    await expectLater(
      transport.send(HttpRequest(method: HttpMethod.get, url: nobody)),
      throwsA(
        isA<HttpTransportException>().having(
          (e) => '$e',
          'text',
          allOf(isNot(contains('pa55w0rd')), isNot(contains('s3cr3t'))),
        ),
      ),
    );
  });
}
