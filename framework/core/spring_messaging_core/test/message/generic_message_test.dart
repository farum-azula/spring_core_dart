import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('a message has its payload and the headers it was given, no more', () {
    final message = GenericMessage('milk', const {'author': 'Ann'});
    expect(message.payload, 'milk');
    expect(message.headers, {'author': 'Ann'});
    expect(GenericMessage('milk').headers, same(MessageHeaders.none));
    expect('$message', 'GenericMessage(milk, {author: Ann})');
  });

  test('withHeaders makes another message of the same payload', () {
    final message = GenericMessage('milk', const {'author': 'Ann'});
    final changed = message.withHeaders(const {'page': 2});
    expect(changed, isA<GenericMessage<String>>());
    expect(changed.payload, 'milk');
    expect(changed.headers, {'author': 'Ann', 'page': 2});
    expect(message.headers, {'author': 'Ann'});
  });

  test('an error message keeps what failed and where, with other headers', () {
    final original = GenericMessage('milk');
    final stackTrace = StackTrace.current;
    final message = ErrorMessage(
      StateError('closed'),
      originalMessage: original,
      stackTrace: stackTrace,
    );
    final changed = message.withHeaders(const {'page': 2});
    expect(changed.payload, same(message.payload));
    expect(changed.originalMessage, same(original));
    expect(changed.stackTrace, same(stackTrace));
    expect(changed.headers, {'page': 2});
    expect('$message', 'ErrorMessage(Bad state: closed, {})');
  });

  test('an exception names its kind, and keeps the message and the cause', () {
    final failedMessage = GenericMessage('milk');
    final cause = StateError('closed');
    final exception = MessageDeliveryException(
      'Not delivered',
      failedMessage: failedMessage,
      cause: cause,
    );
    expect(exception.failedMessage, same(failedMessage));
    expect(NestedExceptionUtils.rootCause(exception), same(cause));
    expect(
      [
        MessagingException('Failed'),
        exception,
        DestinationResolutionException('No channel'),
        MessageHandlingException('No header'),
        MessageConversionException('No int'),
      ].map((exception) => '$exception'),
      [
        'MessagingException: Failed',
        'MessageDeliveryException: Not delivered',
        'DestinationResolutionException: No channel',
        'MessageHandlingException: No header',
        'MessageConversionException: No int',
      ],
    );
  });
}
