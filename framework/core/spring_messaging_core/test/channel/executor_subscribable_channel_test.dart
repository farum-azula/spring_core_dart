import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import 'journaling_channel_interceptor.dart';
import 'recording_subscriber.dart';

void main() {
  final logs = captureLogs();
  final milk = GenericMessage('milk');
  final failing = RecordingSubscriber((message) => throw StateError('closed'));
  final isClosed = isA<MessageDeliveryException>()
      .having(
        (exception) => exception.message,
        'message',
        'a recording subscriber failed to handle a message (String) of '
            'ExecutorSubscribableChannel[channel]: Bad state: closed',
      )
      .having(
        (exception) => exception.cause,
        'cause',
        isStateError,
      );

  group('in the call to send', () {
    late ExecutorSubscribableChannel channel;

    setUp(() => channel = ExecutorSubscribableChannel(name: 'notes'));

    test(
      'each subscriber gets the message, in the order they subscribed',
      () async {
        final taken = <String>[];
        channel
          ..subscribe(RecordingSubscriber((message) => taken.add('first')))
          ..subscribe(RecordingSubscriber((message) => taken.add('second')));
        final sent = await channel.send(milk);
        expect(sent, isTrue);
        expect(taken, ['first', 'second']);
      },
    );

    test(
      'a handler subscribes once, and gets nothing once unsubscribed',
      () async {
        final taken = <Object?>[];
        final subscriber = RecordingSubscriber(
          (message) => taken.add(message.payload),
        );
        expect(channel.subscribe(subscriber), isTrue);
        expect(channel.subscribe(subscriber), isFalse);
        expect(channel.hasSubscription(subscriber), isTrue);
        await channel.send(milk);
        expect(channel.unsubscribe(subscriber), isTrue);
        expect(channel.unsubscribe(subscriber), isFalse);
        await channel.send(milk);
        expect(taken, ['milk']);
      },
    );

    test("a subscriber's failure is the failure of the send", () async {
      channel.subscribe(
        RecordingSubscriber((message) => throw StateError('closed')),
      );
      await expectLater(
        channel.send(milk),
        throwsA(
          isA<MessageDeliveryException>()
              .having(
                (exception) => exception.cause,
                'cause',
                isStateError,
              )
              .having(
                (exception) => exception.failedMessage,
                'failedMessage',
                same(milk),
              ),
        ),
      );
    });

    test('a messaging exception of a subscriber is thrown as it is', () async {
      final failure = MessageHandlingException('No header');
      channel.subscribe(RecordingSubscriber((message) => throw failure));
      await expectLater(channel.send(milk), throwsA(same(failure)));
    });

    test('the channel names itself after its bean', () {
      expect('$channel', 'ExecutorSubscribableChannel[notes]');
    });
  });

  group('in an executor', () {
    late SimpleAsyncTaskExecutor executor;
    late ExecutorSubscribableChannel channel;
    late List<Object> executorErrors;

    setUp(() {
      executorErrors = [];
      executor = SimpleAsyncTaskExecutor(
        errorHandler: (error, stackTrace) => executorErrors.add(error),
      );
      channel = ExecutorSubscribableChannel(executor: executor)
        ..subscribe(failing);
    });

    test('send returns before the subscribers handle the message', () async {
      final taken = <Object?>[];
      final channel = ExecutorSubscribableChannel(executor: executor)
        ..subscribe(
          RecordingSubscriber((message) => taken.add(message.payload)),
        );
      final sent = await channel.send(milk);
      expect(sent, isTrue);
      expect(taken, isEmpty);
      await executor.whenIdle;
      expect(taken, ['milk']);
    });

    test(
      "a subscriber's failure goes to the error channel of the message",
      () async {
        final errors = ExecutorSubscribableChannel(name: 'errors');
        final failures = <GenericMessage<Object?>>[];
        errors.subscribe(RecordingSubscriber(failures.add));
        final request = milk.withHeaders({
          MessageHeaders.errorChannelHeader: errors,
        });
        await channel.send(request);
        await executor.whenIdle;
        final failure = failures.single as ErrorMessage;
        expect(failure.payload, isA<MessageDeliveryException>());
        expect(failure.originalMessage, same(request));
        expect(failure.stackTrace, isNotNull);
        expect(logs.records, isEmpty);
      },
    );

    test(
      'a failure its error channel fails on is logged, with its own error',
      () async {
        final errors = ExecutorSubscribableChannel(name: 'errors')
          ..subscribe(
            RecordingSubscriber((message) => throw StateError('full')),
          );
        await channel.send(
          milk.withHeaders({MessageHeaders.errorChannelHeader: errors}),
        );
        await executor.whenIdle;
        final record = logs.atLevel(SpringLogLevel.error).single;
        expect(
          record.message,
          'ExecutorSubscribableChannel[channel]: a recording subscriber '
          'failed, and ExecutorSubscribableChannel[errors] failed to take '
          'the error: MessageDeliveryException: a recording subscriber '
          'failed to handle a message (MessageDeliveryException) of '
          'ExecutorSubscribableChannel[errors]: Bad state: full',
        );
        expect(record.error, isClosed);
        expect(record.stackTrace, isNotNull);
      },
    );

    test('a failure its error channel does not take is logged', () async {
      final errors = ExecutorSubscribableChannel(
        name: 'errors',
        interceptors: [
          JournalingChannelInterceptor(
            'refusing',
            [],
            beforeSend: (message) => null,
          ),
        ],
      );
      await channel.send(
        milk.withHeaders({MessageHeaders.errorChannelHeader: errors}),
      );
      await executor.whenIdle;
      final record = logs.atLevel(SpringLogLevel.error).single;
      expect(
        record.message,
        'ExecutorSubscribableChannel[channel]: a recording subscriber '
        'failed, and ExecutorSubscribableChannel[errors] did not take the '
        'error',
      );
      expect(record.error, isClosed);
    });

    test('without an error channel, the failure is logged', () async {
      await channel.send(milk);
      await executor.whenIdle;
      final record = logs.atLevel(SpringLogLevel.error).single;
      expect(
        record.message,
        'ExecutorSubscribableChannel[channel]: a recording subscriber failed',
      );
      expect(record.error, isClosed);
      expect(executorErrors, isEmpty);
    });

    test('no executor has to catch the failure of its task', () async {
      final inPlace = ExecutorSubscribableChannel(
        executor: const SyncTaskExecutor(),
      )..subscribe(failing);
      final sent = await inPlace.send(milk);
      expect(sent, isTrue);
      await pumpEventQueue();
      expect(logs.atLevel(SpringLogLevel.error).single.error, isClosed);
    });
  });

  group('as a stream of messages', () {
    late ExecutorSubscribableChannel channel;

    setUp(() => channel = ExecutorSubscribableChannel());

    test('each listener gets every message sent while it listens', () async {
      final first = <Object?>[];
      final second = <Object?>[];
      final firstListener = channel.messages.listen(
        (message) => first.add(message.payload),
      );
      await channel.send(milk);
      final secondListener = channel.messages.listen(
        (message) => second.add(message.payload),
      );
      await channel.send(GenericMessage('bread'));
      await pumpEventQueue();
      expect(first, ['milk', 'bread']);
      expect(second, ['bread']);
      await firstListener.cancel();
      await secondListener.cancel();
      expect(channel.subscribers, isEmpty);
    });

    test('the messages of a paused listener wait for it', () async {
      final taken = <Object?>[];
      final listener = channel.messages.listen(
        (message) => taken.add(message.payload),
      )..pause();
      await channel.send(milk);
      await pumpEventQueue();
      expect(taken, isEmpty);
      listener.resume();
      await pumpEventQueue();
      expect(taken, ['milk']);
      await listener.cancel();
    });
  });
}
