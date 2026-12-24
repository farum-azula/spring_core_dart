import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Takes what the controllers with a `@Scope()` leave. Declared after
/// `FailuresAdvice` and asked before it: the order decides.
@Order(0)
@ControllerAdvice.of(annotations: [Scope])
class ScopedControllersAdvice() {
  @SendTo()
  @MessageExceptionHandler()
  String unsupported(UnsupportedError error) =>
      'the scoped controllers: ${error.message}';
}
