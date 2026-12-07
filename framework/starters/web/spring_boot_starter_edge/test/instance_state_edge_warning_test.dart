// What beans keep in the memory of an instance is named among what works
// differently in a function, a line for each bean; a bean that keeps
// nothing in its configuration (an empty text) is left out.
import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';
import 'package:test/test.dart';

final class _Kept implements IsolateLocalState {
  const _Kept(this.isolateLocalState);

  @override
  final String isolateLocalState;
}

void main() {
  test('a line for each bean that keeps something, none for one that keeps '
      'nothing', () {
    final context = AnnotationConfigApplicationContext(
      [
        BeanModule('app', [
          BeanDefinition<_Kept>(
            name: 'sessions',
            create: (_) => const _Kept('MCP sessions'),
          ),
          BeanDefinition<_Kept>(
            name: 'stateless',
            create: (_) => const _Kept(''),
          ),
        ]),
      ],
      environment: StandardEnvironment(systemEnvironment: const {}),
    )..refresh();
    addTearDown(context.close);
    expect(InstanceStateEdgeWarning(context.beanFactory).warnings(context), [
      allOf(
        startsWith("MCP sessions (bean 'sessions')"),
        contains('short-lived instance'),
      ),
    ]);
  });
}
