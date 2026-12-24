import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'journal.dart';
import 'note.dart';

/// The streams `StreamsTest` asks about, in and out.
@Controller()
class StreamsController(final Journal _journal) {
  @SendTo(['streams/board'])
  @MessageMapping('streams/import')
  Stream<String> import(@Payload() Stream<Note> notes) =>
      notes.map((note) => note.text);

  @SendTo()
  @MessageMapping('streams/count')
  String count(List<Note> notes, @Header('author') String author) =>
      '${notes.length} notes by $author';

  @SendTo()
  @MessageMapping('streams/batch')
  String batch(GenericMessage<List<Note>> message) =>
      '${message.payload.length} notes to ${message.headers.destination}';

  @SendTo()
  @MessageMapping('streams/size')
  int size(Iterable<Object?> elements) => elements.length;

  @SendTo()
  @MessageMapping('streams/all')
  Stream<String> all() => Stream.fromIterable(const ['milk', 'bread']);

  @SendTo()
  @MessageMapping('streams/failing')
  Stream<String> failing() async* {
    yield 'milk';
    throw StateError('no bread today');
  }

  @SendTo()
  @MessageMapping('streams/endless')
  Stream<int> endless() async* {
    try {
      for (var number = 0; ; number++) {
        yield number;
      }
    } finally {
      _journal.entries.add('endless stopped');
    }
  }

  @MessageMapping('streams/board')
  void onBoard(String text) => _journal.entries.add('board: $text');
}
