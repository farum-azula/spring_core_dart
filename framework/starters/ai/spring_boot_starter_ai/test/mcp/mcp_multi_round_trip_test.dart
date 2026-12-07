// Multi round-trip requests of the 2026-07-28 revision (SEP-2322): a
// handler answers a tool call, a read or a prompt with an input-required
// result; the server checks its input requests against the client's
// capabilities (-32021), seals its state for the request, its arguments
// and its principal, with an expiry, and refuses a retry whose state it
// cannot open (-32602); a retry's read may not be kept. In a session of
// an earlier revision the server fulfils the input itself. The client
// fulfils the input requests with its handlers and asks again with the
// answers and the state as it came, through the real HTTP transports on
// sockets; a request it has no handler for, a server that keeps asking,
// and input_required where it may not be are McpErrors. The annotated
// tool of the test application, and the properties of the codec.
@TestOn('vm')
library;

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/app/mcp_app.spring.dart';
import '../support/mcp_bridge.dart';
import '../support/mcp_socket_server.dart';

const _shop = McpImplementation(name: 'shop', version: '1.0.0');

const _librarySecret = 'a secret of the library, 32 bytes or more';

const _form = <String, Object?>{
  'elicitation': {'form': <String, Object?>{}},
};

const _accepted = <String, Object?>{
  'confirm': {
    'action': 'accept',
    'content': {'ok': true},
  },
};

const _schema = <String, Object?>{
  'type': 'object',
  'properties': {
    'ok': {'type': 'boolean'},
  },
};

final class _User implements Principal {
  const _User(this.name);

  @override
  final String name;
}

// A tool that asks the user to confirm first, and books on the retry.
McpToolSpecification _bookRoom() => McpToolSpecification(
  const McpToolDefinition(name: 'book_room', inputSchema: {'type': 'object'}),
  (context, arguments) {
    final seats = arguments['seats'];
    final confirmation = context.elicitResult('confirm');
    if (confirmation == null) {
      return McpInputRequiredResult.elicit(
        'confirm',
        McpElicitRequest(
          'Book a reading room for $seats?',
          requestedSchema: _schema,
        ),
        requestState: 'seats=$seats',
      );
    }
    final booked =
        confirmation.action == McpElicitAction.accept &&
        confirmation.content?['ok'] == true;
    return McpCallToolResult.text(
      booked ? 'Booked (${context.requestState})' : 'Not booked',
    );
  },
);

// A tool that echoes its state.
McpToolSpecification _reserve() => McpToolSpecification(
  const McpToolDefinition(name: 'reserve', inputSchema: {'type': 'object'}),
  (context, arguments) =>
      McpCallToolResult.text('Reserved (${context.requestState})'),
);

// A resource that asks for the client's roots first, kept a minute.
McpResourceSpecification _rooms() => McpResourceSpecification(
  const McpResourceDefinition(uri: 'library://rooms', name: 'rooms'),
  (context, uri) {
    final roots = context.listRootsResult('roots');
    if (roots == null) {
      return McpInputRequiredResult(
        inputRequests: const {'roots': McpInputRequest.listRoots()},
      );
    }
    return McpReadResourceResult([
      McpTextResourceContents(uri, [for (final r in roots) r.uri].join(',')),
    ]);
  },
  ttl: const Duration(minutes: 1),
  cacheScope: McpCacheScope.public,
);

// A prompt that asks the client's model for a draft first.
McpPromptSpecification _blurb() => McpPromptSpecification(
  const McpPromptDefinition(name: 'blurb'),
  (context, arguments) {
    final draft = context.createMessageResult('draft');
    if (draft == null) {
      return McpInputRequiredResult(
        inputRequests: {
          'draft': McpInputRequest.createMessage(
            McpCreateMessageRequest([
              McpSamplingMessage.text(McpRole.user, 'A blurb for Dune'),
            ], maxTokens: 50),
          ),
        },
        requestState: 'blurb',
      );
    }
    return McpGetPromptResult([
      McpPromptMessage.user(
        '${(draft.content.single as McpTextContent).text} '
        '(${context.requestState})',
      ),
    ]);
  },
);

