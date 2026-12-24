import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('the result of an element is of the endpoint of its stream', () {
    const endpoint = FunctionEndpoint(
      'list the notes',
      _noNotes,
      annotations: [SendTo()],
    );
    const stream = MessageReturnType(ClassType<Stream<String>>(), endpoint);
    final element = stream.withType(const ClassType<String>());
    expect(element.endpoint, same(endpoint));
    expect(element.annotation<SendTo>(), isNotNull);
    expect(element.annotation<MessageMapping>(), isNull);
    expect('$element', 'String of list the notes');
  });
}

Stream<String> _noNotes(GenericMessage<Object?> message) =>
    const Stream.empty();
