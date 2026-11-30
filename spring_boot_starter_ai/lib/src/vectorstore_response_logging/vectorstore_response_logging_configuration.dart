import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store_observation.dart';

/// Logs the documents the vector store searches found, with
/// `spring.ai.vectorstore.observations.log-query-response: true`: never in
/// production. A warning says so at the start.
///
/// Spring AI (Java): the `vectorStoreQueryResponseObservationHandler` bean of
/// `VectorStoreObservationAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.vectorstore.observations.log-query-response',
  havingValue: 'true',
)
class VectorStoreResponseLoggingConfiguration {
  static const _log = SpringLog('spring.ai.vectorstore.observations');

  /// The handler; the application's own replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  VectorStoreQueryResponseObservationHandler
  vectorStoreQueryResponseObservationHandler() {
    _log.warning(
      'You have enabled logging out of the query response content with the '
      'risk of exposing sensitive or private information. Please, be careful!',
    );
    return const VectorStoreQueryResponseObservationHandler();
  }
}