McpServer _server({
  McpRequestStateCodec? codec,
  int maxInputRounds = McpServer.defaultMaxInputRounds,
  List<McpToolSpecification>? tools,
}) => McpServer(
  const McpImplementation(name: 'library', version: '1.0.0'),
  tools: tools ?? [_bookRoom(), _reserve()],
  resources: [_rooms()],
  prompts: [_blurb()],
  requestStateCodec: codec,
  maxInputRounds: maxInputRounds,
);

var _id = 0;

Future<McpJsonRpcMessage?> _send(
  McpServer server,
  Map<String, Object?> params, {
  String method = 'tools/call',
  Map<String, Object?> capabilities = _form,
  Map<String, Object?> transport = const {},
}) => server.handle(
  McpJsonRpcRequest(++_id, method, {
    ...params,
    '_meta': {
      McpServer.protocolVersionKey: McpProtocolVersions.v2026_07_28,
      McpServer.clientCapabilitiesKey: capabilities,
    },
  }),
  transport: transport,
);

Map<String, Object?> _result(McpJsonRpcMessage? message) {
  expect(message, isA<McpJsonRpcResponse>(), reason: '${message?.toJson()}');
  return (message! as McpJsonRpcResponse).result;
}

McpError _error(McpJsonRpcMessage? message) {
  expect(
    message,
    isA<McpJsonRpcErrorResponse>(),
    reason: '${message?.toJson()}',
  );
  return (message! as McpJsonRpcErrorResponse).error;
}

/// A transport whose server answers each request with what [answer]
/// gives; the requests are kept.
final class _Scripted implements McpClientTransport {
  _Scripted(this.answer);

  final Map<String, Object?> Function(McpJsonRpcRequest request) answer;
  final requests = <McpJsonRpcRequest>[];

  @override
  Future<void> start(
    void Function(McpJsonRpcMessage message) onMessage,
  ) async {}

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) async {
    requests.add(request);
    return McpJsonRpcResponse(request.id, answer(request));
  }

  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async {}

  @override
  Future<void> close({Duration? timeout}) async {}
}

