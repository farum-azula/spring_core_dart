import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/vectorstore_response_logging/vectorstore_response_logging.spring.dart';

/// The module that logs the documents the vector store searches found, scanned
/// in this folder: in the build only when
/// `spring.ai.vectorstore.observations.log-query-response` is `true`.
@ComponentScan()
final BeanModule vectorStoreResponseLoggingBeans =
    $vectorStoreResponseLoggingBeans;
