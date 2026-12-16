import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_ai_session.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_embedding_model.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_embedding_properties.dart';

/// The Supabase Edge Runtime's embedding bean, when
/// `spring.ai.model.embedding` is `supabase`: gte-small, run by
/// `Supabase.ai` in the function itself, with no key and no request
/// outside it.
///
/// The bean runs only on Supabase (`@RequiresCloudPlatform`): the build of
/// a function for another platform stops, and an application started on
/// another platform fails, both naming `spring.ai.model.embedding`; where
/// there is no `Supabase.ai` (the Dart VM, `supabase` set by hand), the
/// start fails at the bean, saying how to run it.
///
/// Spring AI (Java): no counterpart.
@Configuration()
@ConditionalOnProperty('spring.ai.model.embedding', havingValue: 'supabase')
class SupabaseEmbeddingConfiguration {
  /// The embedding model of `spring.ai.supabase.embedding.*`, on the
  /// application's [session] if it has one (the Edge Runtime's
  /// otherwise), its calls observed in [observationRegistry]; the
  /// application's own `SupabaseEmbeddingModel` bean replaces it.
  @Bean()
  @RequiresCloudPlatform(CloudPlatform.supabase)
  @ConditionalOnMissingBean()
  SupabaseEmbeddingModel supabaseEmbeddingModel(
    SupabaseEmbeddingProperties properties,
    SupabaseAiSession? session,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  ) => SupabaseEmbeddingModel(
    defaultOptions: properties.toOptions(),
    session: session,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );
}
