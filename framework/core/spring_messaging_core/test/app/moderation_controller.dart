import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'journal.dart';
import 'journaled.dart';
import 'moderation.dart';

/// A controller a proxy cannot implement: it is proxied through
/// `Moderation` only, and the proxy advises `remove`. `hours` is a handler
/// of the class alone, which the proxy has no method for.
@SendTo()
@Controller()
final class ModerationController(final Journal _journal) implements Moderation {
  @override
  @MessageMapping('moderation/pending')
  String pending() => 'nothing pending';

  @override
  @Journaled()
  @MessageMapping('moderation/notes/{id}/remove')
  String remove(@DestinationVariable() int id) {
    _journal.entries.add('removed $id');
    return 'removed $id';
  }

  @MessageMapping('moderation/hours')
  String hours() => 'open until six';
}
