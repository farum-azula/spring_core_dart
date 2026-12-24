import 'package:spring_core_dart/spring_core_dart.dart';

/// How soon a note is due; its [mark] stands for it in JSON.
enum Priority(final String mark) {
  urgent('now'),
  later('someday');

  /// The priority in JSON.
  @JsonValue()
  String get json => mark;
}
