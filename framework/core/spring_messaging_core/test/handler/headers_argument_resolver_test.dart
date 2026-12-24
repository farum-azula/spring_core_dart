import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('@Headers() on a parameter that takes no headers is a problem', () {
    final problems = <String>[];
    const HeadersArgumentResolver().bind(
      const IntrospectedParameter(
        'headers',
        type: ListType(ClassType<String>()),
        annotations: [Headers()],
      ),
      problems,
    );
    expect(
      problems.single,
      '@Headers() List<String> headers takes no MessageHeaders: declare it '
      'as MessageHeaders or Map<String, Object?>',
    );
  });
}
