import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    show EmbeddingModel, VectorStore, VectorStoreObservationConvention;
import 'package:spring_boot_starter_supabase/src/ai/vectorstore/supabase_vector_store.dart';
import 'package:spring_boot_starter_supabase/src/ai/vectorstore/supabase_vector_store_properties.dart';
import 'package:spring_boot_starter_supabase/src/config/supabase_properties.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/service_role_stores.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';

const _source =
    'package:spring_boot_starter_supabase'
    '#SupabaseVectorStoreAutoConfiguration';

const _enabled = 'spring.ai.vectorstore.supabase.enabled';

/// `supabaseVectorStore`, a [SupabaseVectorStore] on the table
/// `spring.ai.vectorstore.supabase.table` of the project and the
/// application's `EmbeddingModel`, called as the service role, when
/// `spring.ai.vectorstore.supabase.enabled` is `true`; its dimensions are
/// checked against the model's at the start. An application's own
/// `SupabaseVectorStore` replaces it. Without an embedding model, the
/// project or the service role key the start fails naming the property.
///
/// Spring AI (Java): `PgVectorStoreAutoConfiguration`, for the store of
/// this starter.
final supabaseVectorStoreAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<SupabaseVectorStore>(
    name: 'supabaseVectorStore',
    factoryMethodName: 'supabaseVectorStore',
    types: const [SupabaseVectorStore, VectorStore, InitializingBean],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.supabaseVectorStore', [
        ConditionalOnProperty(_enabled, havingValue: 'true'),
        ConditionalOnMissingBean(SupabaseVectorStore),
      ]),
    ],
    create: (r) {
      final store = r.dependency<SupabaseVectorStoreProperties>();
      final properties = r.dependency<SupabaseProperties>();
      final model =
          r.optionalDependency<EmbeddingModel>() ??
          (throw StateError(
            '$_enabled computes the vectors of the documents with the '
            "application's EmbeddingModel, and it has none: set "
            'spring.ai.model.embedding (openai, ollama, ...), or declare an '
            'EmbeddingModel bean',
          ));
      return SupabaseVectorStore(
        model,
        http: r.dependency<SupabaseHttp>(),
        credentials: serviceRoleStoreCredentials(
          properties,
          r.dependency<SupabaseCredentials>(),
          feature: _enabled,
          what: 'the documents of the vector store',
        ),
        table: store.table,
        schema: properties.db.schema,
        dimensions: store.dimensions,
        observationRegistry: r.optionalDependency<ObservationRegistry>(),
        observationConvention: r
            .optionalDependency<VectorStoreObservationConvention>(),
      );
    },
  ),
];
