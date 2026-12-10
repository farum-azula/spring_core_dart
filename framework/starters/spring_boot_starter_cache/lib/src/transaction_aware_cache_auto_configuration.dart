import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_cache/src/cache_post_processor.dart';
import 'package:spring_boot_starter_cache/src/transaction_aware_cache.dart';

const _source =
    'package:spring_boot_starter_cache#TransactionAwareCacheAutoConfiguration';

/// The bean of `spring.cache.transaction-aware`: the
/// [TransactionAwareCachePostProcessor] `transactionAwareCachePostProcessor`,
/// which the `CacheInterceptor` puts every cache through, so that inside a
/// transaction what the cache annotations put, evict or clear waits for
/// its commit.
///
/// In the build unless `application.yml` (or `application.properties`)
/// without a profile sets `spring.cache.transaction-aware: false`; at run
/// time when the property is not `false` and the application has a
/// [TransactionLifecycleRegistry] bean (the data starter's). Without one
/// the bean is left out: there is no transaction to wait for.
final transactionAwareCacheAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<TransactionAwareCachePostProcessor>(
    name: TransactionAwareCachePostProcessor.beanName,
    types: const [TransactionAwareCachePostProcessor, CachePostProcessor],
    source: _source,
    conditions: const [
      ConditionGroup(_source, [
        ConditionalOnProperty(
          'spring.cache.transaction-aware',
          havingValue: 'true',
          matchIfMissing: true,
        ),
      ]),
    ],
    create: (r) =>
        switch (r.optionalDependency<TransactionLifecycleRegistry>()) {
          final registry? => TransactionAwareCachePostProcessor(registry),
          null => null,
        },
  ),
];
