// The stdio transport of the MCP client against a server process that
// misbehaves: bytes that are not UTF-8 on stdout and stderr, a log message
// whose fields have the wrong types, a broken stdin, a process that ends,
// a line over the size limit; none of it fails the application, and the
// requests of a process that is gone, or of a closed transport, fail at
// once, and one that times out is forgotten. A server that never reads
// its stdin cannot hold close up: it is ended. The environment a server
// process gets: a few variables of the application's, and its own.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_process.dart';
import 'package:test/test.dart';

const _info = McpImplementation(name: 'shop', version: '1.0.0');

/// A server process of the test: what the client writes on its stdin, and
/// what the test writes on its stdout and stderr.
final class _Server {
  _Server() {
    toServer.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          final message = jsonDecode(line) as Map<String, Object?>;
          requests.add(message);
          onRequest?.call(message);
        });
  }

  final toServer = StreamController<List<int>>();
  final stdout = StreamController<List<int>>();
  final stderr = StreamController<List<int>>();
  final requests = <Map<String, Object?>>[];
  void Function(Map<String, Object?> request)? onRequest;
  bool killed = false;

  McpProcess process({StreamSink<List<int>>? stdin}) => (
    stdin: stdin ?? toServer.sink,
    stdout: stdout.stream,
    stderr: stderr.stream,
    kill: () => killed = true,
  );

  void send(Map<String, Object?> message) =>
      stdout.add(utf8.encode('${jsonEncode(message)}\n'));

  void answerInitialize(Map<String, Object?> request) => send({
    'jsonrpc': '2.0',
    'id': request['id'],
    'result': {
      'protocolVersion': '2025-06-18',
      'capabilities': <String, Object?>{},
      'serverInfo': {'name': 'books', 'version': '1.0.0'},
    },
  });
}

/// A stdin whose pipe breaks: its `done` fails, and it refuses to be
/// written to from then on, as a process's stdin does.
final class _BreakingStdin implements StreamSink<List<int>> {
  final _done = Completer<void>();

  void breakPipe() =>
      _done.completeError(const SocketException('Broken pipe (errno 32)'));

  @override
  void add(List<int> data) {
    if (_done.isCompleted) {
      throw StateError('StreamSink is closed');
    }
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain();

  @override
  Future<void> close() => _done.future;

  @override
  Future<void> get done => _done.future;
}

/// The stdin of a server that never reads it: what is written stays
/// queued, and closing it waits for that without end.
final class _UnreadStdin implements StreamSink<List<int>> {
  final _never = Completer<void>();

  @override
  void add(List<int> data) {}

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) => _never.future;

  @override
  Future<void> close() => _never.future;

  @override
  Future<void> get done => _never.future;
}

