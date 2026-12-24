import 'package:spring_messaging_core/spring_messaging_core.dart';

/// An advice of every handler: it keeps what it took.
@ControllerAdvice()
class PlainErrors() {
  final List<String> taken = [];

  @MessageExceptionHandler()
  void unsupported(UnsupportedError error) => taken.add('${error.message}');
}
