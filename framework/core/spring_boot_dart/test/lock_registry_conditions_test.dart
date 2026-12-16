// @ConditionalOnLockRegistry: how a starter offers its LockRegistry to the
// locks of @Scheduled. It matches with the locks on, when
// spring.task.scheduling.lock.registry names its registry, and steps back
// for a LockRegistry registered before it (the application's own).
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

final class _OwnRegistry implements LockRegistry {
  @override
  DistributedLock obtain(String key) => throw UnimplementedError();
}

BeanDefinition<LockRegistry> _registry(String name, String registry) =>
    BeanDefinition<LockRegistry>(
      name: name,
      types: const [LockRegistry, DefaultLockRegistry],
      conditions: [
        ConditionGroup(name, [ConditionalOnLockRegistry(registry)]),
      ],
      create: (_) => DefaultLockRegistry(),
    );

void main() {
  AnnotationConfigApplicationContext run(
    List<BeanDefinition<Object>> app,
    Map<String, Object?> properties,
  ) {
    final environment = StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(MapPropertySource('test', properties));
    final context = AnnotationConfigApplicationContext([
      BeanModule('app', app),
      BeanModule('starters', [
        _registry('jdbcLockRegistry', 'jdbc'),
        _registry('supabaseLockRegistry', 'supabase'),
        _registry('memoryLockRegistry', 'memory'),
      ]),
    ], environment: environment)..refresh();
    addTearDown(context.close);
    return context;
  }

  test('the registry the property names, with the locks on', () {
    for (final name in ['jdbc', 'supabase', 'memory', ' Memory ']) {
      final context = run([], {
        'spring.task.scheduling.lock.enabled': 'true',
        'spring.task.scheduling.lock.registry': name,
      });
      expect(context.getBeanNamesForType(LockRegistry), [
        '${name.trim().toLowerCase()}LockRegistry',
      ], reason: name);
    }
  });

  test('none without the locks, without the property, or for a name no '
      'starter offers', () {
    for (final properties in <Map<String, Object?>>[
      {'spring.task.scheduling.lock.registry': 'jdbc'},
      {
        'spring.task.scheduling.lock.enabled': 'false',
        'spring.task.scheduling.lock.registry': 'jdbc',
      },
      {'spring.task.scheduling.lock.enabled': 'true'},
      {
        'spring.task.scheduling.lock.enabled': 'true',
        'spring.task.scheduling.lock.registry': 'redis',
      },
    ]) {
      expect(
        run([], properties).getBeanNamesForType(LockRegistry),
        isEmpty,
        reason: '$properties',
      );
    }
  });

  test("the application's own LockRegistry wins over the property", () {
    final context = run(
      [
        BeanDefinition<_OwnRegistry>(
          name: 'ownLockRegistry',
          types: const [_OwnRegistry, LockRegistry],
          create: (_) => _OwnRegistry(),
        ),
      ],
      {
        'spring.task.scheduling.lock.enabled': 'true',
        'spring.task.scheduling.lock.registry': 'memory',
      },
    );
    expect(context.getBeanNamesForType(LockRegistry), ['ownLockRegistry']);
  });

  test('it says what it asks for', () {
    expect(
      '${const ConditionalOnLockRegistry('jdbc')}',
      '@ConditionalOnLockRegistry (jdbc)',
    );
  });
}
