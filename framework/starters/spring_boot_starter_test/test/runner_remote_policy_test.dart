// The `resourceLocations` bean of a runner's context follows the context's
// spring.remote.* properties: those an initializer sets too, and a malformed
// one is a failure of the start, given to the body.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final class _AllowInsecure implements ApplicationContextInitializer {
  const _AllowInsecure();

  @override
  void initialize(ConfigurableApplicationContext context) {
    context.environment.propertySources.addFirst(
      const MapPropertySource('remote', {
        'spring.remote.allow-insecure': 'true',
      }),
    );
  }
}

void main() {
  test('a property an initializer sets reaches the bean', () {
    const ApplicationContextRunner()
        .withInitializer(const _AllowInsecure())
        .run((context) {
          final policy = context.getBean<ResourceLocations>().policy;
          expect(policy.allowInsecure, isTrue);
        });
  });

  for (final property in [
    'spring.remote.allow-insecure=maybe',
    'spring.remote.max-size=huge',
  ]) {
    final runner = const ApplicationContextRunner().withPropertyValues([
      property,
    ]);

    test('$property: run gives the body a context that failed to start', () {
      runner.run((context) => expect(context, hasFailed()));
    });

    test('$property: runAsync gives the body a context that failed to '
        'start', () async {
      await runner.runAsync((context) => expect(context, hasFailed()));
    });
  }
}
