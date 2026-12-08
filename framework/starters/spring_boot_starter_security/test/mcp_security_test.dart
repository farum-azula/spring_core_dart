// An MCP server behind the security chain, its methods under method
// security (docs/security.md, "What is protected"): the chain authenticates
// every request to the MCP endpoint; @PreAuthorize, @Secured and JSR-250
// on @McpTool, @McpResource and @McpPrompt methods meet the user of the
// request that calls them, in every protocol; a refused tool call is a
// tool error, a refused read or prompt a JSON-RPC error, neither saying
// more than that access was denied; a session is its user's.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_security/spring_auto_configuration.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/mcp/mcp.dart';
import 'support.dart';

Future<void> _withMcp(
  String protocol,
  Future<void> Function(MockMvc mvc) body, {
  Future<void> Function(ApplicationContext context)? withContext,
}) => const ApplicationContextRunner()
    .withUserConfiguration(mcpSecurityBeans)
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterWebAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiMcpServerAutoConfiguration)
    .withAutoConfiguration(springSecurityCoreAutoConfiguration)
    .withAutoConfiguration(springBootStarterSecurityAutoConfiguration)
    .withPropertyValues([
      'spring.test.web-environment=mock',
      'logging.level.root=off',
      'spring.ai.mcp.server.enabled=true',
      'spring.ai.mcp.server.protocol=$protocol',
    ])
    .runAsync((started) async {
      final failure = started.startupFailure;
      if (failure != null) {
        fail('The application failed to start: $failure');
      }
      await body(MockMvc.of(started.context));
      await withContext?.call(started.context);
    });

const _modernMeta = <String, Object?>{
  McpServer.protocolVersionKey: McpProtocolVersions.v2026_07_28,
  McpServer.clientCapabilitiesKey: <String, Object?>{},
};

/// A client of one protocol, as one user (or none).
final class _Client {
  _Client(this.mvc, this.protocol, this.user);

  final MockMvc mvc;
  final String protocol;
  String? user;
  String? session;
  var _id = 0;

  bool get _modern => protocol == 'modern';

  Map<String, String> get _auth => user == null ? const {} : basic(user!, 'pw');

  Future<MvcResult> post(
    String method, [
    Map<String, Object?> params = const {},
    Map<String, String> headers = const {},
  ]) => mvc.perform(
    request(
      HttpMethod.post,
      '/mcp',
      headers: {
        'accept': 'application/json, text/event-stream',
        ..._auth,
        'mcp-session-id': ?session,
        if (_modern) 'mcp-method': method,
        ...headers,
      },
      contentType: 'application/json',
      body: jsonEncode({
        'jsonrpc': '2.0',
        'id': ++_id,
        'method': method,
        'params': {
          ...params,
          if (_modern) '_meta': _modernMeta,
        },
      }),
    ),
  );

  /// Opens a session (streamable), else nothing.
  Future<void> open() async {
    if (protocol != 'streamable') {
      return;
    }
    final answer = await post('initialize', {
      'protocolVersion': '2025-11-25',
      'capabilities': <String, Object?>{},
      'clientInfo': {'name': 'test', 'version': '1'},
    });
    expect(answer.status, 200, reason: answer.response.bodyText);
    session = answer.header('mcp-session-id');
    expect(session, isNotNull);
  }

  /// The JSON-RPC answer of [method].
  Future<Map<String, Object?>> call(
    String method,
    Map<String, Object?> params, {
    String? name,
  }) async {
    final answer = await post(method, params, {
      if (_modern && name != null) 'mcp-name': name,
    });
    expect(answer.status, 200, reason: answer.response.bodyText);
    return _message(answer.response.bodyText);
  }

  Future<Map<String, Object?>> tool(
    String name, [
    Map<String, Object?> arguments = const {},
  ]) => call('tools/call', {
    'name': name,
    'arguments': arguments,
  }, name: name);
}

// The answer of a JSON body or of the last event of a stream.
Map<String, Object?> _message(String body) {
  if (body.trimLeft().startsWith('{')) {
    return jsonDecode(body) as Map<String, Object?>;
  }
  final data = [
    for (final line in const LineSplitter().convert(body))
      if (line.startsWith('data: ')) line.substring(6),
  ];
  return jsonDecode(data.last) as Map<String, Object?>;
}

String _text(Map<String, Object?> answer) {
  final result = answer['result']! as Map<String, Object?>;
  final content = result['content']! as List<Object?>;
  return (content.single! as Map<String, Object?>)['text']! as String;
}

bool _isError(Map<String, Object?> answer) =>
    (answer['result']! as Map<String, Object?>)['isError'] == true;

