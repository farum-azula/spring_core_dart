// The example's application as a @SpringBootTest class. The generator
// writes spring_gen/declarative/notes.test.spring.dart.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../../example/example.dart';
import '../spring_gen/declarative/notes.test.spring.dart';

@SpringBootTest(application: 'example/example.dart')
class NotesTest {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Autowired()
  late NotesFeed feed;

  @Test()
  Future<void> anAddedNoteReachesTheFeed() async {
    await messagingTemplate.convertAndSend(
      'notes/add',
      const Note(id: 3, text: 'tea'),
    );
    expect(feed.added, contains('tea'));
  }

  @Test()
  Future<void> aRequestGetsItsNoteBack() async {
    await messagingTemplate.convertAndSend(
      'notes/add',
      const Note(id: 4, text: 'jam'),
    );
    final note = await messagingTemplate.convertSendAndReceive<Note>(
      'notes/4',
      null,
    );
    expect(note?.text, 'jam');
  }

  @Test()
  Future<void> aStreamOfNotesReachesTheFeedOneByOne() async {
    await messagingTemplate.convertAndSend(
      'notes/import',
      Stream.fromIterable(const [
        Note(id: 5, text: 'rice'),
        Note(id: 6, text: 'oil'),
      ]),
    );
    expect(feed.added, containsAllInOrder(['rice', 'oil']));
  }

  @Test()
  Future<void> aStreamRequestListsEveryNoteAsItComes() async {
    await messagingTemplate.convertAndSend(
      'notes/add',
      const Note(id: 10, text: 'honey'),
    );
    final notes = await messagingTemplate
        .convertSendAndReceiveStream<Note>('notes/all', null)
        .toList();
    expect(notes.map((note) => note.text), contains('honey'));
  }

  @Test()
  Future<void> aRequestForOneReplyGetsEveryNoteAsAList() async {
    await messagingTemplate.convertAndSend(
      'notes/add',
      const Note(id: 11, text: 'pepper'),
    );
    final notes = await messagingTemplate.convertSendAndReceive<List<Note>>(
      'notes/all',
      null,
      type: const ListType<Note>(ClassType<Note>()),
    );
    expect(notes?.map((note) => note.text), contains('pepper'));
  }
}

void main() => runSpringTests();
