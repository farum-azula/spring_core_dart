// A streamed call (bodyStream, toEntityStream, eventStream) through
// interceptors that send the request again, refuse the answer or give
// their own: the caller gets the answer they return, every other one is
// closed; the client logs it as any other call.
import 'dart:async';
import 'dart:convert';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

void main() {
  late MockHttpTransport server;
  // The answers whose body was closed before its end.
  late List<String> closed;

  // An answer that sends [text] and stays open.
  void answer(String text, {int status = 200}) {
    late final StreamController<List<int>> body;
    body = StreamController<List<int>>(
      onListen: () => body.add(utf8.encode(text)),
      onCancel: () => closed.add(text),
    );
    server
        .when(HttpMethod.get, '/scan')
        .respondStream(status, () => body.stream);
  }

  RestClient client(
    Future<HttpResponse> Function(
      HttpRequest request,
      List<int>? body,
      ClientHttpRequestExecution execution,
    )
    intercept,
  ) => RestClient.builder()
      .baseUrl('https://api.neon.books')
      .transport(server)
      .requestInterceptor(ClientHttpRequestInterceptor.of(intercept))
      .build();

  Future<String> first(RestClient rest) async {
    final chunk = await rest.get().uri('/scan').retrieve().bodyStream().first;
    return utf8.decode(chunk);
  }

  setUp(() {
    server = MockHttpTransport();
    closed = [];
  });

  test('sent again after a success: the second answer, the first '
      'closed', () async {
    answer('one');
    answer('two');
    final rest = client((request, body, execution) async {
      await execution.execute(request, body);
      return await execution.execute(request, body);
    });
    final text = await first(rest);
    expect(text, 'two');
    expect(closed, unorderedEquals(['one', 'two']));
  });

  test('sent twice at once: the answer the interceptor returns, the other '
      'closed', () async {
    answer('one');
    answer('two');
    final rest = client((request, body, execution) async {
      final both = await Future.wait([
        execution.execute(request, body),
        execution.execute(request, body),
      ]);
      return both.first;
    });
    final entity = await rest.get().uri('/scan').retrieve().toEntityStream();
    expect(closed, ['two']);
    final chunk = await entity.body!.first;
    expect(utf8.decode(chunk), 'one');
  });

  test('of two requests in a race the slower answer is closed when it '
      'comes', () async {
    answer('one');
    answer('two');
    final late = Completer<void>();
    final rest = client(
      (request, body, execution) => Future.any([
        execution.execute(request, body),
        late.future.then((_) => execution.execute(request, body)),
      ]),
    );
    final entity = await rest.get().uri('/scan').retrieve().toEntityStream();
    late.complete();
    await pumpEventQueue();
    expect(server.requests, hasLength(2));
    expect(closed, ['two']);
    final chunk = await entity.body!.first;
    expect(utf8.decode(chunk), 'one');
  });

  test('an answer the interceptor refuses is closed', () async {
    answer('a sign-in page');
    final rest = client((request, body, execution) async {
      await execution.execute(request, body);
      throw StateError('not the catalog');
    });
    await expectLater(first(rest), throwsStateError);
    expect(closed, ['a sign-in page']);
  });

  test("the interceptor's own answer is the stream, the server's "
      'closed', () async {
    answer('late');
    final rest = client((request, body, execution) async {
      await execution.execute(request, body);
      return HttpResponse(200, body: utf8.encode('kept'));
    });
    final text = await first(rest);
    expect(text, 'kept');
    expect(closed, ['late']);
  });

  test('an error whose body stalls fails after the read timeout', () async {
    answer('half of the mess', status: 503);
    final rest = RestClient.builder()
        .baseUrl('https://api.neon.books')
        .transport(server)
        .readTimeout(const Duration(milliseconds: 50))
        .build();
    await expectLater(
      first(rest),
      throwsA(
        isA<ResourceAccessException>().having(
          (e) => e.message,
          'message',
          'I/O error on GET request for "https://api.neon.books/scan": no '
              'data within 50 ms (read timeout)',
        ),
      ),
    );
    expect(closed, ['half of the mess']);
  });

  test('the request and its status are logged', () async {
    const logger = 'web.client.RestClient';
    SpringLog.setLevel(logger, SpringLogLevel.debug);
    addTearDown(() => SpringLog.setLevel(logger, null));
    final lines = <String>[];
    addTearDown(
      SpringLog.listen((record) {
        if (record.loggerName == logger) {
          lines.add(record.message);
        }
      }),
    );
    answer('page');
    final rest = client(
      (request, body, execution) => execution.execute(request, body),
    );
    await first(rest);
    server
      ..reset()
      ..when(
        HttpMethod.get,
        '/scan',
      ).fail(HttpTransportException('connection failed: refused'));
    await expectLater(first(rest), throwsA(isA<ResourceAccessException>()));
    expect(lines, [
      '---> GET https://api.neon.books/scan',
      startsWith('<--- 200'),
      '---> GET https://api.neon.books/scan',
      startsWith('<--- ERROR connection failed: refused'),
    ]);
  });
}
