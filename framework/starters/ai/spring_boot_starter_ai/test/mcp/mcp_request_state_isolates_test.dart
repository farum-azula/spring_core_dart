// The request states of input-required results with a pool of server
// isolates (server.isolates.count): without a secret, the codec's key is
// derived from the process's random bytes (IsolateInfo.processSecret),
// which a pool gives every isolate it starts, so a retry that reaches
// another isolate opens its state; another process cannot. The transport
// names what it keeps per isolate for the pool's warning
// (IsolateLocalState).
import 'dart:isolate';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _binding = McpRequestStateBinding(
  method: 'tools/call',
  name: 'book_room',
  arguments: {'seats': 2},
  principal: 'ada',
);

ApplicationContextRunner _runner([List<String> properties = const []]) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiMcpServerAutoConfiguration)
        .withPropertyValues([
          'spring.ai.mcp.server.enabled=true',
          'logging.level.root=off',
          ...properties,
        ]);

/// What a codec without a key seals in a new isolate that was given
/// [secret] as a pool gives it, or none (that isolate's own bytes).
Future<String> _sealedInAnotherIsolate(Uint8List? secret) => Isolate.run(() {
  if (secret != null) {
    IsolateInfo.processSecret = secret;
  }
  return McpHmacRequestStateCodec().seal(_binding, 'seats=2');
});

void main() {
  group('a codec without a key', () {
    test('has the key of the process: another one opens what it sealed', () {
      final sealed = McpHmacRequestStateCodec().seal(_binding, 'seats=2');
      expect(McpHmacRequestStateCodec().open(_binding, sealed), 'seats=2');
      // A configured key is another key.
      expect(
        McpHmacRequestStateCodec(
          key: List.filled(32, 7),
        ).open(_binding, sealed),
        isNull,
      );
    });

    test('in another isolate given the process secret, as a pool gives it, '
        'seals what this one opens', () async {
      final sealed = await _sealedInAnotherIsolate(IsolateInfo.processSecret);
      expect(McpHmacRequestStateCodec().open(_binding, sealed), 'seats=2');
    });

    test('in an isolate with bytes of its own, as another process, seals '
        'what this one cannot open', () async {
      final sealed = await _sealedInAnotherIsolate(null);
      expect(McpHmacRequestStateCodec().open(_binding, sealed), isNull);
    });

    test('warns once, naming the secret and that the isolates share the '
        'key', () {
      final warnings = <String>[];
      final stop = SpringLog.listen((record) {
        if (record.loggerName == 'spring.ai.mcp.server' &&
            record.level == SpringLogLevel.warning) {
          warnings.add(record.message);
        }
      });
      addTearDown(stop);
      McpHmacRequestStateCodec()
        ..seal(_binding, 'a')
        ..seal(_binding, 'b');
      expect(warnings, hasLength(1));
      expect(
        warnings.single,
        allOf(
          contains('spring.ai.mcp.server.modern.request-state-secret'),
          contains('shared by its isolates'),
        ),
      );
    });
  });

  group('the auto-configured server', () {
    test('without a secret, seals with the key of the process (a context '
        'started with refresh() too)', () {
      _runner().run((context) {
        expect(context.startupFailure, isNull);
        final sealed = McpHmacRequestStateCodec().seal(_binding, 'seats=2');
        expect(
          context.getBean<McpServer>().requestStateCodec.open(
            _binding,
            sealed,
          ),
          'seats=2',
        );
      });
    });

    test('with a secret, seals with the secret', () async {
      const secret = 'a secret of the library, 32 bytes or more';
      await _runner([
        'spring.ai.mcp.server.modern.request-state-secret=$secret',
      ]).runAsync((context) async {
        final server = context.getBean<McpServer>();
        final sealed = McpHmacRequestStateCodec.ofSecret(
          secret,
        ).seal(_binding, 'seats=2');
        expect(server.requestStateCodec.open(_binding, sealed), 'seats=2');
        expect(
          server.requestStateCodec.open(
            _binding,
            McpHmacRequestStateCodec().seal(_binding, 'seats=2'),
          ),
          isNull,
        );
      });
    });
  });

  group('the start on a cloud platform without a secret', () {
    // The warnings the start of [properties] logs about replicas.
    Future<List<String>> warnings(List<String> properties) async {
      final logged = <String>[];
      final stop = SpringLog.listen((record) {
        if (record.loggerName == 'spring.ai.mcp.server' &&
            record.level == SpringLogLevel.warning &&
            record.message.contains('replica')) {
          logged.add(record.message);
        }
      });
      try {
        await const ApplicationContextRunner()
            .withAutoConfiguration(springBootAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterRestclientAutoConfiguration,
            )
            .withAutoConfiguration(springBootStarterAiAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterAiMcpServerAutoConfiguration,
            )
            .withPropertyValues([
              'spring.ai.mcp.server.enabled=true',
              ...properties,
            ])
            .runAsync((context) async {
              expect(context.startupFailure, isNull);
              context.getBean<McpServer>();
            });
      } finally {
        stop();
      }
      return logged;
    }

    test('warns once, naming the platform, the -32602 of another replica '
        'and the secret', () async {
      final logged = await warnings([
        'spring.main.cloud-platform=kubernetes',
        'spring.ai.mcp.server.protocol=modern',
      ]);
      expect(logged, [
        allOf(
          contains('runs on kubernetes'),
          contains('-32602'),
          contains('SPRING_AI_MCP_SERVER_MODERN_REQUESTSTATESECRET'),
        ),
      ]);
    });

    test('says nothing with a secret, off a cloud platform, or where no '
        'state is sealed (sessions, stateless, stdio)', () async {
      const secret = 'a secret of the library, 32 bytes or more';
      for (final properties in [
        [
          'spring.main.cloud-platform=kubernetes',
          'spring.ai.mcp.server.protocol=modern',
          'spring.ai.mcp.server.modern.request-state-secret=$secret',
        ],
        [
          'spring.main.cloud-platform=none',
          'spring.ai.mcp.server.protocol=modern',
        ],
        [
          'spring.main.cloud-platform=kubernetes',
          'spring.ai.mcp.server.protocol=streamable',
        ],
        [
          'spring.main.cloud-platform=kubernetes',
          'spring.ai.mcp.server.protocol=stateless',
        ],
        [
          'spring.main.cloud-platform=kubernetes',
          'spring.ai.mcp.server.protocol=modern',
          'spring.ai.mcp.server.stdio=true',
        ],
      ]) {
        expect(await warnings(properties), isEmpty, reason: '$properties');
      }
    });
  });

  test('the transport names what it keeps in its isolate: the sessions, '
      'the listen streams, nothing without either', () {
    final server = McpServer(
      const McpImplementation(name: 'library', version: '1.0.0'),
    );
    String kept(McpHttpProtocol protocol, {bool subscriptions = true}) =>
        McpHttpServerTransport(
          server,
          protocol: protocol,
          subscriptions: subscriptions,
        ).isolateLocalState;
    expect(kept(McpHttpProtocol.streamable), 'MCP sessions');
    expect(kept(McpHttpProtocol.modern), 'MCP subscriptions/listen streams');
    expect(kept(McpHttpProtocol.modern, subscriptions: false), isEmpty);
    expect(kept(McpHttpProtocol.stateless), isEmpty);
  });
}
