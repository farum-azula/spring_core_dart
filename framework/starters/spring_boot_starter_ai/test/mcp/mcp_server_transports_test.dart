// The MCP server's transports: stdio (a message per line, requests
// answered as they come, a line that is not JSON-RPC, list changes once
// initialized) and HTTP (Streamable HTTP with sessions, without them, the
// 2026-07-28 revision with its headers and subscriptions; JSON or a
// stream of events; origins, sizes, methods and sessions refused).
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_http_server_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_stdio_server_transport.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show MockServerHttpRequest, MockServerHttpResponse;
import 'package:test/test.dart';

McpServer _server() => McpServer(
  const McpImplementation(name: 'books', version: '1.0.0'),
  tools: [
    McpToolSpecification(
      const McpToolDefinition(name: 'slow', inputSchema: {'type': 'object'}),
      (context, arguments) async {
        context.progress(1, total: 2);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return McpCallToolResult.text('slow done');
      },
    ),
    McpToolSpecification(
      const McpToolDefinition(name: 'fast', inputSchema: {'type': 'object'}),
      (context, arguments) => McpCallToolResult.text('fast done'),
    ),
  ],
);

String _line(Map<String, Object?> message) => '${jsonEncode(message)}\n';

Map<String, Object?> _initialize(Object id) => {
  'jsonrpc': '2.0',
  'id': id,
  'method': 'initialize',
  'params': {
    'protocolVersion': '2025-11-25',
    'capabilities': <String, Object?>{},
    'clientInfo': {'name': 'test', 'version': '1'},
  },
};

Map<String, Object?> _call(Object id, String name, {Object? progress}) => {
  'jsonrpc': '2.0',
  'id': id,
  'method': 'tools/call',
  'params': {
    'name': name,
    if (progress != null) '_meta': {'progressToken': progress},
  },
};

const _initialized = {'jsonrpc': '2.0', 'method': 'notifications/initialized'};

