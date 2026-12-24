import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('a message that already has the payload type of the parameter is '
      'given as it is', () {
    final argument = GenericMessageArgumentResolver().bind(
      const IntrospectedParameter(
        'message',
        type: GenericType<GenericMessage<String>>([ClassType<String>()]),
      ),
      [],
    );
    final message = GenericMessage('milk');
    expect(argument?.call(message), same(message));
  });
}
