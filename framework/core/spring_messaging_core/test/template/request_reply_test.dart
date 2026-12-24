import 'dart:async';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../channel/recording_subscriber.dart';

void main() {
  const patience = Duration(milliseconds: 40);
  final logs = captureLogs();
  late SimpleAsyncTaskExecutor executor;
  late ExecutorSubscribableChannel channel;
  late List<Object> executorErrors;

  setUp(() {
    executorErrors = [];
    executor = SimpleAsyncTaskExecutor(
      errorHandler: (error, stackTrace) => executorErrors.add(error),
    );
    channel = ExecutorSubscribableChannel(executor: executor, name: 'requests');
  });

  GenericMessagingTemplate templateWith({
    Duration? receiveTimeout = patience,
    bool throwExceptionOnLateReply = false,
  }) => GenericMessagingTemplate.forChannel(
    channel,
    receiveTimeout: receiveTimeout,
    throwExceptionOnLateReply: throwExceptionOnLateReply,
  );

  void replyAfter(Duration delay, List<Object?> replies) => channel.subscribe(
    RecordingSubscriber((request) async {
      final replyChannel = request.headers.replyChannel!;
      for (final reply in replies) {
        await Future<void>.delayed(delay);
        await replyChannel.send(GenericMessage(reply));
      }
      if (request.headers.expectsReplyStream) {
        await replyChannel.send(
          GenericMessage(null, const {
            MessageHeaders.endsReplyStreamHeader: true,
          }),
        );
      }
    }),
  );

  void failAfter(Duration delay) => channel.subscribe(
    RecordingSubscriber((request) async {
      await Future<void>.delayed(delay);
      throw StateError('closed');
    }),
  );

  const lateReply =
      'The reply from notes/find came after its request stopped waiting; it '
      'was dropped';

  group('a request for one reply', () {
    test('gets the reply a subscriber sends later', () async {
      replyAfter(Duration.zero, ['milk']);
      final reply = await templateWith().convertSendAndReceive<String>(
        'notes/find',
        null,
      );
      expect(reply, 'milk');
    });

    test(
      'gets null when none comes in time; the late one is dropped',
      () async {
        replyAfter(patience * 3, ['milk']);
        final reply = await templateWith().convertSendAndReceive<String>(
          'notes/find',
          null,
        );
        expect(reply, isNull);
        await executor.whenIdle;
        expect(executorErrors, isEmpty);
        expect(logs.atLevel(SpringLogLevel.warning).single.message, lateReply);
      },
    );

    test('takes one reply; a second one is dropped', () async {
      replyAfter(Duration.zero, ['milk', 'eggs']);
      final reply = await templateWith().convertSendAndReceive<String>(
        'notes/find',
        null,
      );
      expect(reply, 'milk');
      await executor.whenIdle;
      expect(
        logs.atLevel(SpringLogLevel.warning).single.message,
        'A second reply from notes/find came: its request takes one; it '
        'was dropped',
      );
    });

    test('leaves a failure that comes too late in the log', () async {
      failAfter(patience * 3);
      final reply = await templateWith().convertSendAndReceive<String>(
        'notes/find',
        null,
      );
      expect(reply, isNull);
      await executor.whenIdle;
      final record = logs.atLevel(SpringLogLevel.error).single;
      expect(
        record.message,
        'ExecutorSubscribableChannel[requests]: a recording subscriber '
        'failed, and the reply channel of a request to notes/find did not '
        'take the error',
      );
      expect(NestedExceptionUtils.rootCause(record.error!), isStateError);
    });

    test('fails the sender of a late reply when asked to', () async {
      Object? failureOfTheLateReply;
      channel.subscribe(
        RecordingSubscriber((request) async {
          await Future<void>.delayed(patience * 3);
          try {
            await request.headers.replyChannel!.send(GenericMessage('milk'));
          } on MessagingException catch (exception) {
            failureOfTheLateReply = exception;
          }
        }),
      );
      final reply = await templateWith(
        throwExceptionOnLateReply: true,
      ).convertSendAndReceive<String>('notes/find', null);
      expect(reply, isNull);
      await executor.whenIdle;
      expect(
        failureOfTheLateReply,
        isA<MessageDeliveryException>().having(
          (exception) => exception.message,
          'message',
          'The reply from notes/find came after its request stopped waiting',
        ),
      );
    });

    test('waits as long as it takes without a timeout', () async {
      replyAfter(patience * 3, ['milk']);
      final reply = await templateWith(
        receiveTimeout: null,
      ).convertSendAndReceive<String>('notes/find', null);
      expect(reply, 'milk');
    });

    test("fails with a subscriber's failure, which comes on its error "
        'channel', () async {
      channel.subscribe(
        RecordingSubscriber((request) => throw StateError('closed')),
      );
      await expectLater(
        templateWith().convertSendAndReceive<String>('notes/find', null),
        throwsA(
          isA<MessageDeliveryException>().having(
            (exception) => exception.cause,
            'cause',
            isStateError,
          ),
        ),
      );
      expect(executorErrors, isEmpty);
    });

    test('fails with an error sent to its error channel', () async {
      channel.subscribe(
        RecordingSubscriber(
          (request) => request.headers.errorChannel!.send(
            ErrorMessage(StateError('closed')),
          ),
        ),
      );
      await expectLater(
        templateWith().convertSendAndReceive<String>('notes/find', null),
        throwsA(
          isA<MessageDeliveryException>()
              .having(
                (exception) => exception.message,
                'message',
                'The request to notes/find failed',
              )
              .having(
                (exception) => exception.cause,
                'cause',
                isStateError,
              ),
        ),
      );
    });

    test('gets a messaging exception of a subscriber as it is', () async {
      final failure = MessageHandlingException('No header');
      channel.subscribe(RecordingSubscriber((request) => throw failure));
      await expectLater(
        templateWith().convertSendAndReceive<String>('notes/find', null),
        throwsA(same(failure)),
      );
    });

    test(
      'leaves its own channels in the reply, not the temporary one',
      () async {
        final ownReplies = ExecutorSubscribableChannel(name: 'own replies');
        channel.subscribe(
          RecordingSubscriber(
            (request) => request.headers.replyChannel!.send(request),
          ),
        );
        final reply = await templateWith().sendAndReceive(
          'notes/find',
          GenericMessage('milk', {
            MessageHeaders.replyChannelHeader: ownReplies,
          }),
        );
        expect(reply?.headers.replyChannel, same(ownReplies));
        expect(reply?.headers.errorChannel, isNull);
      },
    );

    test(
      'asks for one reply, whatever a forwarded request asked for',
      () async {
        channel.subscribe(
          RecordingSubscriber(
            (request) => request.headers.replyChannel!.send(
              GenericMessage(request.headers.expectsReplyStream),
            ),
          ),
        );
        final reply = await templateWith().sendAndReceive(
          'notes/find',
          GenericMessage(null, const {
            MessageHeaders.expectsReplyStreamHeader: true,
          }),
        );
        expect(reply?.payload, isFalse);
      },
    );
  });

  group('a request for a stream of replies', () {
    test('is sent when its stream is listened to', () async {
      final requests = <GenericMessage<Object?>>[];
      channel.subscribe(RecordingSubscriber(requests.add));
      final replies = templateWith().convertSendAndReceiveStream<String>(
        'notes/all',
        null,
      );
      await executor.whenIdle;
      expect(requests, isEmpty);
      final listener = replies.listen((reply) {});
      await pumpEventQueue();
      expect(requests.single.headers.expectsReplyStream, isTrue);
      await listener.cancel();
    });

    test('gets each reply as it comes, then the end', () async {
      replyAfter(Duration.zero, [
        'milk',
        null,
        'bread',
      ]);
      final replies = await templateWith()
          .convertSendAndReceiveStream<String>('notes/all', null)
          .toList();
      expect(replies, ['milk', 'bread']);
    });

    test('ends quietly when a reply is late', () async {
      replyAfter(patience * 3, ['milk']);
      final replies = await templateWith()
          .convertSendAndReceiveStream<String>('notes/all', null)
          .toList();
      expect(replies, isEmpty);
      await executor.whenIdle;
      expect(executorErrors, isEmpty);
    });

    test('fails the sender of a reply after the end when asked to', () async {
      Object? failureOfTheLateReply;
      channel.subscribe(
        RecordingSubscriber((request) async {
          final replyChannel = request.headers.replyChannel!;
          await replyChannel.send(
            GenericMessage(null, const {
              MessageHeaders.endsReplyStreamHeader: true,
            }),
          );
          try {
            await replyChannel.send(GenericMessage('milk'));
          } on MessagingException catch (exception) {
            failureOfTheLateReply = exception;
          }
        }),
      );
      final replies = await templateWith(throwExceptionOnLateReply: true)
          .convertSendAndReceiveStream<String>('notes/all', null)
          .toList();
      expect(replies, isEmpty);
      await executor.whenIdle;
      expect(
        failureOfTheLateReply,
        isA<MessageDeliveryException>().having(
          (exception) => exception.message,
          'message',
          'A reply from notes/all came after its stream ended',
        ),
      );
    });

    test('ends before a failure that comes after the end', () async {
      final direct = ExecutorSubscribableChannel()
        ..subscribe(
          RecordingSubscriber((request) async {
            await request.headers.replyChannel!.send(
              GenericMessage(null, const {
                MessageHeaders.endsReplyStreamHeader: true,
              }),
            );
            throw StateError('closed');
          }),
        );
      final replies = await GenericMessagingTemplate.forChannel(direct)
          .convertSendAndReceiveStream<String>('notes/all', null)
          .toList();
      expect(replies, isEmpty);
    });

    test('leaves a failure that comes after its end in the log', () async {
      failAfter(patience * 3);
      final replies = await templateWith()
          .convertSendAndReceiveStream<String>('notes/all', null)
          .toList();
      expect(replies, isEmpty);
      await executor.whenIdle;
      final record = logs.atLevel(SpringLogLevel.error).single;
      expect(
        record.message,
        'ExecutorSubscribableChannel[requests]: a recording subscriber '
        'failed, and the reply channel of a stream request to notes/all did '
        'not take the error',
      );
      expect(NestedExceptionUtils.rootCause(record.error!), isStateError);
    });

    test('fails with a request no converter writes', () async {
      final template = GenericMessagingTemplate.forChannel(
        channel,
        messageConverter: const StringMessageConverter(),
      );
      await expectLater(
        template.convertSendAndReceiveStream<String>('notes/all', 2),
        emitsInOrder([
          emitsError(isA<MessageConversionException>()),
          emitsDone,
        ]),
      );
    });

    test('fails with a reply that does not convert', () async {
      replyAfter(Duration.zero, ['milk']);
      await expectLater(
        templateWith().convertSendAndReceiveStream<int>('notes/all', null),
        emitsInOrder([
          emitsError(isA<MessageConversionException>()),
          emitsDone,
        ]),
      );
    });

    test("fails with a subscriber's failure", () async {
      channel.subscribe(
        RecordingSubscriber((request) => throw StateError('closed')),
      );
      await expectLater(
        templateWith().convertSendAndReceiveStream<String>('notes/all', null),
        emitsInOrder([
          emitsError(
            isA<MessageDeliveryException>().having(
              (exception) => exception.cause,
              'cause',
              isStateError,
            ),
          ),
          emitsDone,
        ]),
      );
    });
  });

  test('a value no converter writes fails the send', () async {
    final template = GenericMessagingTemplate.forChannel(
      channel,
      messageConverter: const StringMessageConverter(),
    );
    await expectLater(
      template.convertAndSend('notes/count', 2),
      throwsA(
        isA<MessageConversionException>().having(
          (exception) => exception.message,
          'message',
          'No message converter writes a payload of type int',
        ),
      ),
    );
  });

  test('a channel that takes no message fails the send', () async {
    final closed = ExecutorSubscribableChannel(
      name: 'closed',
      interceptors: [_Closed()],
    );
    await expectLater(
      GenericMessagingTemplate.forChannel(closed).convertAndSend('notes', 1),
      throwsA(
        isA<MessageDeliveryException>().having(
          (exception) => exception.message,
          'message',
          'ExecutorSubscribableChannel[closed] did not take the message to '
              'notes',
        ),
      ),
    );
  });
}

final class _Closed() with ChannelInterceptor {
  @override
  GenericMessage<Object?>? preSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
  ) => null;
}
