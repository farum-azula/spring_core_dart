import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'limited.dart';

/// The start-up half of a rate limit: a `@Limited()` that lets no
/// message through is a problem of its handler.
final class const LimitInterceptor() implements MessageHandlerInterceptor {
  @override
  MessageInterception? bind(MessageEndpoint endpoint, List<String> problems) {
    final limited = endpoint.annotations.whereType<Limited>().firstOrNull;
    if (limited != null && limited.perMinute < 1) {
      problems.add('@Limited(${limited.perMinute}) lets no message through');
    }
    return null;
  }
}
