import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/src/storage/storage_resource.dart';
import 'package:spring_boot_starter_supabase/src/storage/storage_template.dart';

const _source =
    'package:spring_boot_starter_supabase'
    '#SupabaseStorageLocationsAutoConfiguration';

/// `supabaseStorageProtocolResolver` ([SupabaseStorageProtocolResolver]):
/// the `supabase-storage:` locations of the application's resource
/// loader, when `spring.supabase.storage.locations.enabled` is not
/// `false`. The `StorageTemplate` is looked up when a resource is read.
final supabaseStorageLocationsAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<SupabaseStorageProtocolResolver>(
    name: 'supabaseStorageProtocolResolver',
    source: _source,
    types: const [SupabaseStorageProtocolResolver, ProtocolResolver],
    conditions: const [
      ConditionGroup('$_source.supabaseStorageProtocolResolver', [
        ConditionalOnProperty(
          'spring.supabase.storage.locations.enabled',
          havingValue: 'true',
          matchIfMissing: true,
        ),
      ]),
    ],
    create: (r) {
      final key = r.dependency<ConfigurableEnvironment>().getProperty(
        SupabaseStorageProtocolResolver.serviceRoleKeyProperty,
      );
      return SupabaseStorageProtocolResolver(
        storage: r.lazyDependency<StorageTemplate>(),
        serviceRole: key != null && key.trim().isNotEmpty,
      );
    },
  ),
];
