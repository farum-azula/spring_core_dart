import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Takes what the controllers of this directory leave.
@Order(0)
@ControllerAdvice.of(
  basePackages: ['asset:spring_messaging_core/test/app/drafts/'],
)
class DraftsAdvice() {
  @SendTo()
  @MessageExceptionHandler()
  String unsupported(UnsupportedError error) =>
      'this directory: ${error.message}';
}
