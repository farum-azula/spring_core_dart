import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'journal.dart';

/// The results `RepliesTest` asks about, and the board they end on.
@Controller()
@SendTo(['replies/board'])
class RepliesController(final Journal _journal) {
  @MessageMapping('replies/add')
  String add(String text) => text;

  @MessageMapping('replies/rooms/{room}/add')
  @SendTo(['replies/rooms/{room}/board', 'replies/board'])
  String addToRoom(String text) => text;

  @MessageMapping('replies/skip')
  String? skip() => null;

  @MessageMapping('replies/forward')
  GenericMessage<String> forward(String text) =>
      GenericMessage(text, const {'author': 'the forwarder'});

  @SendTo()
  @MessageMapping('replies/count')
  Future<int> count() async => _journal.entries.length;

  @SendTo()
  @MessageMapping('replies/find/{text}')
  String? find(@DestinationVariable() String text) =>
      text == 'milk' ? 'found milk' : null;

  @MessageMapping('replies/board')
  void onBoard(String text, @Header('author') String? author) =>
      _journal.entries.add('board: $text by $author');

  @MessageMapping('replies/rooms/{room}/board')
  void onRoomBoard(String text, @DestinationVariable() String room) =>
      _journal.entries.add('room $room: $text');
}
