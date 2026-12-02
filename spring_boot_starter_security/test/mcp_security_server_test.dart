// The MCP application of mcp_security_test.dart on a real dart:io server:
// a session opened over the wire by one user is not found for another,
// and a secured tool answered as a stream of events meets the user of its
// own request.
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_security/spring_auto_configuration.dart';
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/mcp/mcp.dart';

Future<void> _server(Future<void> Function(Uri endpoint) body) =>
    const ApplicationContextRunner()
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
          'spring.test.web-environment=random-port',
          'server.address=127.0.0.1',
          'logging.level.root=off',
          'spring.ai.mcp.server.enabled=true',
        ])
        .runAsync((started) async {
          final failure = started.startupFailure;
          if (failure != null) {
            fail('The application failed to start: $failure');
          }
          final lifecycle = started.context
              .getBean<WebServerStartStopLifecycle>();
          final server = (await lifecycle.started)!;
          await body(Uri.parse('http://127.0.0.1:${server.port}/mcp'));
        });

/// A POST of [message] to [endpoint] as [user]: its status, session id
/// and body.
Future<(int, String?, String)> _post(
  Uri endpoint,
  String user,
  Map<String, Object?> message, {
  String? session,
}) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(endpoint);
    request.headers
      ..set(
        'authorization',
        'Basic ${base64.encode(utf8.encode('$user:pw'))}',
      )
      ..set('accept', 'application/json, text/event-stream')
      ..contentType = ContentType.json;
    if (session != null) {
      request.headers.set('mcp-session-id', session);
    }
    request.write(jsonEncode(message));
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return (
      response.statusCode,
      response.headers.value('mcp-session-id'),
      body,
    );
  } finally {
    client.close(force: true);
  }
}

Map<String, Object?> _call(int id, String tool) => {
  'jsonrpc': '2.0',
  'id': id,
  'method': 'tools/call',
  'params': {
    'name': tool,
    'arguments': {'isbn': '0441013597'},
  },
};

// The answer, the data of the stream's last event.
Map<String, Object?> _answer(String events) => jsonDecode(
  const LineSplitter()
      .convert(events)
      .lastWhere((line) => line.startsWith('data: '))
      .substring(6),
) as Map<String, Object?>;

String _text(Map<String, Object?> answer) =>
    (((answer['result']! as Map)['content']! as List).single! as Map)['text']!
        as String;

void main() {
  test("over the wire: a session is its user's, a secured tool meets the "
      'user of its request', () {
    return _server((endpoint) async {
      final (status, session, _) = await _post(endpoint, 'admin', {
        'jsonrpc': '2.0',
        'id': 1,
        'method': 'initialize',
        'params': {
          'protocolVersion': '2025-11-25',
          'capabilities': <String, Object?>{},
          'clientInfo': {'name': 'test', 'version': '1'},
        },
      });
      expect(status, 200);
      expect(session, isNotNull);

      final (stolen, _, _) = await _post(
        endpoint,
        'reader',
        _call(2, 'remove_book'),
        session: session,
      );
      expect(stolen, 404);

      final (ownStatus, _, own) = await _post(
        endpoint,
        'admin',
        _call(3, 'remove_book'),
        session: session,
      );
      expect(ownStatus, 200);
      expect(_text(_answer(own)), 'removed 0441013597');

      final (_, readerSession, _) = await _post(endpoint, 'reader', {
        'jsonrpc': '2.0',
        'id': 4,
        'method': 'initialize',
        'params': {
          'protocolVersion': '2025-11-25',
          'capabilities': <String, Object?>{},
          'clientInfo': {'name': 'test', 'version': '1'},
        },
      });
      final (_, _, refused) = await _post(
        endpoint,
        'reader',
        _call(5, 'remove_book'),
        session: readerSession,
      );
      final answer = _answer(refused);
      expect((answer['result']! as Map)['isError'], isTrue);
      expect(_text(answer), 'Access Denied');
    });
  });
}
