import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import 'journaling_channel_interceptor.dart';
import 'recording_subscriber.dart';

void main() {
  final milk = GenericMessage('milk');
  late List<String> journal;
  late RecordingSubscriber subscriber;

  setUp(() {
    journal = [];
    subscriber = RecordingSubscriber(
      (message) => journal.add('subscriber ${message.payload}'),
    );
  });

  ExecutorSubscribableChannel channelWith(
    List<ChannelInterceptor> interceptors,
  ) =>
      ExecutorSubscribableChannel(interceptors: interceptors)
        ..subscribe(subscriber);

  test('a send runs through the interceptors: preSend and postSend in '
      'order, the completion the last first', () async {
    final channel = channelWith([
      JournalingChannelInterceptor('outer', journal),
      JournalingChannelInterceptor('inner', journal),
    ]);
    await channel.send(milk);
    expect(journal, [
      'outer preSend milk',
      'inner preSend milk',
      'outer beforeHandle milk',
      'inner beforeHandle milk',
      'subscriber milk',
      'inner afterMessageHandled milk, failed: false',
      'outer afterMessageHandled milk, failed: false',
      'outer postSend milk, sent: true',
      'inner postSend milk, sent: true',
      'inner afterSendCompletion milk, sent: true, failed: false',
      'outer afterSendCompletion milk, sent: true, failed: false',
    ]);
  });

  test('the message preSend returns is the one sent on', () async {
    final channel = channelWith([
      JournalingChannelInterceptor(
        'stamp',
        journal,
        beforeSend: (message) => GenericMessage('${message.payload}!'),
      ),
    ]);
    await channel.send(milk);
    expect(journal, contains('subscriber milk!'));
    expect(
      journal.last,
      endsWith('afterSendCompletion milk!, sent: true, failed: false'),
    );
  });

  test('a preSend that returns null stops the message there', () async {
    final channel = channelWith([
      JournalingChannelInterceptor('outer', journal),
      JournalingChannelInterceptor(
        'inner',
        journal,
        beforeSend: (message) => null,
      ),
    ]);
    final sent = await channel.send(milk);
    expect(sent, isFalse);
    expect(journal, [
      'outer preSend milk',
      'inner preSend milk',
      'outer afterSendCompletion milk, sent: false, failed: false',
    ]);
  });

  test('the message beforeHandle returns is the one its subscriber '
      'gets', () async {
    final channel = channelWith([_Shouting()]);
    await channel.send(milk);
    expect(journal, ['subscriber MILK']);
  });

  test('a beforeHandle that returns null skips its subscriber', () async {
    final channel = channelWith([
      JournalingChannelInterceptor(
        'guard',
        journal,
        beforeEachSubscriber: (message) => null,
      ),
    ]);
    final sent = await channel.send(milk);
    expect(sent, isTrue);
    expect(journal, isNot(contains('subscriber milk')));
    expect(journal, isNot(contains(startsWith('guard afterMessageHandled'))));
  });

  test('a failure is told to the completions, then thrown', () async {
    final channel =
        ExecutorSubscribableChannel(
          interceptors: [JournalingChannelInterceptor('audit', journal)],
        )..subscribe(
          RecordingSubscriber((message) => throw StateError('closed')),
        );
    await expectLater(
      channel.send(milk),
      throwsA(isA<MessageDeliveryException>()),
    );
    expect(journal, [
      'audit preSend milk',
      'audit beforeHandle milk',
      'audit afterMessageHandled milk, failed: true',
      'audit afterSendCompletion milk, sent: false, failed: true',
    ]);
  });

  test('the failure of an interceptor is the failure of the send', () async {
    final channel = channelWith([
      JournalingChannelInterceptor(
        'broken',
        journal,
        beforeSend: (message) => throw StateError('closed'),
      ),
    ]);
    await expectLater(
      channel.send(milk),
      throwsA(
        isA<MessageDeliveryException>()
            .having(
              (exception) => exception.message,
              'message',
              'ExecutorSubscribableChannel[channel] failed to send a '
                  'message (String): Bad state: closed',
            )
            .having(
              (exception) => exception.cause,
              'cause',
              isStateError,
            ),
      ),
    );
    expect(journal, ['broken preSend milk']);
  });

  test('a completion that fails is logged, and the send goes on', () async {
    final channel = channelWith([_FailingCompletions()]);
    final sent = await channel.send(milk);
    expect(sent, isTrue);
    expect(journal, ['subscriber milk']);
  });

  test('an interceptor added later is asked where it was put, around the '
      'send and around each subscriber', () async {
    final outer = JournalingChannelInterceptor('outer', journal);
    final inner = JournalingChannelInterceptor('inner', journal);
    final channel = channelWith([inner])..addInterceptor(outer, index: 0);
    expect(channel.interceptors, [outer, inner]);
    await channel.send(milk);
    expect(journal.take(4), [
      'outer preSend milk',
      'inner preSend milk',
      'outer beforeHandle milk',
      'inner beforeHandle milk',
    ]);
  });

  test('a removed interceptor is asked no more', () async {
    final outer = JournalingChannelInterceptor('outer', journal);
    final inner = JournalingChannelInterceptor('inner', journal);
    final channel = channelWith([outer, inner]);
    expect(channel.removeInterceptor(inner), isTrue);
    expect(channel.removeInterceptor(inner), isFalse);
    await channel.send(milk);
    expect(journal.first, 'outer preSend milk');
    expect(journal, isNot(contains(startsWith('inner'))));
  });
}

final class _FailingCompletions()
    with ChannelInterceptor, ExecutorChannelInterceptor {
  @override
  void afterSendCompletion(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
    Object? error,
  ) => throw StateError('no completion');

  @override
  void afterMessageHandled(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
    Object? error,
  ) => throw StateError('no completion');
}

final class _Shouting() with ChannelInterceptor, ExecutorChannelInterceptor {
  @override
  GenericMessage<Object?> beforeHandle(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
  ) => GenericMessage('${message.payload}'.toUpperCase());
}