void main() {
  group('stdio', () {
    test('a message per line: the fast request answered before the slow one, '
        'a line that is not JSON a parse error, a list change after '
        'initialized', () async {
      final server = _server();
      final input = StreamController<List<int>>();
      final output = StreamController<List<int>>();
      final lines = <Map<String, Object?>>[];
      final read = output.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .forEach(
            (line) => lines.add(jsonDecode(line) as Map<String, Object?>),
          );
      final serving = McpStdioServerTransport(
        server,
        input: input.stream,
        output: output.sink,
      ).serve();

      server
        ..removeTool('fast')
        ..addTool(
          McpToolSpecification(
            const McpToolDefinition(
              name: 'fast',
              inputSchema: {'type': 'object'},
            ),
            (context, arguments) => McpCallToolResult.text('fast done'),
          ),
        );
      input
        ..add(utf8.encode(_line(_initialize(1))))
        ..add(utf8.encode(_line(_initialized)))
        ..add(utf8.encode('\n{not json\n'))
        ..add(utf8.encode(_line(_call(2, 'slow', progress: 'p'))))
        ..add(utf8.encode(_line(_call(3, 'fast'))));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      server.removeTool('fast');
      await input.close();
      await serving;
      await output.close();
      await read;

      expect(lines.first['id'], 1);
      expect((lines.first['result']! as Map)['protocolVersion'], '2025-11-25');
      expect(lines[1], {
        'jsonrpc': '2.0',
        'error': {'code': -32700, 'message': 'Parse error'},
      });
      final rest = [
        for (final line in lines.skip(2)) line['id'] ?? line['method'],
      ];
      expect(rest, [
        'notifications/progress',
        3,
        McpServer.toolsListChanged,
        2,
      ]);
    });
  });

  group('HTTP', () {
    Future<MockServerHttpResponse> send(
      McpHttpServerTransport transport,
      HttpMethod method, {
      Map<String, Object?>? body,
      Map<String, String> headers = const {},
      String path = '/mcp',
      bool events = false,
      Principal? principal,
    }) async {
      final request = MockServerHttpRequest(method, path)
        ..principal = principal
        ..headers.set(
          'accept',
          events ? 'application/json, text/event-stream' : 'application/json',
        );
      headers.forEach(request.headers.set);
      if (body != null) {
        request.setBody(jsonEncode(body));
      }
      final response = MockServerHttpResponse();
      final handler = transport.getHandler(request);
      expect(handler, isNotNull);
      await handler!.handle(request, response);
      return response;
    }

    test('another path is not its business', () {
      final transport = McpHttpServerTransport(_server());
      expect(
        transport.getHandler(MockServerHttpRequest(HttpMethod.post, '/api')),
        isNull,
      );
    });

    test('streamable: initialize opens a session; a request without it, or '
        'of an unknown one, is refused; a notification is accepted; a call '
        'answered as JSON or as events with its progress; DELETE ends the '
        'session', () async {
      final transport = McpHttpServerTransport(_server());
      final init = await send(transport, HttpMethod.post, body: _initialize(1));
      expect(init.statusCode, 200);
      final id = init.headers[McpHttpServerTransport.sessionIdHeader]!;
      expect(id, hasLength(36));
      expect(
        ((init.json! as Map)['result'] as Map)['protocolVersion'],
        '2025-11-25',
      );

      final missing = await send(
        transport,
        HttpMethod.post,
        body: _call(2, 'fast'),
      );
      expect(missing.statusCode, 400);
      final unknown = await send(
        transport,
        HttpMethod.post,
        body: _call(2, 'fast'),
        headers: {McpHttpServerTransport.sessionIdHeader: 'nope'},
      );
      expect(unknown.statusCode, 404);
      final session = {McpHttpServerTransport.sessionIdHeader: id};
      final accepted = await send(
        transport,
        HttpMethod.post,
        body: _initialized,
        headers: session,
      );
      expect(accepted.statusCode, 202);

      final json = await send(
        transport,
        HttpMethod.post,
        body: _call(3, 'fast'),
        headers: session,
      );
      expect(json.headers.contentType, startsWith('application/json'));
      expect(((json.json! as Map)['result'] as Map)['content'], [
        {'type': 'text', 'text': 'fast done'},
      ]);

      final stream = await send(
        transport,
        HttpMethod.post,
        body: _call(4, 'slow', progress: 7),
        headers: session,
        events: true,
      );
      expect(stream.headers.contentType, MediaType.textEventStream);
      final events = [
        for (final event in stream.events)
          jsonDecode(event.data!) as Map<String, Object?>,
      ];
      expect(
        [for (final e in events) e['method'] ?? e['id']],
        [
          'notifications/progress',
          4,
        ],
      );

      final version = await send(
        transport,
        HttpMethod.post,
        body: _call(5, 'fast'),
        headers: {
          ...session,
          McpHttpServerTransport.protocolVersionHeader: '2020-01-01',
        },
      );
      expect(version.statusCode, 400);

      expect(transport.sessionCount, 1);
      final deleted = await send(
        transport,
        HttpMethod.delete,
        headers: session,
      );
      expect(deleted.statusCode, 200);
      expect(transport.sessionCount, 0);
      final gone = await send(
        transport,
        HttpMethod.post,
        body: _call(6, 'fast'),
        headers: session,
      );
      expect(gone.statusCode, 404);
    });

    test("streamable: GET streams the session's list changes until the "
        'client goes away', () async {
      final server = _server();
      final transport = McpHttpServerTransport(server);
      final init = await send(transport, HttpMethod.post, body: _initialize(1));
      final id = init.headers[McpHttpServerTransport.sessionIdHeader]!;
      final request = MockServerHttpRequest(HttpMethod.get, '/mcp')
        ..headers.set('accept', MediaType.textEventStream)
        ..headers.set(McpHttpServerTransport.sessionIdHeader, id);
      final response = MockServerHttpResponse();
      final listening = transport
          .getHandler(request)!
          .handle(request, response);
      await response.committed;
      server.removeTool('fast');
      await Future<void>.delayed(Duration.zero);
      response.disconnect();
      await listening;
      expect(
        [
          for (final e in response.events)
            (jsonDecode(e.data!) as Map)['method'],
        ],
        [McpServer.toolsListChanged],
      );
    });

    test(
      'a keep-alive of 0 is none (not a comment as fast as it can)',
      () async {
        final transport = McpHttpServerTransport(
          _server(),
          keepAliveInterval: Duration.zero,
        );
        final init = await send(
          transport,
          HttpMethod.post,
          body: _initialize(1),
        );
        final id = init.headers[McpHttpServerTransport.sessionIdHeader]!;
        final request = MockServerHttpRequest(HttpMethod.get, '/mcp')
          ..headers.set('accept', MediaType.textEventStream)
          ..headers.set(McpHttpServerTransport.sessionIdHeader, id);
        final response = MockServerHttpResponse();
        final listening = transport
            .getHandler(request)!
            .handle(request, response);
        await response.committed;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        response.disconnect();
        await listening;
        expect(response.bodyText, isNot(contains('keep-alive')));
      },
    );

    test('stateless: no session, only POST', () async {
      final transport = McpHttpServerTransport(
        _server(),
        protocol: McpHttpProtocol.stateless,
      );
      final init = await send(transport, HttpMethod.post, body: _initialize(1));
      expect(init.headers[McpHttpServerTransport.sessionIdHeader], isNull);
      final call = await send(
        transport,
        HttpMethod.post,
        body: _call(2, 'fast'),
      );
      expect(((call.json! as Map)['result'] as Map)['content'], isNotEmpty);
      final get = await send(transport, HttpMethod.get);
      expect(get.statusCode, 405);
      expect(get.headers['allow'], 'POST');
    });

    test('2026-07-28: the Mcp-Method and Mcp-Name headers checked against '
        'the body; subscriptions/listen acknowledged, then the changes it '
        'asked for, tagged with its id', () async {
      final server = _server();
      final transport = McpHttpServerTransport(
        server,
        protocol: McpHttpProtocol.modern,
      );
      const meta = {
        McpServer.protocolVersionKey: '2026-07-28',
        McpServer.clientCapabilitiesKey: <String, Object?>{},
      };
      final body = {
        'jsonrpc': '2.0',
        'id': 1,
        'method': 'tools/call',
        'params': {'name': 'fast', '_meta': meta},
      };
      final ok = await send(
        transport,
        HttpMethod.post,
        body: body,
        headers: {'mcp-method': 'tools/call', 'mcp-name': 'fast'},
      );
      expect(((ok.json! as Map)['result'] as Map)['resultType'], 'complete');
      final mismatch = await send(
        transport,
        HttpMethod.post,
        body: body,
        headers: {'mcp-method': 'tools/call', 'mcp-name': 'slow'},
      );
      expect(mismatch.statusCode, 400);
      expect(
        ((mismatch.json! as Map)['error'] as Map)['code'],
        McpError.headerMismatch,
      );

      final request = MockServerHttpRequest(HttpMethod.post, '/mcp')
        ..headers.set('accept', 'application/json, text/event-stream')
        ..headers.set('mcp-method', 'subscriptions/listen')
        ..setBody(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': 'sub-1',
            'method': 'subscriptions/listen',
            'params': {
              '_meta': meta,
              'notifications': {'toolsListChanged': true},
            },
          }),
        );
      final response = MockServerHttpResponse();
      final listening = transport
          .getHandler(request)!
          .handle(request, response);
      await response.committed;
      server
        ..removePrompt('none')
        ..removeTool('fast');
      await Future<void>.delayed(Duration.zero);
      response.disconnect();
      await listening;
      final events = [
        for (final e in response.events)
          jsonDecode(e.data!) as Map<String, Object?>,
      ];
      expect(
        [for (final e in events) e['method']],
        [
          'notifications/subscriptions/acknowledged',
          McpServer.toolsListChanged,
        ],
      );
      expect(
        ((events.last['params']! as Map)['_meta']
            as Map)['io.modelcontextprotocol/subscriptionId'],
        'sub-1',
      );
    });

    test(
      'refused: a browser origin not allowed, a body too large, a body '
      'that is not JSON, too many sessions, DELETE when disallowed',
      () async {
        final transport = McpHttpServerTransport(
          _server(),
          allowedOrigins: AllowedOrigins(allowedOrigins: ['https://app.test']),
          maxRequestSize: 64,
          maxSessions: 1,
          disallowDelete: true,
        );
        final evil = await send(
          transport,
          HttpMethod.post,
          body: _initialize(1),
          headers: {'origin': 'https://evil.test'},
        );
        expect(evil.statusCode, 403);
        final allowed = await send(
          transport,
          HttpMethod.post,
          body: {'jsonrpc': '2.0', 'id': 1, 'method': 'ping'},
          headers: {'origin': 'https://app.test'},
        );
        expect(allowed.statusCode, isNot(403));
        final large = await send(
          transport,
          HttpMethod.post,
          body: _initialize(1),
        );
        expect(large.statusCode, 413);

        final request = MockServerHttpRequest(HttpMethod.post, '/mcp')
          ..setBody('{nope');
        final response = MockServerHttpResponse();
        await transport.getHandler(request)!.handle(request, response);
        expect(response.statusCode, 400);
        expect(
          ((response.json! as Map)['error'] as Map)['code'],
          McpError.parseError,
        );
        // JSON whose string is not valid UTF-8: not read with a
        // replacement character.
        final latin = MockServerHttpRequest(HttpMethod.post, '/mcp')
          ..setBody([
            ...utf8.encode('{"jsonrpc":"2.0","id":1,"method":"pi'),
            0xE9,
            ...utf8.encode('"}'),
          ]);
        final refused = MockServerHttpResponse();
        await transport.getHandler(latin)!.handle(latin, refused);
        expect(refused.statusCode, 400);
        expect(
          ((refused.json! as Map)['error'] as Map)['code'],
          McpError.parseError,
        );

        final roomy = McpHttpServerTransport(
          _server(),
          maxSessions: 1,
          disallowDelete: true,
        );
        await send(roomy, HttpMethod.post, body: _initialize(1));
        final full = await send(roomy, HttpMethod.post, body: _initialize(2));
        expect(full.statusCode, 503);
        final delete = await send(roomy, HttpMethod.delete);
        expect(delete.statusCode, 405);
        expect(delete.headers['allow'], 'GET, POST');
      },
    );

    test(
      'bounded per client: sessions of one address, GET streams of a '
      'session, listen streams of an address, resource subscriptions',
      () async {
        MockServerHttpRequest request(
          HttpMethod method, {
          String address = '203.0.113.7',
          Map<String, Object?>? body,
          Map<String, String> headers = const {},
        }) {
          final request = MockServerHttpRequest(method, '/mcp')
            ..remoteAddress = address
            ..headers.set('accept', 'application/json, text/event-stream');
          headers.forEach(request.headers.set);
          if (body != null) {
            request.setBody(jsonEncode(body));
          }
          return request;
        }

        Future<MockServerHttpResponse> handle(
          McpHttpServerTransport transport,
          MockServerHttpRequest request,
        ) async {
          final response = MockServerHttpResponse();
          await transport.getHandler(request)!.handle(request, response);
          return response;
        }

        final transport = McpHttpServerTransport(
          McpServer(
            const McpImplementation(name: 'books', version: '1.0.0'),
            resourceSubscribe: true,
            maxResourceSubscriptions: 2,
          ),
          maxSessionsPerClient: 2,
          maxStreamsPerSession: 1,
        );
        final first = await handle(
          transport,
          request(HttpMethod.post, body: _initialize(1)),
        );
        await handle(transport, request(HttpMethod.post, body: _initialize(2)));
        final third = await handle(
          transport,
          request(HttpMethod.post, body: _initialize(3)),
        );
        expect(third.statusCode, 429);
        final elsewhere = await handle(
          transport,
          request(
            HttpMethod.post,
            address: '198.51.100.9',
            body: _initialize(4),
          ),
        );
        expect(elsewhere.statusCode, 200);
        expect(transport.sessionCount, 3);

        final session = {
          McpHttpServerTransport.sessionIdHeader:
              first.headers[McpHttpServerTransport.sessionIdHeader]!,
        };
        await handle(
          transport,
          request(HttpMethod.post, body: _initialized, headers: session),
        );
        final stream = request(HttpMethod.get, headers: session);
        final open = MockServerHttpResponse();
        final listening = transport.getHandler(stream)!.handle(stream, open);
        await open.committed;
        final second = await handle(
          transport,
          request(HttpMethod.get, headers: session),
        );
        expect(second.statusCode, 409);
        open.disconnect();
        await listening;

        Future<Map<String, Object?>> subscribe(int id, String uri) async =>
            (await handle(
                  transport,
                  request(
                    HttpMethod.post,
                    headers: {...session, 'accept': 'application/json'},
                    body: {
                      'jsonrpc': '2.0',
                      'id': id,
                      'method': 'resources/subscribe',
                      'params': {'uri': uri},
                    },
                  ),
                )).json!
                as Map<String, Object?>;
        expect(
          (await subscribe(10, 'books://1')).containsKey('result'),
          isTrue,
        );
        expect(
          (await subscribe(11, 'books://2')).containsKey('result'),
          isTrue,
        );
        expect(
          (await subscribe(12, 'books://2')).containsKey('result'),
          isTrue,
        );
        final over = await subscribe(13, 'books://3');
        expect((over['error']! as Map)['code'], McpError.invalidParams);

        final modern = McpHttpServerTransport(
          McpServer(
            const McpImplementation(name: 'books', version: '1.0.0'),
            maxResourceSubscriptions: 1,
          ),
          protocol: McpHttpProtocol.modern,
          maxListenStreamsPerClient: 1,
        );
        MockServerHttpRequest listen(
          Object id, [
          List<String> resources = const [],
        ]) => request(
          HttpMethod.post,
          headers: {'mcp-method': 'subscriptions/listen'},
          body: {
            'jsonrpc': '2.0',
            'id': id,
            'method': 'subscriptions/listen',
            'params': {
              '_meta': {
                McpServer.protocolVersionKey: '2026-07-28',
                McpServer.clientCapabilitiesKey: <String, Object?>{},
              },
              'notifications': {
                'toolsListChanged': true,
                'resourceSubscriptions': resources,
              },
            },
          },
        );
        final tooMany = await handle(
          modern,
          listen('sub-0', ['books://1', 'books://2']),
        );
        expect(
          ((tooMany.json! as Map)['error'] as Map)['code'],
          McpError.invalidParams,
        );
        final held = listen('sub-1', ['books://1']);
        final heldResponse = MockServerHttpResponse();
        final holding = modern.getHandler(held)!.handle(held, heldResponse);
        await heldResponse.committed;
        final refused = await handle(modern, listen('sub-2'));
        expect(refused.statusCode, 429);
        heldResponse.disconnect();
        await holding;
        final again = listen('sub-3');
        final againResponse = MockServerHttpResponse();
        final reopened = modern.getHandler(again)!.handle(again, againResponse);
        await againResponse.committed;
        expect(againResponse.statusCode, 200);
        againResponse.disconnect();
        await reopened;
      },
    );

    test(
      'an IPv6 client is its /64 for every cap, an IPv4-mapped one its IPv4 '
      'address; the listen streams of all clients have a cap too',
      () async {
        MockServerHttpRequest request(
          String address,
          Map<String, Object?> body, {
          Map<String, String> headers = const {},
        }) {
          final request = MockServerHttpRequest(HttpMethod.post, '/mcp')
            ..remoteAddress = address
            ..headers.set('accept', 'application/json, text/event-stream')
            ..setBody(jsonEncode(body));
          headers.forEach(request.headers.set);
          return request;
        }

        Future<int> status(
          McpHttpServerTransport transport,
          MockServerHttpRequest request,
        ) async {
          final response = MockServerHttpResponse();
          await transport.getHandler(request)!.handle(request, response);
          return response.statusCode;
        }

        final sessions = McpHttpServerTransport(
          McpServer(const McpImplementation(name: 'books', version: '1.0.0')),
          maxSessionsPerClient: 2,
        );
        expect(
          await status(sessions, request('2001:db8:1:2::a', _initialize(1))),
          200,
        );
        expect(
          await status(sessions, request('2001:db8:1:2::b', _initialize(2))),
          200,
        );
        expect(
          await status(
            sessions,
            request('2001:db8:1:2:ffff:ffff:ffff:c', _initialize(3)),
          ),
          429,
        );
        expect(
          await status(sessions, request('2001:db8:1:3::a', _initialize(4))),
          200,
        );
        expect(
          await status(sessions, request('198.51.100.9', _initialize(5))),
          200,
        );
        expect(
          await status(
            sessions,
            request('::ffff:198.51.100.9', _initialize(6)),
          ),
          200,
        );
        expect(
          await status(sessions, request('198.51.100.9', _initialize(7))),
          429,
        );

        final modern = McpHttpServerTransport(
          McpServer(const McpImplementation(name: 'books', version: '1.0.0')),
          protocol: McpHttpProtocol.modern,
          maxListenStreamsPerClient: 1,
          maxListenStreams: 2,
        );
        MockServerHttpRequest listen(String address, Object id) => request(
          address,
          {
            'jsonrpc': '2.0',
            'id': id,
            'method': 'subscriptions/listen',
            'params': {
              '_meta': {
                McpServer.protocolVersionKey: '2026-07-28',
                McpServer.clientCapabilitiesKey: <String, Object?>{},
              },
              'notifications': {'toolsListChanged': true},
            },
          },
          headers: {'mcp-method': 'subscriptions/listen'},
        );
        final held = <(MockServerHttpResponse, Future<void>)>[];
        Future<void> hold(String address, Object id) async {
          final stream = listen(address, id);
          final response = MockServerHttpResponse();
          final open = modern.getHandler(stream)!.handle(stream, response);
          await response.committed;
          expect(response.statusCode, 200);
          held.add((response, open));
        }

        await hold('2001:db8:5::1', 'a');
        expect(await status(modern, listen('2001:db8:5::2', 'b')), 429);
        await hold('2001:db8:6::1', 'c');
        expect(await status(modern, listen('2001:db8:7::1', 'd')), 503);
        for (final (response, open) in held) {
          response.disconnect();
          await open;
        }
        await hold('2001:db8:7::1', 'e');
        for (final (response, open) in held.skip(2)) {
          response.disconnect();
          await open;
        }
      },
    );

    test('a session unused for sessionIdleTimeout ends', () async {
      final transport = McpHttpServerTransport(
        _server(),
        sessionIdleTimeout: Duration.zero,
      );
      final init = await send(transport, HttpMethod.post, body: _initialize(1));
      final id = init.headers[McpHttpServerTransport.sessionIdHeader]!;
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final later = await send(
        transport,
        HttpMethod.post,
        body: _call(2, 'fast'),
        headers: {McpHttpServerTransport.sessionIdHeader: id},
      );
      expect(later.statusCode, 404);
    });

    test("a session is its user's: with its id, the requests of another "
        'user, or of none, are 404 on POST, GET and DELETE', () async {
      final transport = McpHttpServerTransport(_server());
      const ada = _User('ada');
      final init = await send(
        transport,
        HttpMethod.post,
        body: _initialize(1),
        principal: ada,
      );
      final id = init.headers[McpHttpServerTransport.sessionIdHeader]!;
      final session = {McpHttpServerTransport.sessionIdHeader: id};
      for (final other in [const _User('bob'), null]) {
        final post = await send(
          transport,
          HttpMethod.post,
          body: _call(2, 'fast'),
          headers: session,
          principal: other,
        );
        expect(post.statusCode, 404, reason: '${other?.name}');
        final listen = await send(
          transport,
          HttpMethod.get,
          headers: session,
          events: true,
          principal: other,
        );
        expect(listen.statusCode, 404, reason: '${other?.name}');
        final delete = await send(
          transport,
          HttpMethod.delete,
          headers: session,
          principal: other,
        );
        expect(delete.statusCode, 404, reason: '${other?.name}');
      }
      final own = await send(
        transport,
        HttpMethod.post,
        body: _call(3, 'fast'),
        headers: session,
        principal: ada,
      );
      expect(own.statusCode, 200);
      expect(transport.sessionCount, 1);

      final anonymous = await send(
        transport,
        HttpMethod.post,
        body: _initialize(4),
      );
      final anonymousSession = {
        McpHttpServerTransport.sessionIdHeader:
            anonymous.headers[McpHttpServerTransport.sessionIdHeader]!,
      };
      final signedIn = await send(
        transport,
        HttpMethod.post,
        body: _call(5, 'fast'),
        headers: anonymousSession,
        principal: ada,
      );
      expect(signedIn.statusCode, 404);
      final stillAnonymous = await send(
        transport,
        HttpMethod.post,
        body: _call(6, 'fast'),
        headers: anonymousSession,
      );
      expect(stillAnonymous.statusCode, 200);
    });
  });
}

final class _User implements Principal {
  const _User(this.name);

  @override
  final String name;
}