void main() {
  group('close ends a server that never reads its stdin', () {
    test('at once, without waiting for its stdin', () async {
      final server = _Server();
      final transport = McpStdioClientTransport(
        'books-server',
        start: (command, arguments, environment) async =>
            server.process(stdin: _UnreadStdin()),
      );
      await transport.start((_) {});
      final watch = Stopwatch()..start();
      await transport.close().timeout(const Duration(seconds: 3));
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      expect(server.killed, isTrue);
    });

    test(
      'a real process, more queued on its stdin than a pipe holds',
      () async {
        late final Process process;
        final transport = McpStdioClientTransport(
          'sleep',
          arguments: const ['30'],
          start: (command, arguments, environment) async {
            process = await Process.start(
              command,
              arguments,
              environment: environment,
              includeParentEnvironment: false,
            );
            return (
              stdin: process.stdin,
              stdout: process.stdout,
              stderr: process.stderr,
              kill: process.kill,
            );
          },
        );
        await transport.start((_) {});
        final shelf = 'x' * 100000;
        for (var i = 0; i < 5; i++) {
          await transport.send(
            McpJsonRpcNotification('notifications/shelved', {'books': shelf}),
          );
        }
        final watch = Stopwatch()..start();
        await transport.close().timeout(const Duration(seconds: 3));
        expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
        await process.exitCode.timeout(const Duration(seconds: 3));
      },
      skip: Platform.isWindows ? 'sleep is a POSIX command' : false,
    );
  });

  group('a server that misbehaves does not fail the application', () {
    test('bytes that are not UTF-8 on stdout: replaced, the line goes to '
        'onStderr, and the server is still read', () async {
      final server = _Server();
      final stderr = <String>[];
      server.onRequest = (request) {
        if (request['method'] == 'initialize') {
          server
            ..stdout.add([0xff, 0xfe, 0xfd, 0x0a])
            ..answerInitialize(request);
        }
      };
      final client = McpClient(
        'books',
        McpStdioClientTransport(
          'books-server',
          onStderr: stderr.add,
          start: (command, arguments, environment) async => server.process(),
        ),
        clientInfo: _info,
        requestTimeout: const Duration(seconds: 2),
      );
      await client.initialize();
      expect(client.serverInfo!.name, 'books');
      expect(stderr, ['\u{FFFD}\u{FFFD}\u{FFFD}']);
    });

    test('an answer that is not valid UTF-8 fails its request at once, where '
        'its bytes replaced read as the result', () async {
      final server = _Server();
      final stderr = <String>[];
      var answer = <int>[];
      server.onRequest = (request) {
        switch (request['method']) {
          case 'initialize':
            server.answerInitialize(request);
          case 'tools/list':
            answer = [
              ...utf8.encode(
                '{"jsonrpc":"2.0","id":${request['id']},"result":{"tools":'
                '[{"name":"caf',
              ),
              0xE9,
              ...utf8.encode('","inputSchema":{"type":"object"}}]}}'),
            ];
            server.stdout.add([...answer, 0x0A]);
        }
      };
      final client = McpClient(
        'books',
        McpStdioClientTransport(
          'books-server',
          onStderr: stderr.add,
          start: (command, arguments, environment) async => server.process(),
        ),
        clientInfo: _info,
        requestTimeout: const Duration(seconds: 30),
      );
      await client.initialize();
      final failure = await client
          .listTools()
          .timeout(const Duration(seconds: 5))
          .then<Object?>((_) => null, onError: (Object error) => error);
      expect(
        failure,
        isA<McpError>()
            .having((e) => e.code, 'code', McpError.parseError)
            .having(
              (e) => e.message,
              'message',
              allOf(
                contains('is not valid UTF-8 (${answer.length} bytes)'),
                isNot(contains('caf')),
              ),
            ),
      );
      expect(stderr, isEmpty);
    });

    test('bytes that are not UTF-8 on stderr: replaced', () async {
      final server = _Server();
      final stderr = <String>[];
      server.onRequest = (request) {
        if (request['method'] == 'initialize') {
          server.stderr.add([0x6f, 0x6b, 0xff, 0x0a]);
          server.answerInitialize(request);
        }
      };
      final client = McpClient(
        'books',
        McpStdioClientTransport(
          'books-server',
          onStderr: stderr.add,
          start: (command, arguments, environment) async => server.process(),
        ),
        clientInfo: _info,
        requestTimeout: const Duration(seconds: 2),
      );
      await client.initialize();
      await pumpEventQueue();
      expect(stderr, ['ok\u{FFFD}']);
    });

    test('a log message and a progress whose fields have the wrong types '
        'reach their consumers with what can be read', () async {
      final server = _Server();
      final logs = <McpLoggingMessage>[];
      final progress = <McpProgressNotification>[];
      server.onRequest = (request) {
        if (request['method'] == 'initialize') {
          server
            ..send({
              'jsonrpc': '2.0',
              'method': 'notifications/message',
              'params': {'level': 'info', 'logger': 5, 'data': 'shelved'},
            })
            ..send({
              'jsonrpc': '2.0',
              'method': 'notifications/progress',
              'params': {
                'progressToken': 'p',
                'progress': 'half',
                'total': true,
                'message': 7,
              },
            })
            ..answerInitialize(request);
        }
      };
      final client = McpClient(
        'books',
        McpStdioClientTransport(
          'books-server',
          start: (command, arguments, environment) async => server.process(),
        ),
        clientInfo: _info,
        requestTimeout: const Duration(seconds: 2),
        loggingConsumers: [logs.add],
        progressConsumers: [progress.add],
      );
      await client.initialize();
      await pumpEventQueue();
      expect(logs.single.logger, isNull);
      expect(logs.single.data, 'shelved');
      expect(progress.single.progress, 0);
      expect(progress.single.total, isNull);
      expect(progress.single.message, isNull);
    });

    test('a broken stdin: the request waiting fails at once, and so does '
        'every later one', () async {
      final server = _Server();
      final stdin = _BreakingStdin();
      final transport = McpStdioClientTransport(
        'books-server',
        start: (command, arguments, environment) async =>
            server.process(stdin: stdin),
      );
      await transport.start((_) {});
      final waiting = transport.request(const McpJsonRpcRequest(1, 'ping'));
      stdin.breakPipe();
      await expectLater(
        waiting.timeout(const Duration(seconds: 1)),
        throwsA(isA<McpError>()),
      );
      expect(server.killed, isTrue);
      await expectLater(
        transport
            .request(const McpJsonRpcRequest(2, 'ping'))
            .timeout(const Duration(seconds: 1)),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('ended'),
          ),
        ),
      );
      await expectLater(
        transport.send(const McpJsonRpcNotification('notifications/x')),
        throwsA(isA<McpError>()),
      );
      await transport.close();
    });

    test('a process that ends: the requests after it fail at once, not '
        'after the request timeout', () async {
      final server = _Server();
      final client = McpClient(
        'books',
        McpStdioClientTransport(
          'books-server',
          start: (command, arguments, environment) async => server.process(),
        ),
        clientInfo: _info,
      );
      server.onRequest = (request) {
        if (request['method'] == 'initialize') {
          server.answerInitialize(request);
        }
      };
      await client.initialize();
      await server.stdout.close();
      await pumpEventQueue();
      final watch = Stopwatch()..start();
      await expectLater(
        client.listTools().timeout(const Duration(seconds: 2)),
        throwsA(isA<McpError>()),
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('a request that times out is forgotten: its late answer goes to '
        'the handler of messages', () async {
      final server = _Server();
      final received = <McpJsonRpcMessage>[];
      final transport = McpStdioClientTransport(
        'books-server',
        start: (command, arguments, environment) async => server.process(),
      );
      await transport.start(received.add);
      await expectLater(
        transport.request(
          const McpJsonRpcRequest(1, 'ping'),
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(isA<TimeoutException>()),
      );
      server.send({'jsonrpc': '2.0', 'id': 1, 'result': <String, Object?>{}});
      await pumpEventQueue();
      expect(received, [
        isA<McpJsonRpcResponse>().having((r) => r.id, 'id', 1),
      ]);
      await transport.close();
    });

    test('close fails the requests waiting, and every later one', () async {
      final server = _Server();
      final transport = McpStdioClientTransport(
        'books-server',
        start: (command, arguments, environment) async => server.process(),
      );
      await transport.start((_) {});
      final closed = throwsA(
        isA<McpError>().having((e) => e.message, 'message', contains('closed')),
      );
      final waiting = expectLater(
        transport
            .request(const McpJsonRpcRequest(1, 'ping'))
            .timeout(const Duration(seconds: 1)),
        closed,
      );
      await transport.close();
      await waiting;
      expect(server.killed, isTrue);
      await expectLater(
        transport
            .request(const McpJsonRpcRequest(2, 'ping'))
            .timeout(const Duration(seconds: 1)),
        closed,
      );
    });

    test(
      'a line over max-message-size is skipped; the next one is read',
      () async {
        final server = _Server();
        server.onRequest = (request) {
          if (request['method'] == 'initialize') {
            server
              ..stdout.add(utf8.encode('${'x' * 300}\n'))
              ..answerInitialize(request);
          }
        };
        final stderr = <String>[];
        final client = McpClient(
          'books',
          McpStdioClientTransport(
            'books-server',
            maxMessageSize: 256,
            onStderr: stderr.add,
            start: (command, arguments, environment) async => server.process(),
          ),
          clientInfo: _info,
          requestTimeout: const Duration(seconds: 2),
        );
        await client.initialize();
        expect(client.serverInfo!.name, 'books');
        expect(stderr, isEmpty);
      },
    );
  });

  group('the environment of a server process', () {
    const parent = {
      'HOME': '/home/reader',
      'PATH': '/usr/bin:/bin',
      'TMPDIR': '/tmp',
      'OPENAI_API_KEY': 'sk-secret',
      'AWS_SECRET_ACCESS_KEY': 'aws-secret',
      'SHELL': '() { :; }; echo pwned',
    };

    test('a few variables of the application and its own; all with '
        'inherit-environment', () {
      expect(
        McpStdioClientTransport.environmentOf(
          {'BOOKS_DIR': '/srv/books', 'HOME': '/srv'},
          parent: parent,
        ),
        {
          'HOME': '/srv',
          'PATH': '/usr/bin:/bin',
          'TMPDIR': '/tmp',
          'BOOKS_DIR': '/srv/books',
        },
      );
      expect(
        McpStdioClientTransport.environmentOf(
          const {},
          parent: const {
            'PATH': r'C:\Windows',
            'PATHEXT': '.COM;.EXE;.CMD',
            'PROGRAMFILES': r'C:\Program Files',
            'COMSPEC': r'C:\Windows\system32\cmd.exe',
            'HOME': '/ignored',
            'GITHUB_TOKEN': 'ghp-secret',
          },
          windows: true,
        ),
        {
          'PATH': r'C:\Windows',
          'PATHEXT': '.COM;.EXE;.CMD',
          'PROGRAMFILES': r'C:\Program Files',
          'COMSPEC': r'C:\Windows\system32\cmd.exe',
        },
      );
      expect(
        McpStdioClientTransport.environmentOf(
          {'BOOKS_DIR': '/srv/books'},
          parent: parent,
          inherit: true,
        ),
        {...parent, 'BOOKS_DIR': '/srv/books'},
      );
    });

    test(
      'a real process gets nothing else of the application',
      () async {
        final lines = <String>[];
        final ended = Completer<void>();
        final transport = McpStdioClientTransport(
          'env',
          environment: const {'BOOKS_SHELF': 'dune'},
          onStderr: lines.add,
          start: (command, arguments, environment) async {
            final process = await startMcpProcess(
              command,
              arguments,
              environment,
            );
            return (
              stdin: process.stdin,
              stdout: process.stdout.transform(
                StreamTransformer<List<int>, List<int>>.fromHandlers(
                  handleDone: (sink) {
                    sink.close();
                    ended.complete();
                  },
                ),
              ),
              stderr: process.stderr,
              kill: process.kill,
            );
          },
        );
        await transport.start((_) {});
        await ended.future.timeout(const Duration(seconds: 10));
        await pumpEventQueue();
        final names = {
          for (final line in lines)
            if (line.indexOf('=') case final at when at > 0)
              line.substring(0, at),
        };
        expect(lines, contains('BOOKS_SHELF=dune'));
        final application = Platform.environment;
        for (final name in names) {
          if (application.containsKey(name)) {
            expect(
              McpStdioClientTransport.inheritedVariables,
              contains(name),
              reason: '$name of the application reached the server',
            );
          }
        }
        if (application['PATH'] case final path?) {
          expect(lines, contains('PATH=$path'));
        }
        await transport.close();
      },
      skip: Platform.isWindows ? 'env is a POSIX command' : false,
    );
  });
}
