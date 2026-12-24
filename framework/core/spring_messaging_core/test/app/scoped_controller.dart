import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// A controller made anew for every message.
@SendTo()
@Controller()
@Scope(ScopeType.prototype)
class ScopedController() {
  int _calls = 0;

  @MessageMapping('scoped/calls')
  int calls() => ++_calls;

  @MessageMapping('scoped/unsupported')
  int unsupported() => throw UnsupportedError('no drafts');
}
