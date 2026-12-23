// The interceptors of the client that reads a location work as on any other
// call: they see the body, may change the answer, refuse it or send the
// request again.
import 'dart:async';
import 'dart:io' as io;

import 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

ApplicationContextRunner _with(ClientHttpRequestInterceptor interceptor) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withPropertyValues(['spring.http.clients.allowed-addresses=127.0.0.1'])
        .withBean<RestClientCustomizer>(
          () => RestClientCustomizer.of(
            (builder) => builder.requestInterceptor(interceptor),
          ),
        );

Future<String> _read(AssertableApplicationContext context, String url) async {
  final answer = await context.getBean<UrlFetcher>().fetch(
    UrlRequest(Uri.parse(url), configured: true, maxBytes: 1000),
  );
  return String.fromCharCodes(answer.bytes);
}

void main() {
  test('a changed copy of the answer keeps the body', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/ocean.yml',
      ).respond(200, body: 'name: ocean');
    final interceptor = ClientHttpRequestInterceptor.of((
      request,
      body,
      execution,
    ) async {
      final response = await execution.execute(request, body);
      return HttpResponse(
        response.statusCode,
        headers: HttpHeaders()
          ..addHeaders(response.headers)
          ..set('X-Checked', 'yes'),
        body: response.bodyBytes,
        request: response.request,
      );
    });
    await _with(interceptor)
        .withBeanOverride<HttpTransport>(server)
        .runAsync((context) async {
          final text = await _read(
            context,
            'https://cdn.example.com/ocean.yml',
          );
          expect(text, 'name: ocean');
        });
  });

  test('a refused answer leaves no connection open', () async {
    final server = await io.ServerSocket.bind(
      io.InternetAddress.loopbackIPv4,
      0,
    );
    addTearDown(server.close);
    var open = 0;
    server.listen((socket) {
      open++;
      socket.listen(
        (_) => socket.write(
          'HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n'
          'Content-Length: 5\r\n\r\nlogin',
        ),
        onDone: () {
          open--;
          socket.destroy();
        },
      );
    });
    final interceptor = ClientHttpRequestInterceptor.of((
      request,
      body,
      execution,
    ) async {
      await execution.execute(request, body);
      throw StateError('a sign-in page');
    });
    await _with(interceptor).runAsync((context) async {
      for (var i = 0; i < 5; i++) {
        await expectLater(
          _read(context, 'http://127.0.0.1:${server.port}/ocean.yml'),
          throwsStateError,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(open, lessThanOrEqualTo(1));
    });
  });

  test('a request sent again gives the second answer', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/ocean.yml',
      ).respond(200, body: 'first')
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/ocean.yml',
      ).respond(200, body: 'second');
    final interceptor = ClientHttpRequestInterceptor.of((
      request,
      body,
      execution,
    ) async {
      await execution.execute(request, body);
      return await execution.execute(request, body);
    });
    await _with(interceptor)
        .withBeanOverride<HttpTransport>(server)
        .runAsync((context) async {
          final text = await _read(
            context,
            'https://cdn.example.com/ocean.yml',
          );
          expect(text, 'second');
        });
  });
}
