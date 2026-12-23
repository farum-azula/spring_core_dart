// TelegramClient over HttpBotApiTransport and the `telegram` group's
// RestClient, in a context of the starter, against a recording
// HttpTransport: the bot's URL, JSON or multipart bodies, Telegram's
// refusals read from a 4xx, the token kept out of every error.
// Without a context: refusals as exceptions, waits repeated, messages
// spaced out.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

const _secret = '123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';
const _bot = 'https://api.telegram.org/bot$_secret';

const Map<String, Object?> _chat = {'id': 7, 'type': 'private'};

Map<String, Object?> _message(int id) => {
  'message_id': id,
  'date': 1764633600,
  'chat': _chat,
};

/// Answers each request with the next of [answers] (an exception is
/// thrown, a string is a web page) and keeps the requests.
final class _Recording implements HttpTransport {
  _Recording(this.answers);

  final List<(int, Object?)> answers;
  final requests = <HttpRequest>[];

  @override
  Future<HttpResponse> send(HttpRequest request) async {
    requests.add(request);
    final (status, body) = answers.removeAt(0);
    if (body is Exception) {
      throw body;
    }
    return HttpResponse(
      status,
      headers: HttpHeaders()
        ..contentType = switch (body) {
          List<int>() => 'application/octet-stream',
          String() => 'text/html',
          _ => 'application/json',
        },
      body: switch (body) {
        final List<int> bytes => bytes,
        final String page => utf8.encode(page),
        _ => utf8.encode(jsonEncode(body)),
      },
      request: request,
    );
  }

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) =>
      throw UnimplementedError();

  @override
  void close() {}
}

/// A transport answering each call with the next of [answers].
final class _Answers implements BotApiTransport {
  _Answers(this.answers);

  final List<Map<String, Object?>> answers;
  final calls = <String>[];

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) async {
    calls.add(method);
    return answers.removeAt(0);
  }

  @override
  Future<Uint8List> download(String filePath) async =>
      Uint8List.fromList([9, 8, 7]);
}

Future<String> _bodyOf(HttpRequest request) async => latin1.decode(
  request.body ?? await request.streamingBody!.toBytes(),
);

