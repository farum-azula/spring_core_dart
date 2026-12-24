import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('the headers given are copied, and cannot be changed', () {
    final given = <String, Object?>{'author': 'Ann'};
    final headers = MessageHeaders(given);
    given['author'] = 'Bob';
    expect(headers['author'], 'Ann');
    expect(() => headers['author'] = 'Bob', throwsUnsupportedError);
  });

  test('headers that already are MessageHeaders are taken as they are', () {
    final headers = MessageHeaders(const {'author': 'Ann'});
    expect(MessageHeaders(headers), same(headers));
    expect(MessageHeaders(const {}), same(MessageHeaders.none));
  });

  test('each header the core reads has a getter', () {
    final channel = ExecutorSubscribableChannel();
    final headers = MessageHeaders({
      MessageHeaders.destinationHeader: 'notes/12',
      MessageHeaders.destinationVariablesHeader: const {'id': '12'},
      MessageHeaders.replyChannelHeader: channel,
      MessageHeaders.errorChannelHeader: channel,
      MessageHeaders.expectsReplyStreamHeader: true,
      MessageHeaders.endsReplyStreamHeader: true,
      MessageHeaders.contentTypeHeader: 'text/plain',
    });
    expect(headers.destination, 'notes/12');
    expect(headers.destinationVariables, {'id': '12'});
    expect(headers.replyChannel, same(channel));
    expect(headers.errorChannel, same(channel));
    expect(headers.expectsReplyStream, isTrue);
    expect(headers.endsReplyStream, isTrue);
    expect(headers.contentType, 'text/plain');
  });

  test('a header that is absent, or of another type, reads as none', () {
    final headers = MessageHeaders(const {
      MessageHeaders.destinationHeader: 12,
      MessageHeaders.destinationVariablesHeader: 'id',
      MessageHeaders.replyChannelHeader: 'replies',
      MessageHeaders.errorChannelHeader: 'errors',
      MessageHeaders.expectsReplyStreamHeader: 'true',
      MessageHeaders.endsReplyStreamHeader: 1,
      MessageHeaders.contentTypeHeader: ['text/plain'],
    });
    expect(MessageHeaders.none.destination, isNull);
    expect(headers.destination, isNull);
    expect(headers.destinationVariables, isEmpty);
    expect(headers.replyChannel, isNull);
    expect(headers.errorChannel, isNull);
    expect(headers.expectsReplyStream, isFalse);
    expect(headers.endsReplyStream, isFalse);
    expect(headers.contentType, isNull);
  });

  test('withHeaders adds, replaces, and takes away what is given as null', () {
    final headers = MessageHeaders(const {'author': 'Ann', 'page': 1});
    final changed = headers.withHeaders(const {
      'author': null,
      'page': 2,
      'tag': 'home',
    });
    expect(changed, {'page': 2, 'tag': 'home'});
    expect(headers, {'author': 'Ann', 'page': 1});
    expect(headers.withHeaders(const {}), same(headers));
  });
}
