// The beans of test/expressions_test.dart: a class checked by @ValidWhen
// (through the validator, a @Validated service and a @Valid request body),
// and expressions that name beans the starters register (a mapper's, a
// @Cacheable key's). A scan root of its own, implemented by the generator
// into test/spring_gen/expressions/app/expressions_app.spring.dart from
// `dart run build_runner build`.
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../../spring_gen/expressions/app/expressions_app.spring.dart';

@ComponentScan()
final BeanModule expressionsBeans = $expressionsBeans;

/// The checks made when a meeting is booked.
abstract final class OnBooking {}

@Component()
class Rooms {
  bool isOpen(String room) => room != 'closed';
}

@Introspected()
@ValidWhen(
  '#this.endsAt > #this.startsAt',
  field: 'endsAt',
  code: 'beforeStart',
  message: 'must end after it starts',
)
@ValidWhen(
  '@rooms.isOpen(#this.room)',
  field: 'room',
  code: 'roomClosed',
  message: 'the room is closed',
  groups: [OnBooking],
)
@ValidWhen("#this.title != ''", message: 'a meeting needs a title')
class Meeting {
  DateTime? startsAt;
  DateTime? endsAt;
  String room = 'blue';
  String title = '';
}

@Validated()
@Service()
class Meetings {
  final booked = <Meeting>[];

  void book(@Valid() Meeting meeting) => booked.add(meeting);
}

@RestController()
@RequestMapping('/api/meetings')
class MeetingController {
  MeetingController(this._meetings);

  final Meetings _meetings;

  @PostMapping()
  String create(@RequestBody() @Valid() Meeting meeting) {
    _meetings.book(meeting);
    return meeting.title;
  }
}

class MeetingView {
  MeetingView({required this.title, this.label, this.logCapacity});

  final String title;
  final String? label;
  final int? logCapacity;
}

@Mapper()
abstract class MeetingMapper {
  // `environment` is the context's own bean; `logBuffer` the logging
  // starter's, registered only under `logging.enabled`.
  @PropertyMapping(
    target: 'label',
    expression: "@environment.getProperty('meetings.label')",
  )
  @PropertyMapping(target: 'logCapacity', expression: '@logBuffer.capacity')
  MeetingView toView(Meeting meeting);
}

@Service()
class Labels {
  int calls = 0;

  // `jacksonJsonMapper` is spring_boot_dart's ObjectMapper.
  @Cacheable('labels', key: '@jacksonJsonMapper.writeValueAsString(#id)')
  String label(String id) {
    calls++;
    return 'label $id';
  }
}
