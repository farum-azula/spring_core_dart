import 'package:spring_core_dart/spring_core_dart.dart';

/// What the handlers saw, in order; the tests read it.
@Component()
class Journal() {
  final List<String> entries = [];
}
