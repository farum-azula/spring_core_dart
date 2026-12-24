import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Fails in a directory of its own, whose advice answers.
@SendTo()
@Controller()
class DraftsController() {
  @MessageMapping('drafts/unsupported')
  String unsupported() => throw UnsupportedError('no drafts');
}
