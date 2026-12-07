// The HTTP QUERY method (RFC 10008, Spring Framework 7.1's
// HttpMethod.QUERY) over a real socket: mapped with
// @RequestMapping.of(method: HttpMethod.query), its body read as JSON or
// as form fields, OPTIONS and HEAD answered with Accept-Query.
import 'dart:convert';
import 'dart:io' as io;

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

import 'query_app/query_app.dart';

final ApplicationContextRunner _runner = const ApplicationContextRunner()
    .withUserConfiguration(queryTestBeans)
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
    .withAutoConfiguration(springBootStarterWebAutoConfiguration)
    .withPropertyValues([
      'spring.test.web-environment=random-port',
      'server.address=127.0.0.1',
      'logging.level.root=warn',
    ]);

Future<(int, io.HttpHeaders, String)> _send(
  int port,
  String method,
  String path, {
  String? body,
  String? contentType,
}) async {
  final client = io.HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:$port$path'),
    );
    if (contentType != null) {
      request.headers.set('Content-Type', contentType);
    }
    if (body != null) {
      request.write(body);
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    return (response.statusCode, response.headers, text);
  } finally {
    client.close(force: true);
  }
}

void main() {
  test('QUERY: a JSON body, form fields, a 415 without a Content-Type, '
      'Allow and Accept-Query', () async {
    await _runner.runAsync((context) async {
      final server = await context.context
          .getBean<WebServerStartStopLifecycle>()
          .started;
      final port = server!.port;

      final json = await _send(
        port,
        'QUERY',
        '/query/books',
        body: '{"title": "Dune"}',
        contentType: 'application/json',
      );
      expect(json.$1, 200);
      expect(jsonDecode(json.$3), {'title': 'Dune'});

      final form = await _send(
        port,
        'QUERY',
        '/query/form',
        body: 'q=dune',
        contentType: 'application/x-www-form-urlencoded',
      );
      expect(form.$1, 200);
      expect(form.$3, 'q=dune');

      // A body without a Content-Type, as for POST: a 415.
      final untyped = await _send(port, 'QUERY', '/query/books', body: '{}');
      expect(untyped.$1, 415);

      final options = await _send(port, 'OPTIONS', '/query/books');
      expect(options.$1, 200);
      expect(
        options.$2.value('allow')!.split(', '),
        unorderedEquals(['QUERY', 'HEAD', 'OPTIONS']),
      );
      expect(options.$2.value('accept-query'), 'application/json');

      // HEAD of a path mapped for QUERY only: Allow and Accept-Query, as
      // Spring 7.1's HttpHeadQueryHandler; of a path with a GET, the GET.
      final head = await _send(port, 'HEAD', '/query/books');
      expect(head.$1, 200);
      expect(head.$2.value('accept-query'), 'application/json');
      expect(head.$2.value('allow'), contains('QUERY'));
      final headOfGet = await _send(port, 'HEAD', '/query/form');
      expect(headOfGet.$1, 200);
      expect(headOfGet.$2.value('accept-query'), isNull);

      // Another method on the path: a 405 that allows QUERY.
      final put = await _send(port, 'PUT', '/query/books', body: '{}');
      expect(put.$1, 405);
      expect(put.$2.value('allow'), contains('QUERY'));
    });
  });

  test('the mapping is described with its method', () async {
    await _runner.runAsync((context) async {
      final router = context.context.getBean<RequestMappingHandlerMapping>();
      expect(
        router.mappings,
        contains('QUERY /query/books -> QueryController.books'),
      );
    });
  });
}
