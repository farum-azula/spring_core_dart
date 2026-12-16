import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    show SessionRepository;
import 'package:spring_boot_starter_supabase/src/ai/session/supabase_session_repository.dart';
import 'package:spring_boot_starter_supabase/src/config/supabase_properties.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/service_role_stores.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';

const _source =
    'package:spring_boot_starter_supabase'
    '#SupabaseSessionRepositoryAutoConfiguration';

/// `supabaseSessionRepository`, a [SupabaseSessionRepository] on the
/// project's tables, called as the service role, when
/// `spring.ai.session.repository.supabase.enabled` is `true`; the
/// `SessionService` of the AI starter's sessions module is built on it. An
/// application's own `SessionRepository` replaces it. Without the project
/// or the service role key the start fails naming the property.
///
/// Spring AI (Java): `JdbcSessionRepositoryAutoConfiguration`, for the
/// repository of this starter.
final supabaseSessionRepositoryAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<SupabaseSessionRepository>(
    name: 'supabaseSessionRepository',
    factoryMethodName: 'supabaseSessionRepository',
    types: const [SupabaseSessionRepository, SessionRepository],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.supabaseSessionRepository', [
        ConditionalOnProperty(
          'spring.ai.session.repository.supabase.enabled',
          havingValue: 'true',
        ),
        ConditionalOnMissingBean(SessionRepository),
      ]),
    ],
    create: (r) {
      final properties = r.dependency<SupabaseProperties>();
      return SupabaseSessionRepository(
        http: r.dependency<SupabaseHttp>(),
        credentials: serviceRoleStoreCredentials(
          properties,
          r.dependency<SupabaseCredentials>(),
          feature: 'spring.ai.session.repository.supabase.enabled',
          what: 'the sessions of Spring AI',
        ),
        schema: properties.db.schema,
        maxRows: properties.db.maxRows,
      );
    },
  ),
];
