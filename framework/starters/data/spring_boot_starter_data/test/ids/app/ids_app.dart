// The application of ids_test.dart, as an application writes it: a UUID
// the application makes (a callback class with an IdGenerator), a UUID the
// database makes, a Persistable with a natural key, an ordered @Bean
// callback and @EventListener methods of the entity events. The generator
// registers the callbacks and the listeners from the annotations.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

import '../../spring_gen/ids/app/ids_app.spring.dart';

/// A note: its id is a UUID [NoteIds] gives a new one.
@Table('notes')
class Note {
  Note({required this.text, this.id});

  @Id()
  String? id;

  String text;
}

/// A member: its id is a UUID the database gives (a column default), or
/// the memory store.
@Table('members')
class Member {
  Member({required this.name, this.id});

  @Id()
  String? id;

  String name;
}

/// A currency: a natural key, new when the application says so.
@Table('currencies')
class Currency implements Persistable<String> {
  Currency(this.id, this.name);

  @Id()
  @override
  final String id;

  String name;

  /// Not stored ([Transient]), as Spring's `@Transient boolean isNew`.
  @Transient()
  @override
  bool isNew = false;
}

abstract interface class NoteRepository
    implements ListCrudRepository<Note, String> {
  Future<List<Note>> findByText(String text);
}

abstract interface class MemberRepository
    implements CrudRepository<Member, String> {}

abstract interface class CurrencyRepository
    implements CrudRepository<Currency, String> {}

@Configuration()
class IdsConfig {
  @Bean()
  IdGenerator idGenerator() => RandomIdGenerator();

  /// Runs before the unordered [NoteChecks].
  @Bean()
  @Order(1)
  BeforeSaveCallback<Note> trimNotes() =>
      BeforeSaveCallback((note) => note..text = note.text.trim());
}

/// Gives a new note its id.
@Component()
class NoteIds implements BeforeConvertCallback<Note> {
  NoteIds(this.ids);

  final IdGenerator ids;

  @override
  Note onBeforeConvert(Note note) => note..id ??= ids.generateId();
}

/// Sees each note before it is written.
@Component()
class NoteChecks implements BeforeSaveCallback<Note> {
  final List<String> seen = [];

  @override
  Note onBeforeSave(Note note) {
    seen.add(note.text);
    return note;
  }
}

/// Hears the notes' events.
@Component()
class NoteEvents {
  final List<String> events = [];

  @EventListener()
  void saved(AfterSaveEvent<Note> event) =>
      events.add('saved ${event.entity.text}');

  @EventListener()
  void read(AfterConvertEvent<Note> event) =>
      events.add('read ${event.entity.text}');

  @EventListener()
  void deleted(AfterDeleteEvent<Note> event) =>
      events.add('deleted ${event.id == event.entity?.id}');
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  context.close();
}
