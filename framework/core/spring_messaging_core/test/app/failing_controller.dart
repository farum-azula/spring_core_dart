import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Fails as `ExceptionHandlersTest` asks, and handles some of it itself.
@SendTo()
@Controller()
class FailingController() {
  @MessageMapping('failing/{failure}')
  String fail(@DestinationVariable() String failure) => switch (failure) {
    'format' => throw const FormatException('not a note'),
    'timeout' => throw TimeoutException('too slow'),
    'state' => throw StateError('closed'),
    'argument' => throw ArgumentError('no text'),
    'range' => throw RangeError('too long'),
    'index' => throw IndexError.withLength(3, 2),
    'unsupported' => throw UnsupportedError('no drafts'),
    'unimplemented' => throw UnimplementedError('no drafts yet'),
    _ => throw Exception(failure),
  };

  @MessageExceptionHandler()
  String malformed(FormatException exception) =>
      'malformed: ${exception.message}';

  @MessageExceptionHandler<StateError>()
  @MessageExceptionHandler<TimeoutException>()
  String unavailable() => 'unavailable';

  @MessageExceptionHandler()
  String invalid(
    @Payload() String text,
    ArgumentError error,
    @Header(MessageHeaders.destinationHeader) String destination,
  ) => 'invalid: ${error.message} in "$text" at $destination';

  @MessageExceptionHandler()
  String outOfRange(RangeError error) => 'out of range: ${error.message}';

  @MessageExceptionHandler()
  String later(String text, UnimplementedError error) =>
      'later: ${error.message} for "$text"';
}
