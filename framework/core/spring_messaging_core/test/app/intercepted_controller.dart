import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'journal.dart';

/// The handlers `InterceptorsTest` watches the interceptors around.
@SendTo()
@Controller()
class InterceptedController(final Journal _journal) {
  @MessageMapping('intercepted/add')
  String add(String text) {
    _journal.entries.add('handler');
    return 'added $text';
  }

  @MessageMapping('intercepted/fail')
  String fail() => throw StateError('closed');
}
