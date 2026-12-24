import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Fails and handles nothing itself: the advice beans answer.
@SendTo()
@Controller()
class AdvisedController() {
  @MessageMapping('advised/unsupported')
  String unsupported() => throw UnsupportedError('no drafts');
}
