import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Takes what every controller leaves, after the other advice beans.
@Order(2)
@ControllerAdvice()
class FailuresAdvice() {
  @SendTo()
  @MessageExceptionHandler()
  String unsupported(UnsupportedError error) =>
      'every controller: ${error.message}';

  @SendTo()
  @MessageExceptionHandler()
  String timedOut(TimeoutException exception) =>
      'every controller: ${exception.message}';
}