void main() {
  final logs = captureLogs();
  late _Recording http;

  // The starter's client in a context, its HTTP answering [answers].
  Future<void> withClient(
    List<(int, Object?)> answers,
    Future<void> Function(TelegramClient telegram) body, {
    List<String> properties = const [],
    List<TelegramErrorClassifier> classifiers = const [],
  }) async {
    http = _Recording(answers);
    var runner = const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withPropertyValues([
          'spring.telegram.bot.token=$_secret',
          'spring.telegram.bot.client.messages-per-second=1000',
          ...properties,
        ])
        .withBean<HttpTransport>(() => http);
    for (final classifier in classifiers) {
      runner = runner.withBean<TelegramErrorClassifier>(() => classifier);
    }
    await runner.runAsync((context) async {
      expect(context.startupFailure, isNull);
      await body(context.getBean<TelegramClient>());
    });
  }

  group('over HTTP, in a context', () {
    test('a call: POST <bot>/<method> with its JSON', () async {
      await withClient(
        [
          (200, {'ok': true, 'result': _message(5)}),
        ],
        (telegram) async {
          final sent = await telegram.sendMessage(chatId: 7, text: 'Saved');
          expect(sent.messageId, 5);
        },
      );
      final request = http.requests.single;
      expect(request.method, HttpMethod.post);
      expect(request.url.toString(), '$_bot/sendMessage');
      expect(request.headers.contentType, contains('application/json'));
      expect(jsonDecode(await _bodyOf(request)), {
        'chat_id': 7,
        'text': 'Saved',
      });
      expect(request.readTimeout, const Duration(seconds: 60));
    });

    test("the test environment's path, a read timeout of one's own", () async {
      await withClient(
        [
          (200, {'ok': true, 'result': true}),
        ],
        (telegram) => telegram.logOut(),
        properties: [
          'spring.telegram.bot.environment=test',
          'spring.telegram.bot.client.read-timeout=90s',
        ],
      );
      expect(http.requests.single.url.toString(), '$_bot/test/logOut');
      expect(http.requests.single.readTimeout, const Duration(seconds: 90));
    });

    test(
      'a file uploaded: multipart, the part named after the parameter',
      () async {
        await withClient(
          [
            (200, {'ok': true, 'result': _message(6)}),
          ],
          (telegram) => telegram.sendPhoto(
            chatId: 7,
            photo: InputFile.bytes(Uint8List.fromList([1, 2, 3]), 'cover.png'),
            caption: 'Cover',
          ),
        );
        final request = http.requests.single;
        expect(request.url.toString(), '$_bot/sendPhoto');
        expect(request.headers.contentType, startsWith('multipart/form-data'));
        final body = await _bodyOf(request);
        expect(body, contains('name="photo"; filename="cover.png"'));
        expect(body, contains('name="chat_id"\r\n\r\n7'));
        expect(body, contains('name="caption"\r\n\r\nCover'));
      },
    );

    test('a file deeper: attach://, its part added', () async {
      await withClient(
        [
          (
            200,
            {
              'ok': true,
              'result': [_message(7), _message(8)],
            },
          ),
        ],
        (telegram) => telegram.sendMediaGroup(
          chatId: 7,
          media: [
            InputMediaPhoto(
              media: InputFile.bytes(Uint8List.fromList([1]), 'a.png'),
            ),
            const InputMediaPhoto(media: InputFile.id('known')),
          ],
        ),
      );
      final body = await _bodyOf(http.requests.single);
      expect(body, contains('name="file0"; filename="a.png"'));
      expect(
        body,
        contains(
          '[{"type":"photo","media":"attach://file0"},'
          '{"type":"photo","media":"known"}]',
        ),
      );
    });

    test('a file Telegram has or downloads: its id or URL, as JSON', () async {
      await withClient(
        [
          (200, {'ok': true, 'result': _message(9)}),
          (200, {'ok': true, 'result': _message(10)}),
        ],
        (telegram) async {
          await telegram.sendPhoto(chatId: 7, photo: const InputFile.id('F1'));
          await telegram.sendPhoto(
            chatId: 7,
            photo: InputFile.url(Uri.parse('https://example.com/a.png')),
          );
        },
      );
      expect(jsonDecode(await _bodyOf(http.requests[0])), {
        'chat_id': 7,
        'photo': 'F1',
      });
      expect(
        (jsonDecode(await _bodyOf(http.requests[1])) as Map)['photo'],
        'https://example.com/a.png',
      );
    });

    test("a 4xx is Telegram's refusal, read and classified", () async {
      await withClient(
        [
          (
            403,
            {
              'ok': false,
              'error_code': 403,
              'description': 'Forbidden: bot was blocked by the user',
            },
          ),
        ],
        (telegram) => expectLater(
          telegram.sendMessage(chatId: 7, text: 'x'),
          throwsA(isA<TelegramForbiddenException>()),
        ),
      );
    });

    test("the application's classifier beans come first", () async {
      await withClient(
        [
          (
            403,
            {'ok': false, 'error_code': 403, 'description': 'Forbidden'},
          ),
        ],
        (telegram) => expectLater(
          telegram.sendMessage(chatId: 7, text: 'x'),
          throwsA(isA<_BlockedException>()),
        ),
        classifiers: [_Blocked()],
      );
    });

    test(
      'a file downloaded: getFile, then <base>/file/bot<token>/<path>',
      () async {
        await withClient(
          [
            (
              200,
              {
                'ok': true,
                'result': {
                  'file_id': 'F',
                  'file_unique_id': 'U',
                  'file_path': 'photos/a.jpg',
                },
              },
            ),
            (200, [9, 8, 7]),
          ],
          (telegram) async => expect(await telegram.download('F'), [9, 8, 7]),
        );
        expect(
          http.requests.last.url.toString(),
          'https://api.telegram.org/file/bot$_secret/photos/a.jpg',
        );
      },
    );

    test('a method newer than the model', () async {
      await withClient(
        [
          (
            200,
            {
              'ok': true,
              'result': {'future': 1},
            },
          ),
        ],
        (telegram) async =>
            expect(await telegram.call('futureMethod', {'a': 1}), {
              'future': 1,
            }),
      );
      expect(http.requests.single.url.toString(), '$_bot/futureMethod');
    });

    test('a connection error names the bot, not its token', () async {
      Object? failure;
      await withClient(
        [
          (
            0,
            HttpTransportException(
              'connection refused',
              request: HttpRequest(
                method: HttpMethod.post,
                url: Uri.parse('$_bot/getMe'),
              ),
            ),
          ),
        ],
        (telegram) async {
          try {
            await telegram.getMe();
          } on Object catch (error) {
            failure = error;
          }
        },
      );
      expect(failure, isA<ResourceAccessException>());
      final error = failure! as ResourceAccessException;
      expect('$error', contains('bot***'));
      expect('$error ${error.cause}', isNot(contains('AAHdqTcv')));
      expect(error.isRetryable, isTrue);
    });

    test('a download over the size limit names the bot, not its '
        'token', () async {
      const file = {
        'file_id': 'F',
        'file_unique_id': 'U',
        'file_path': 'photos/a.jpg',
      };
      await withClient(
        [
          (200, {'ok': true, 'result': file}),
          (
            0,
            const DataBufferLimitException(
              'the response to GET https://api.telegram.org/file/bot$_secret'
              '/photos/a.jpg has more than 1000 bytes',
              limit: 1000,
            ),
          ),
        ],
        (telegram) => expectLater(
          telegram.download('F'),
          throwsA(
            isA<DataBufferLimitException>()
                .having((e) => e.limit, 'limit', 1000)
                .having(
                  (e) => e.message,
                  'message',
                  allOf(
                    contains('/file/bot***/photos/a.jpg'),
                    isNot(contains('AAHdqTcv')),
                  ),
                ),
          ),
        ),
      );
    });

    test("a gateway's page instead of an answer names the bot, not its "
        'token', () async {
      const page = '<html><body>502 Bad Gateway</body></html>';
      await withClient(
        [(502, page), (200, page), (200, <int>[])],
        (telegram) async {
          for (var i = 0; i < 3; i++) {
            await expectLater(
              telegram.getMe(),
              throwsA(
                isA<RestClientException>().having(
                  (e) => '$e',
                  'message',
                  allOf(contains('bot***/getMe'), isNot(contains('AAHdqTcv'))),
                ),
              ),
            );
          }
        },
      );
    });

    test('an error status of a file is a failure, not the file', () async {
      const file = {
        'file_id': 'F',
        'file_unique_id': 'U',
        'file_path': 'photos/a.jpg',
      };
      await withClient(
        [
          (200, {'ok': true, 'result': file}),
          (404, {'ok': false, 'error_code': 404, 'description': 'Not Found'}),
        ],
        (telegram) => expectLater(
          telegram.download('F'),
          throwsA(
            isA<TelegramApiException>()
                .having((e) => e.errorCode, 'errorCode', 404)
                .having((e) => '$e', 'text', isNot(contains('AAHdqTcv'))),
          ),
        ),
      );
    });

    test('the token never shows at info', () async {
      await withClient(
        [
          (200, {'ok': true, 'result': true}),
        ],
        (telegram) => telegram.logOut(),
      );
      expect(logs.messages.join('\n'), isNot(contains('AAHdqTcv')));
    });

    test(
      "stopping the application calls nothing: the client's close() is the "
      "Bot API's",
      () async {
        await withClient([], (telegram) async {});
        expect(http.requests, isEmpty);
      },
    );

    test(
      'without a token: no bot without routes; a bot with routes stops, '
      'naming the property',
      () async {
        final runner = const ApplicationContextRunner()
            .withAutoConfiguration(springBootAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterRestclientAutoConfiguration,
            )
            .withAutoConfiguration(springSecurityCoreAutoConfiguration)
            .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterTelegramPollingAutoConfiguration,
            )
            .withBean<HttpTransport>(() => _Recording([]));
        await runner.runAsync((context) async {
          expect(context.startupFailure, isNull);
          await context.getBean<TelegramBotRunner>().run(
            ApplicationArguments(const []),
          );
        });
        await runner
            .withBean<BotRouter>(
              () => BotRouter()..command('/ping', (_) => 'pong'),
            )
            .runAsync((context) async {
              expect(context.startupFailure, isNull);
              await expectLater(
                context.getBean<TelegramBotRunner>().run(
                  ApplicationArguments(const []),
                ),
                throwsA(
                  isA<StateError>().having(
                    (e) => e.message,
                    'message',
                    contains('spring.telegram.bot.token is not set'),
                  ),
                ),
              );
            });
      },
    );
  });

  group('the client', () {
    final waits = <Duration>[];

    TelegramClient client(List<Map<String, Object?>> answers) {
      waits.clear();
      return TelegramClient(
        _Answers(answers),
        wait: (duration) async => waits.add(duration),
        limiter: MessageSendLimiter(messagesPerSecond: 1000),
      );
    }

    Future<Object> refusal(Map<String, Object?> answer) async {
      try {
        await client([answer]).sendMessage(chatId: 7, text: 'x');
      } on Object catch (error) {
        return error;
      }
      fail('no exception');
    }

    test('403: the user blocked the bot', () async {
      final error = await refusal({
        'ok': false,
        'error_code': 403,
        'description': 'Forbidden: bot was blocked by the user',
      });
      expect(error, isA<TelegramForbiddenException>());
      expect(
        '$error',
        'TelegramApiException: sendMessage failed with 403: '
            'Forbidden: bot was blocked by the user',
      );
    });

    test(
      'a migrated chat, an edit that changes nothing, a message too old',
      () async {
        expect(
          await refusal({
            'ok': false,
            'error_code': 400,
            'description': 'Bad Request: group chat was upgraded',
            'parameters': {'migrate_to_chat_id': -1001},
          }),
          isA<TelegramChatMigratedException>().having(
            (e) => e.migrateToChatId,
            'migrateToChatId',
            -1001,
          ),
        );
        expect(
          await refusal({
            'ok': false,
            'error_code': 400,
            'description': 'Bad Request: message is not modified',
          }),
          isA<TelegramMessageNotModifiedException>(),
        );
        expect(
          await refusal({
            'ok': false,
            'error_code': 400,
            'description': "Bad Request: message can't be edited",
          }),
          isA<TelegramMessageTooOldException>(),
        );
      },
    );

    test('anything else: a plain TelegramApiException', () async {
      final error = await refusal({
        'ok': false,
        'error_code': 400,
        'description': 'Bad Request: chat not found',
      });
      expect(error.runtimeType, TelegramApiException);
    });

    Map<String, Object?> wait(int seconds) => {
      'ok': false,
      'error_code': 429,
      'description': 'Too Many Requests: retry after $seconds',
      'parameters': {'retry_after': seconds},
    };

    test('too many requests: waited out and repeated', () async {
      final telegram = client([
        wait(2),
        {'ok': true, 'result': _message(11)},
      ]);
      final sent = await telegram.sendMessage(chatId: 7, text: 'x');
      expect(sent.messageId, 11);
      expect(waits, [const Duration(seconds: 2)]);
    });

    test('too many requests: given up after maxRetries', () async {
      final telegram = client([for (var i = 0; i < 4; i++) wait(1)]);
      await expectLater(
        telegram.sendMessage(chatId: 7, text: 'x'),
        throwsA(isA<TelegramRetryAfterException>()),
      );
      expect(waits, hasLength(3));
    });

    test('the token is shown as the bot id only', () {
      expect('${BotToken(_secret)}', 'BotToken(123456:***)');
      expect(BotToken(_secret).botId, 123456);
      expect(
        () => BotToken('not a token'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            isNot(contains('not a token')),
          ),
        ),
      );
    });

    test('the send limiter spaces out messages, lets other calls go', () async {
      var now = DateTime.utc(2026, 12, 3);
      final slept = <Duration>[];
      final limiter = MessageSendLimiter(
        messagesPerSecond: 10,
        now: () => now,
        wait: (duration) async => slept.add(duration),
      );
      await limiter.acquire('sendMessage');
      await limiter.acquire('sendPhoto');
      await limiter.acquire('copyMessage');
      await limiter.acquire('getMe');
      expect(slept, [
        const Duration(milliseconds: 100),
        const Duration(milliseconds: 200),
      ]);
      now = now.add(const Duration(seconds: 1));
      slept.clear();
      await limiter.acquire('sendMessage');
      expect(slept, isEmpty);
    });
  });
}

final class _BlockedException extends TelegramApiException {
  _BlockedException(TelegramApiError error)
    : super(
        method: error.method,
        errorCode: error.errorCode,
        description: error.description,
      );
}

final class _Blocked implements TelegramErrorClassifier {
  @override
  TelegramApiException? classify(TelegramApiError error) =>
      error.errorCode == 403 ? _BlockedException(error) : null;
}
