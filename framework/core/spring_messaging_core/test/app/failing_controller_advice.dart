import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'failing_controller.dart';

/// Takes what `FailingController` leaves, before `FailuresAdvice`.
@Order(1)
@ControllerAdvice.of(assignableTypes: [FailingController])
class FailingControllerAdvice() {
  @SendTo()
  @MessageExceptionHandler()
  String unsupported(UnsupportedError error) =>
      'this controller: ${error.message}';
}
