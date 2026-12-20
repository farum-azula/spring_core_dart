// The example's application, started by springBootTest: the controllers'
// @MessageMapping methods subscribed to the channel, JSON through the
// ObjectMapper, @SendTo to a destination and to the reply channel.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import '../example/example.dart';
import '../example/spring_gen/example.spring.dart';

void main() {
  final app = springBootTest(
    springApplication,
    properties: {'spring.main.banner-mode': 'off'},
  );

  test('the tour at the start added its note', () {
    final feed = app.getBean<NotesFeed>();
    expect(feed.added, contains('milk'));
  });

  test('an added note reaches the feed; a request gets it back', () async {
    final template = app.getBean<GenericMessagingTemplate>();
    await template.convertAndSend(
      'notes/add',
      const Note(id: 2, text: 'bread'),
    );
    final note = await template.convertSendAndReceive<Note>('notes/2', null);
    expect(note?.text, 'bread');
    final feed = app.getBean<NotesFeed>();
    expect(feed.added, contains('bread'));
  });

  test(
    'a stream of notes reaches the feed one by one; a stream request lists '
    'them all',
    () async {
      final template = app.getBean<GenericMessagingTemplate>();
      await template.convertAndSend(
        'notes/import',
        Stream.fromIterable(const [
          Note(id: 20, text: 'flour'),
          Note(id: 21, text: 'salt'),
        ]),
      );
      final feed = app.getBean<NotesFeed>();
      expect(feed.added, containsAllInOrder(['flour', 'salt']));
      final listed = await template
          .convertSendAndReceiveStream<Note>('notes/all', null)
          .map((note) => note.text)
          .toList();
      expect(listed, containsAllInOrder(['flour', 'salt']));
      final all = await template.convertSendAndReceive<List<Note>>(
        'notes/all',
        null,
        type: const ListType<Note>(ClassType<Note>()),
      );
      expect(all?.map((note) => note.text), listed);
    },
  );

  test('a payload that is no note fails the send', () async {
    final template = app.getBean<GenericMessagingTemplate>();
    await expectLater(
      template.convertAndSend('notes/add', 'not a note'),
      throwsA(isA<MessagingException>()),
    );
  });
}