void main() {
  for (final protocol in const ['streamable', 'stateless', 'modern']) {
    group(protocol, () {
      test('an anonymous request is refused by the chain with 401', () {
        return _withMcp(protocol, (mvc) async {
          final anonymous = _Client(mvc, protocol, null);
          final answer = await anonymous.post('tools/list');
          expect(answer.status, 401);
        });
      });

      test('a tool runs as the user of its request', () {
        return _withMcp(protocol, (mvc) async {
          for (final user in mcpUsers.keys) {
            final client = _Client(mvc, protocol, user);
            await client.open();
            expect(_text(await client.tool('who_am_i')), user);
          }
        });
      });

      test('@PreAuthorize, @Secured and @RolesAllowed on tools: allowed '
          'for the roles they name, a tool error for the others', () {
        return _withMcp(protocol, (mvc) async {
          const allowed = {
            'remove_book': {'admin'},
            'edit_book': {'editor'},
            'read_book': {'reader', 'editor'},
          };
          for (final MapEntry(key: tool, value: users) in allowed.entries) {
            for (final user in mcpUsers.keys) {
              final client = _Client(mvc, protocol, user);
              await client.open();
              final answer = await client.tool(tool, {'isbn': '0441013597'});
              if (users.contains(user)) {
                expect(_isError(answer), isFalse, reason: '$tool as $user');
                expect(_text(answer), endsWith('0441013597'));
              } else {
                expect(_isError(answer), isTrue, reason: '$tool as $user');
                expect(_text(answer), 'Access Denied');
              }
            }
          }
        });
      });

      test('a rule on the arguments meets the arguments of the call', () {
        return _withMcp(protocol, (mvc) async {
          final reader = _Client(mvc, protocol, 'reader');
          await reader.open();
          final own = await reader.tool('my_shelf', {'owner': 'reader'});
          expect(_text(own), 'shelf of reader');
          final other = await reader.tool('my_shelf', {'owner': 'admin'});
          expect(_isError(other), isTrue);
        });
      });

      test('a resource and a prompt under @PreAuthorize: read by the '
          'admin, a JSON-RPC error for the others', () {
        return _withMcp(protocol, (mvc) async {
          for (final user in mcpUsers.keys) {
            final client = _Client(mvc, protocol, user);
            await client.open();
            final read = await client.call('resources/read', {
              'uri': 'library://audit',
            }, name: 'library://audit');
            final prompt = await client.call('prompts/get', {
              'name': 'purge',
            }, name: 'purge');
            if (user == 'admin') {
              expect(read['result'], isNotNull, reason: '$read');
              expect(prompt['result'], isNotNull, reason: '$prompt');
            } else {
              for (final answer in [read, prompt]) {
                expect(answer['error'], {
                  'code': McpError.internalError,
                  'message': 'Internal error',
                }, reason: '$user: $answer');
              }
            }
          }
        });
      });
    });
  }

  group('streamable sessions', () {
    test('a session opened by one user is not found for another', () {
      return _withMcp('streamable', (mvc) async {
        final admin = _Client(mvc, 'streamable', 'admin');
        await admin.open();
        final stolen = _Client(mvc, 'streamable', 'reader')
          ..session = admin.session;
        final answer = await stolen.post('tools/call', {
          'name': 'who_am_i',
          'arguments': <String, Object?>{},
        });
        expect(answer.status, 404);
        final listen = await mvc.perform(
          request(
            HttpMethod.get,
            '/mcp',
            headers: {
              ...basic('reader', 'pw'),
              'accept': 'text/event-stream',
              'mcp-session-id': admin.session!,
            },
          ),
        );
        expect(listen.status, 404);
        final delete = await mvc.perform(
          request(
            HttpMethod.delete,
            '/mcp',
            headers: {
              ...basic('reader', 'pw'),
              'mcp-session-id': admin.session!,
            },
          ),
        );
        expect(delete.status, 404);
        expect(_text(await admin.tool('who_am_i')), 'admin');
        final own = await mvc.perform(
          request(
            HttpMethod.delete,
            '/mcp',
            headers: {
              ...basic('admin', 'pw'),
              'mcp-session-id': admin.session!,
            },
          ),
        );
        expect(own.status, 200);
      });
    });
  });

  test('without a request (the stdio transport), nobody is signed in: an '
      'open tool runs, a secured one is a tool error', () {
    return _withMcp(
      'stateless',
      (mvc) async {},
      withContext: (context) async {
        final server = context.getBean<McpServer>();
        Future<Map<String, Object?>> call(String tool) async {
          final answer = await server.handle(
            McpJsonRpcMessage.fromJson({
              'jsonrpc': '2.0',
              'id': 1,
              'method': 'tools/call',
              'params': {
                'name': tool,
                'arguments': {'isbn': '0441013597'},
              },
            }),
          );
          return answer!.toJson();
        }

        expect(_text(await call('who_am_i')), 'nobody');
        for (final tool in ['remove_book', 'edit_book', 'read_book']) {
          final answer = await call(tool);
          expect(_isError(answer), isTrue, reason: tool);
          expect(_text(answer), isNot(contains('0441013597')));
        }
      },
    );
  });
}
