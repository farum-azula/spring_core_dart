import 'package:spring_core_dart/spring_core_dart.dart';

import 'journal.dart';
import 'journaling_interceptor.dart';

/// Two interceptors around every handler, the outer one first.
@Configuration()
class InterceptorsConfiguration() {
  @Bean()
  @Order(1)
  JournalingInterceptor outerInterceptor(Journal journal) =>
      JournalingInterceptor(journal, 'outer');

  @Bean()
  @Order(2)
  JournalingInterceptor innerInterceptor(Journal journal) =>
      JournalingInterceptor(journal, 'inner');
}