void main() {
  group('the server (2026-07-28)', () {
    test('input_required with its requests and its sealed state, the '
        'server in _meta; the retry with the answers and the state '
        'completes, the state verified for the handler', () async {
      final server = _server();
      final first = _result(
        await _send(server, {
          'name': 'book_room',
          'arguments': {'seats': 2},
        }),
      );
      expect(first['resultType'], 'input_required');
      expect(first['inputRequests'], {
        'confirm': {
          'method': 'elicitation/create',
          'params': {
            'message': 'Book a reading room for 2?',
            'requestedSchema': _schema,
          },
        },
      });
      final state = first['requestState']! as String;
      expect(state, isNot('seats=2'));
      expect((first['_meta']! as Map)[McpServer.serverInfoKey], {
        'name': 'library',
        'version': '1.0.0',
      });

      final done = _result(
        await _send(server, {
          'name': 'book_room',
          'arguments': {'seats': 2},
          'inputResponses': _accepted,
          'requestState': state,
        }),
      );
      expect(done['resultType'], 'complete');
      expect(done['content'], [
        {'type': 'text', 'text': 'Booked (seats=2)'},
      ]);
    });

    test('a changed state, an expired one, one of other arguments, of '
        'another tool or of another principal, and one that is no string '
        'are -32602; so are answers that are no objects', () async {
      var now = DateTime.utc(2026, 12, 1, 12);
      final server = _server(
        codec: McpHmacRequestStateCodec(
          key: List.filled(32, 7),
          ttl: const Duration(minutes: 5),
          clock: () => now,
        ),
      );
      const ana = {'principal': _User('ana')};
      final sealed =
          _result(
                await _send(server, {
                  'name': 'book_room',
                  'arguments': {'seats': 2},
                }, transport: ana),
              )['requestState']!
              as String;
      Future<McpJsonRpcMessage?> retry(
        Object? state, {
        String tool = 'book_room',
        Object? seats = 2,
        Map<String, Object?> transport = ana,
        Object? responses = _accepted,
      }) => _send(server, {
        'name': tool,
        'arguments': {'seats': seats},
        'inputResponses': responses,
        'requestState': state,
      }, transport: transport);

      final changed = '${sealed[0] == 'A' ? 'B' : 'A'}${sealed.substring(1)}';
      for (final refused in [
        await retry(changed),
        await retry('${sealed}x'),
        await retry('no state'),
        await retry(sealed, seats: 3),
        await retry(sealed, tool: 'reserve'),
        await retry(sealed, transport: const {'principal': _User('bob')}),
        await retry(sealed, transport: const {}),
      ]) {
        final error = _error(refused);
        expect(error.code, McpError.invalidParams);
        expect(error.message, 'Invalid or expired requestState');
      }
      expect(_error(await retry(42)).message, 'requestState must be a string');
      expect(
        _error(await retry(sealed, responses: {'confirm': 'yes'})).code,
        McpError.invalidParams,
      );
      expect(_result(await retry(sealed))['resultType'], 'complete');

      now = now.add(const Duration(minutes: 6));
      expect(_error(await retry(sealed)).code, McpError.invalidParams);
    });

    test('an input request the client did not declare: -32021 naming the '
        'capability, after the handler ran', () async {
      final error = _error(
        await _send(_server(), {
          'name': 'book_room',
          'arguments': {'seats': 2},
        }, capabilities: const {}),
      );
      expect(error.code, McpError.missingRequiredClientCapability);
      expect(error.data, {
        'requiredCapabilities': {
          'elicitation': {'form': <String, Object?>{}},
        },
      });
    });

    test('a read retried with input may not be kept: ttlMs 0, private; '
        'a result without a state has none on the wire', () async {
      final server = _server();
      final first = _result(
        await _send(
          server,
          {'uri': 'library://rooms'},
          method: 'resources/read',
          capabilities: const {'roots': <String, Object?>{}},
        ),
      );
      expect(first['resultType'], 'input_required');
      expect(first.containsKey('requestState'), isFalse);
      expect(first.containsKey('ttlMs'), isFalse);
      final read = _result(
        await _send(
          server,
          {
            'uri': 'library://rooms',
            'inputResponses': {
              'roots': {
                'roots': [
                  {'uri': 'file:///srv/books'},
                ],
              },
            },
          },
          method: 'resources/read',
          capabilities: const {'roots': <String, Object?>{}},
        ),
      );
      expect(read['ttlMs'], 0);
      expect(read['cacheScope'], 'private');
      expect((read['contents']! as List).single, {
        'uri': 'library://rooms',
        'text': 'file:///srv/books',
      });
    });

    test('the codec: a key of fewer than 32 bytes, or a ttl of zero, is an '
        "ArgumentError; codecs of one secret open each other's states, "
        'another secret does not', () {
      expect(() => McpHmacRequestStateCodec(key: [1, 2]), throwsArgumentError);
      expect(
        () => McpHmacRequestStateCodec.ofSecret('short'),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('request-state-secret must be at least 32 bytes'),
          ),
        ),
      );
      expect(
        () => McpHmacRequestStateCodec(ttl: Duration.zero),
        throwsArgumentError,
      );
      const secret = 'a secret of the library, 32 bytes or more';
      const binding = McpRequestStateBinding(
        method: 'tools/call',
        name: 'book_room',
        arguments: {'seats': 2, 'floor': 1},
      );
      final sealed = McpHmacRequestStateCodec.ofSecret(
        secret,
      ).seal(binding, 'seats=2');
      expect(
        McpHmacRequestStateCodec.ofSecret(secret).open(binding, sealed),
        'seats=2',
      );
      // The arguments' order does not count.
      expect(
        McpHmacRequestStateCodec.ofSecret(secret).open(
          const McpRequestStateBinding(
            method: 'tools/call',
            name: 'book_room',
            arguments: {'floor': 1, 'seats': 2},
          ),
          sealed,
        ),
        'seats=2',
      );
      expect(
        McpHmacRequestStateCodec.ofSecret(
          '$secret, another',
        ).open(binding, sealed),
        isNull,
      );
    });
  });

  group('in a session (before 2026-07-28)', () {
    test('the server fulfils the input itself, asking the client in its '
        'session, and runs the handler again; a stateless request has '
        'nobody to ask', () async {
      final asked = <String>[];
      McpClient client(McpHttpProtocol protocol) => McpClient(
        'library',
        McpStreamableHttpClientTransport(
          Uri.parse('http://library.test/mcp'),
          McpServerBridge(
            McpHttpServerTransport(_server(), protocol: protocol),
          ),
        ),
        clientInfo: _shop,
        elicitation: (request) {
          asked.add(request.message);
          return const McpElicitResult(
            McpElicitAction.accept,
            content: {'ok': true},
          );
        },
      );
      final session = client(McpHttpProtocol.streamable);
      addTearDown(session.close);
      final result = await session.callTool('book_room', {'seats': 2});
      expect(
        (result.content.single as McpTextContent).text,
        'Booked (seats=2)',
      );
      expect(asked, ['Book a reading room for 2?']);

      final stateless = client(McpHttpProtocol.stateless);
      addTearDown(stateless.close);
      await expectLater(
        stateless.callTool('book_room', {'seats': 2}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('no session to answer in'),
          ),
        ),
      );
    });

    test('a handler that keeps asking fails after maxInputRounds', () async {
      final server = _server(
        maxInputRounds: 2,
        tools: [
          McpToolSpecification(
            const McpToolDefinition(name: 'ask', inputSchema: {}),
            (context, arguments) => McpInputRequiredResult.elicit(
              'again',
              const McpElicitRequest('Again?'),
            ),
          ),
        ],
      );
      var asked = 0;
      final client = McpClient(
        'library',
        McpStreamableHttpClientTransport(
          Uri.parse('http://library.test/mcp'),
          McpServerBridge(McpHttpServerTransport(server)),
        ),
        clientInfo: _shop,
        elicitation: (request) {
          asked++;
          return const McpElicitResult(McpElicitAction.accept);
        },
      );
      addTearDown(client.close);
      await expectLater(
        client.callTool('ask', const {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            'tools/call still required input after 2 rounds',
          ),
        ),
      );
      expect(asked, 2);
    });
  });

  group('the client (2026-07-28)', () {
    test('fulfils the input with its handlers (elicitation, sampling, '
        'roots) and asks again with the answers and the state, through '
        'the real HTTP transports on sockets', () async {
      final socket = await McpSocketServer.start(
        McpHttpServerTransport(_server(), protocol: McpHttpProtocol.modern),
      );
      addTearDown(socket.stop);
      final asked = <McpElicitRequest>[];
      final client = McpClient(
        'library',
        McpStreamableHttpClientTransport(
          socket.url,
          platformHttpTransport(),
          modern: true,
        ),
        clientInfo: _shop,
        protocol: McpClientProtocol.modern,
        elicitation: (request) {
          asked.add(request);
          return const McpElicitResult(
            McpElicitAction.accept,
            content: {'ok': true},
          );
        },
        sampling: (request) =>
            McpCreateMessageResult.text('A desert planet.', model: 'mock'),
        roots: [const McpRoot('file:///srv/books', name: 'books')],
      );
      addTearDown(client.close);

      final result = await client.callTool('book_room', {'seats': 2});
      expect(
        (result.content.single as McpTextContent).text,
        'Booked (seats=2)',
      );
      expect(asked.single.message, 'Book a reading room for 2?');
      expect(asked.single.requestedSchema, _schema);

      final prompt = await client.getPrompt('blurb');
      expect(
        (prompt.messages.single.content as McpTextContent).text,
        'A desert planet. (blurb)',
      );

      final read = await client.readResource('library://rooms');
      expect(
        (read.contents.single as McpTextResourceContents).text,
        'file:///srv/books',
      );
    });

    test('the retry: a new id, the answers and the state as they came; a '
        'retry for the state only waits and sends no answers', () async {
      var round = 0;
      final transport = _Scripted((request) {
        round++;
        return switch (round) {
          1 => {
            'resultType': 'input_required',
            'inputRequests': {
              'confirm': {
                'method': 'elicitation/create',
                'params': {'message': 'Sure?'},
              },
            },
            'requestState': 'opaque-1',
          },
          2 => {'resultType': 'input_required', 'requestState': 'opaque-2'},
          _ => {
            'resultType': 'complete',
            'content': [
              {'type': 'text', 'text': 'Done'},
            ],
          },
        };
      });
      final client = McpClient(
        'library',
        transport,
        clientInfo: _shop,
        protocol: McpClientProtocol.modern,
        elicitation: (request) =>
            const McpElicitResult(McpElicitAction.decline),
      );
      final result = await client.callTool('reserve', {'room': 'A'});
      expect((result.content.single as McpTextContent).text, 'Done');
      final requests = transport.requests;
      expect(requests, hasLength(3));
      expect({for (final r in requests) r.id}, hasLength(3));
      expect(requests[0].params!.containsKey('inputResponses'), isFalse);
      expect(requests[1].params!['inputResponses'], {
        'confirm': {'action': 'decline'},
      });
      expect(requests[1].params!['requestState'], 'opaque-1');
      expect(requests[1].params!['arguments'], {'room': 'A'});
      expect(requests[2].params!.containsKey('inputResponses'), isFalse);
      expect(requests[2].params!['requestState'], 'opaque-2');
      // The client declares elicitation: it has a handler.
      final meta = requests[0].params!['_meta']! as Map;
      expect(
        (meta[McpServer.clientCapabilitiesKey]! as Map).keys,
        contains('elicitation'),
      );
    });

    test('an input request without a handler, a server that keeps asking, '
        'input_required where it may not be, and an unknown resultType '
        'are McpErrors', () async {
      final noSampling = McpClient(
        'library',
        _Scripted(
          (request) => {
            'resultType': 'input_required',
            'inputRequests': {
              'draft': {
                'method': 'sampling/createMessage',
                'params': {'messages': <Object?>[], 'maxTokens': 1},
              },
            },
          },
        ),
        clientInfo: _shop,
        protocol: McpClientProtocol.modern,
        elicitation: (request) => throw StateError('not asked'),
      );
      await expectLater(
        noSampling.getPrompt('blurb'),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('which this client has no handler for'),
          ),
        ),
      );

      final asking = _Scripted(
        (request) => {
          'resultType': 'input_required',
          'inputRequests': {
            'confirm': {
              'method': 'elicitation/create',
              'params': {'message': 'Again?'},
            },
          },
        },
      );
      final patient = McpClient(
        'library',
        asking,
        clientInfo: _shop,
        protocol: McpClientProtocol.modern,
        maxInputRounds: 3,
        elicitation: (request) => const McpElicitResult(McpElicitAction.cancel),
      );
      await expectLater(
        patient.callTool('reserve', const {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('still required input for tools/call after 3 rounds'),
          ),
        ),
      );
      expect(asking.requests, hasLength(4));

      final listing = McpClient(
        'library',
        _Scripted(
          (request) => {'resultType': 'input_required', 'requestState': 's'},
        ),
        clientInfo: _shop,
        protocol: McpClientProtocol.modern,
      );
      await expectLater(listing.listTools(), throwsA(isA<McpError>()));

      final legacy = McpClient(
        'library',
        _Scripted(
          (request) => request.method == 'initialize'
              ? {
                  'protocolVersion': McpProtocolVersions.initialized.first,
                  'capabilities': <String, Object?>{},
                }
              : {'resultType': 'input_required', 'requestState': 's'},
        ),
        clientInfo: _shop,
      );
      await expectLater(
        legacy.callTool('reserve', const {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('only a 2026-07-28 tools/call'),
          ),
        ),
      );

      final unknown = McpClient(
        'library',
        _Scripted((request) => {'resultType': 'task_pending'}),
        clientInfo: _shop,
        protocol: McpClientProtocol.modern,
      );
      await expectLater(
        unknown.callTool('reserve', const {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('resultType task_pending'),
          ),
        ),
      );
    });
  });

  group('auto-configuration', () {
    ApplicationContextRunner runner([List<String> properties = const []]) =>
        const ApplicationContextRunner()
            .withAutoConfiguration(springBootAutoConfiguration)
            .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
            .withAutoConfiguration(springBootStarterAiAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterAiMcpServerAutoConfiguration,
            )
            .withUserConfiguration(
              BeanModule(
                'library',
                [
                  for (final definition in $application.definitions)
                    if (definition.name == 'libraryMcp') definition,
                ],
                introspections: $application.introspections,
                typeTests: $application.typeTests,
                typeDepths: $application.typeDepths,
              ),
            )
            .withPropertyValues([
              'spring.ai.mcp.server.enabled=true',
              'spring.ai.mcp.server.protocol=modern',
              ...properties,
            ]);

    Future<String> firstState(McpServer server) async =>
        _result(
              await _send(server, {
                'name': 'book_room',
                'arguments': {'seats': 4},
              }),
            )['requestState']!
            as String;

    test("the annotated tool's input-required result and its retry; the "
        'state sealed with request-state-secret, which every instance of '
        'the secret opens', () async {
      const secret = [
        'spring.ai.mcp.server.modern.request-state-secret=$_librarySecret',
      ];
      String? sealed;
      await runner(secret).runAsync((context) async {
        expect(context.startupFailure, isNull);
        sealed = await firstState(context.getBean<McpServer>());
      });
      await runner(secret).runAsync((context) async {
        final done = _result(
          await _send(context.getBean<McpServer>(), {
            'name': 'book_room',
            'arguments': {'seats': 4},
            'inputResponses': _accepted,
            'requestState': sealed,
          }),
        );
        expect(done['content'], [
          {'type': 'text', 'text': 'Booked (seats=4)'},
        ]);
      });
      // Without a secret, each instance has a key of its own.
      await runner().runAsync((context) async {
        expect(
          _error(
            await _send(context.getBean<McpServer>(), {
              'name': 'book_room',
              'arguments': {'seats': 4},
              'inputResponses': _accepted,
              'requestState': sealed,
            }),
          ).code,
          McpError.invalidParams,
        );
      });
    });

    test('a secret shorter than 32 bytes stops the startup; '
        'request-state-ttl; an McpRequestStateCodec bean replaces the '
        'codec of the properties', () async {
      await runner([
        'spring.ai.mcp.server.modern.request-state-secret=short',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('request-state-secret must be at least 32 bytes'),
        );
      });
      await runner([
        'spring.ai.mcp.server.modern.request-state-ttl=2m',
      ]).runAsync((context) async {
        expect(
          context.getBean<McpServerModernProperties>().requestStateTtl,
          const Duration(minutes: 2),
        );
      });
      await runner().withBean<McpRequestStateCodec>(_PlainCodec.new).runAsync((
        context,
      ) async {
        expect(
          await firstState(context.getBean<McpServer>()),
          'plain:seats=4',
        );
      });
    });
  });
}

/// A codec that only marks the state (for the test of the bean).
final class _PlainCodec implements McpRequestStateCodec {
  @override
  String seal(McpRequestStateBinding binding, String state) => 'plain:$state';

  @override
  String? open(McpRequestStateBinding binding, String sealed) =>
      sealed.startsWith('plain:') ? sealed.substring(6) : null;
}
