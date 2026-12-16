import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_supabase/src/config/supabase_properties.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/locks/supabase_lock_registry.dart';
import 'package:spring_boot_starter_supabase/src/service_role_stores.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';

const _source =
    'package:spring_boot_starter_supabase'
    '#SupabaseLockRegistryAutoConfiguration';

/// The registry of `spring.task.scheduling.lock.registry: supabase`
/// (`ConditionalOnLockRegistry`): `supabaseLockRegistry`, a
/// [SupabaseLockRegistry] on the table
/// `spring.supabase.lock-registry.table` of the project, called as the
/// service role. An application's own `LockRegistry` bean replaces it.
/// Without the project or the service role key the start fails naming
/// the property.
final supabaseLockRegistryAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<SupabaseLockRegistry>(
    name: 'supabaseLockRegistry',
    factoryMethodName: 'supabaseLockRegistry',
    types: const [SupabaseLockRegistry, LockRegistry],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.supabaseLockRegistry', [
        ConditionalOnLockRegistry('supabase'),
      ]),
    ],
    create: (r) {
      final properties = r.dependency<SupabaseProperties>();
      return SupabaseLockRegistry(
        http: r.dependency<SupabaseHttp>(),
        credentials: serviceRoleStoreCredentials(
          properties,
          r.dependency<SupabaseCredentials>(),
          feature: '${ConditionalOnLockRegistry.registryProperty}=supabase',
          what: 'the locks of the scheduled tasks',
        ),
        table: properties.lockRegistry.table,
        schema: properties.db.schema,
      );
    },
  ),
];
