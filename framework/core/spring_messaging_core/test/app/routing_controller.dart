import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// The routes `RoutingTest` asks about; each handler answers with what it
/// took.
@SendTo()
@Controller()
class RoutingController() {
  @MessageMapping('routing/notes/{id}')
  String note(@DestinationVariable() int id) => 'note $id';

  @MessageMapping('routing/notes/pinned')
  String pinnedNotes() => 'pinned notes';

  @MessageMapping('routing/notes/{id}/tags/{tag:[a-z]+}')
  String tag(
    @DestinationVariable() int id,
    @DestinationVariable() String tag,
  ) => 'tag $tag of note $id';

  @MessageMapping('routing/files/*')
  String file(@Header(MessageHeaders.destinationHeader) String destination) =>
      'file ${destination.substring('routing/files/'.length)}';

  @MessageMapping('routing/drafts/*')
  String draftsBelow() => 'drafts below';

  @MessageMapping('routing/drafts/{name}')
  String draftNamed(@DestinationVariable() String name) => 'draft $name';

  @MessageMapping(r'routing/drafts/{number:\d+}')
  String draftNumbered(@DestinationVariable() int number) =>
      'draft number $number';
}
