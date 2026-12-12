// An application that declares what the starter gives: buckets, functions
// and cached calls. The generator writes its beans
// (../spring_gen/app/supabase_app.spring.dart, from
// `dart run build_runner build`); the tests start it with the starter's
// auto-configurations and a fake HTTP transport.
import 'dart:async';
import 'dart:typed_data';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';

import '../spring_gen/app/supabase_app.spring.dart';

@Introspected()
class Settings {
  Settings({required this.theme, this.fontSize = 14});

  final String theme;
  final int fontSize;
}

@Introspected()
class Invite {
  Invite({required this.email});

  final String email;
}

@Introspected()
class InviteResult {
  InviteResult({required this.id});

  final String id;
}

enum AvatarKind { small, large }

enum Priority { low, high }

@Table('todos')
class Todo {
  Todo({
    required this.title,
    required this.listId,
    this.done = false,
    this.priority = Priority.low,
    this.id,
    this.createdAt,
    this.version,
  });

  @Id()
  int? id;

  String title;
  String listId;
  bool done;
  Priority priority;
  DateTime? createdAt;

  @Version()
  int? version;
}

@Table('notes')
class Note {
  Note({required this.text, this.id});

  @Id()
  String? id;

  String text;
}

/// How a parcel is packed: a class kept in a `jsonb` column, described for
/// the ObjectMapper by the build.
class Packaging {
  Packaging({required this.box, this.fragile = false, this.size});

  String box;
  bool fragile;
  BoxSize? size;
}

/// A class inside [Packaging].
class BoxSize {
  BoxSize({required this.width, required this.height});

  int width;
  int height;
}

/// An element of a list kept in a `jsonb` column.
class Stop {
  Stop({required this.city, this.day});

  String city;
  int? day;
}

@Table('parcels')
class Parcel {
  Parcel({
    required this.label,
    required this.packaging,
    this.stops = const [],
    this.id,
  });

  @Id()
  int? id;

  String label;

  @Json()
  Packaging packaging;

  @Json()
  List<Stop> stops;
}

/// JSON columns over the REST API.
@UseStore('supabase')
abstract interface class Parcels implements ListCrudRepository<Parcel, int> {
  Future<List<Parcel>> findByLabel(String label);
}

/// On the REST API of the project.
@UseStore('supabase')
abstract interface class Todos implements ListCrudRepository<Todo, int> {
  Future<List<Todo>> findByDoneOrderByCreatedAtDesc(bool done);

  Future<List<Todo>> findByTitleStartingWithIgnoreCase(String prefix);

  Future<List<Todo>> findByListIdAndDoneOrPriority(
    String listId,
    bool done,
    Priority priority,
  );

  Future<Page<Todo>> findByListId(String listId, Pageable pageable);

  Future<List<Todo>> findByIdIn(List<int> ids);

  Future<List<Todo>> findByCreatedAtBetween(DateTime from, DateTime to);

  Future<Todo?> findFirstByListIdOrderByIdDesc(String listId);

  Future<int> countByDone(bool done);

  Future<bool> existsByTitle(String title);

  Future<int> deleteByDone(bool done);

  @Procedure('close_all')
  Future<int> closeAll(String listId);

  // The current user through Spring Security's extension, read at each
  // call: the list named after the user (compiled by the build).
  @PostgrestQuery('list_id=eq.:#{authentication?.name}&order=id.asc')
  Future<List<Todo>> mine();

  // A function of @PreAuthorize: an editor reads any list, another user
  // their own (`principal` is the interpreter's).
  @PostgrestQuery(
    "list_id=eq.:#{hasRole('EDITOR') ? #listId : principal}&order=id.asc",
  )
  Future<List<Todo>> listFor(String listId);

  Stream<List<Todo>> watchByListId(String listId);

  Stream<RowChange<Todo>> changesByListId(String listId);
}

/// Without a version: an update of a row that is not there.
@UseStore('supabase')
abstract interface class Notes implements ListCrudRepository<Note, String> {}

/// A ticket with an owner, a priority, a due date and its packaging kept
/// as JSON: deleted, counted and changed by `@PostgrestQuery` and
/// `@PostgrestUpdate`.
@Table('tickets')
class Ticket {
  Ticket({
    required this.title,
    this.owner,
    this.priority = Priority.low,
    this.dueAt,
    this.packaging,
    this.id,
  });

  @Id()
  int? id;

  String title;
  String? owner;
  Priority priority;
  DateTime? dueAt;

  @Json()
  Packaging? packaging;
}

/// A change of tickets: a null is written as NULL.
class TicketChange {
  TicketChange({this.owner, this.priority});

  final String? owner;
  final Priority? priority;
}

/// A change of a ticket that leaves out what is null.
@JsonInclude(JsonInclusion.nonNull)
class TicketEdit {
  TicketEdit({this.title, this.owner, this.packaging});

  final String? title;
  final String? owner;
  final Packaging? packaging;
}

/// A projection of [Ticket].
class TicketTitle {
  TicketTitle(this.title);

  final String title;
}

/// Writes, counts and pages of the store's own query.
@UseStore('supabase')
abstract interface class Tickets implements ListCrudRepository<Ticket, int> {
  @PostgrestUpdate('{"owner": :owner}')
  @PostgrestQuery('id=eq.:id')
  Future<void> assign(int id, String? owner);

  @PostgrestUpdate('{"priority": :priority, "due_at": :dueAt}')
  @PostgrestQuery('owner=eq.:owner', maxAffected: 20)
  Future<int> reschedule(String owner, Priority priority, DateTime dueAt);

  @PostgrestUpdate('{"packaging": :packaging}')
  @PostgrestQuery('id=eq.:id')
  Future<List<Ticket>> repack(int id, Packaging packaging);

  @PostgrestUpdate('{"title": :#{#title.trim()}, "owner": null}')
  @PostgrestQuery('id=eq.:id&select=title')
  Future<List<TicketTitle>> retitle(int id, String title);

  @PostgrestUpdate(':change')
  @PostgrestQuery('owner=eq.:owner')
  Future<void> change(String owner, TicketChange change);

  @PostgrestUpdate(':edit')
  @PostgrestQuery('id=eq.:id')
  Future<List<Ticket>> edit(int id, TicketEdit edit);

  @PostgrestQuery('owner=eq.:owner', delete: true)
  Future<void> dropOf(String owner);

  @PostgrestQuery('owner=eq.:owner', delete: true, maxAffected: 1)
  Future<List<Ticket>> dropOne(String owner);

  @PostgrestQuery('owner=eq.:owner', count: true)
  Future<int> countOf(String owner);

  @PostgrestQuery('owner=eq.:owner', exists: true)
  Future<bool> hasAny(String owner);

  @PostgrestQuery('owner=eq.:owner')
  Future<Page<Ticket>> pageOf(String owner, Pageable page);

  @PostgrestQuery('select=title&owner=eq.:owner')
  Future<Slice<TicketTitle>> titlesOf(String owner, Pageable page);

  // The places a caller's value goes, for the tests of injection: after an
  // operator, through an expression, in a list, in a group, in a LIKE
  // pattern, in the body of a change.
  @PostgrestQuery('owner=eq.:owner&title=eq.:title', delete: true)
  Future<int> dropTitled(String owner, String title);

  @PostgrestQuery('owner=eq.:owner&title=eq.:#{#title.trim()}', delete: true)
  Future<int> dropTrimmed(String owner, String title);

  @PostgrestQuery('owner=eq.:owner&title=in.(:titles)', delete: true)
  Future<int> dropAllTitled(String owner, List<String> titles);

  @PostgrestQuery(
    'owner=eq.:owner&or=(title.eq.:title,title.eq.:other)',
    delete: true,
  )
  Future<int> dropEither(String owner, String title, String other);

  @PostgrestQuery('owner=eq.:owner&title=like.:prefix*', delete: true)
  Future<int> dropStartingWith(String owner, String prefix);

  @PostgrestUpdate('{"title": :title}')
  @PostgrestQuery('owner=eq.:owner&title=eq.:old')
  Future<List<Ticket>> rename(String owner, String old, String title);

  @PostgrestQuery('owner=eq.:owner&title=in.(:titles)')
  Future<List<Ticket>> titled(String owner, List<String> titles);

  @PostgrestQuery('owner=eq.:owner&order=id.asc')
  Future<List<Ticket>> ownedBy(String owner);

  @PostgrestInsert()
  Future<List<Ticket>> openAll(List<Ticket> tickets);
}

enum Unit { celsius, kelvin }

/// How a sensor was calibrated: a class kept in a `jsonb` column.
class Calibration {
  Calibration({required this.by, this.offset = 0});

  String by;
  double offset;
}

/// A reading of a sensor: its id comes from the source, and one sensor
/// reads once at a time (`unique (sensor, taken_at)`). Inserted by
/// `@PostgrestInsert`, which skips or merges the rows already there.
@Table('readings')
class Reading {
  Reading({
    required this.id,
    required this.sensor,
    required this.value,
    required this.takenAt,
    this.unit = Unit.celsius,
    this.calibration,
  });

  @Id()
  String id;

  String sensor;
  double value;
  Unit unit;
  DateTime takenAt;

  @Json()
  Calibration? calibration;

  @LastModifiedDate()
  DateTime? recordedAt;
}

/// Inserts of readings that skip (the default) or merge the rows already
/// there, with every result a list and one reading may have.
@UseStore('supabase')
abstract interface class Readings
    implements ListCrudRepository<Reading, String> {
  @PostgrestInsert()
  Future<List<Reading>> insertNew(List<Reading> readings);

  @PostgrestInsert(onConflict: ['sensor', 'taken_at'])
  Future<int> insertTaken(Iterable<Reading> readings);

  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<List<Reading>> record(List<Reading> readings);

  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<void> recordAll(List<Reading> readings);

  @PostgrestInsert()
  Future<Reading?> insertOne(Reading reading);

  @PostgrestInsert()
  Future<bool> insertIfNew(Reading reading);

  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<void> recordOne(Reading reading);

  @PostgrestQuery('sensor=eq.:sensor&order=taken_at.asc')
  Future<List<Reading>> ofSensor(String sensor);
}

/// A reading kept for good: nobody may change it (the table has no policy
/// of update), so a merge into it is refused.
@Table('archived_readings')
class ArchivedReading {
  ArchivedReading({
    required this.id,
    required this.sensor,
    required this.value,
    required this.takenAt,
  });

  @Id()
  String id;

  String sensor;
  double value;
  DateTime takenAt;
}

@UseStore('supabase')
abstract interface class ArchivedReadings
    implements ListCrudRepository<ArchivedReading, String> {
  @PostgrestInsert()
  Future<List<ArchivedReading>> archive(List<ArchivedReading> readings);

  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<List<ArchivedReading>> rearchive(List<ArchivedReading> readings);
}

/// A post of a feed, read window after window: the instant it was written
/// and its score are never null.
@Table('posts')
class Post {
  Post({
    required this.author,
    required this.title,
    required this.createdAt,
    this.score = 0,
    this.id,
  });

  @Id()
  int? id;

  String author;
  String title;
  DateTime createdAt;
  int score;

  @override
  String toString() => 'Post($id, $title)';
}

/// What a feed shows of a post: no sort key of its own.
class PostHeadline {
  const PostHeadline({required this.title});

  final String title;
}

/// The windows of a feed: derived finds and `@PostgrestQuery` texts that
/// take a `ScrollPosition` or a `Pageable` and return a `Window`, and
/// reads cut by a `Limit`.
@UseStore('supabase')
abstract interface class Posts implements ListCrudRepository<Post, int> {
  Future<Window<Post>> findFirst3ByAuthorOrderByCreatedAtDesc(
    String author,
    ScrollPosition position,
  );

  Future<Window<Post>> findFirst3ByAuthorOrderByScoreAscCreatedAtDesc(
    String author,
    ScrollPosition position,
  );

  Future<Window<Post>> findFirst2ByAuthorOrderByScore(
    String author,
    ScrollPosition position,
  );

  Future<Window<Post>> findFirst2ByAuthorOrderByTitle(
    String author,
    ScrollPosition position,
  );

  Future<Window<PostHeadline>> findFirst2ByAuthorOrderByCreatedAt(
    String author,
    ScrollPosition position,
  );

  @PostgrestQuery('author=eq.:author&order=created_at.desc&limit=:size')
  Future<Window<Post>> feed(String author, int size, ScrollPosition position);

  @PostgrestQuery(
    'select=title&author=eq.:author&or=(score.gt.0,title.like.*x*)'
    '&order=score.asc,created_at.desc&limit=3',
  )
  Future<Window<PostHeadline>> headlines(
    String author,
    ScrollPosition position,
  );

  @PostgrestQuery('author=eq.:author&order=title.asc,id.asc')
  Future<List<Post>> byTitle(String author);

  Future<Window<Post>> findByAuthor(String author, Pageable page);

  Future<List<Post>> findByAuthorOrderByCreatedAtDesc(
    String author,
    Limit limit,
  );

  Future<Window<Post>> findByAuthorOrderById(
    String author,
    ScrollPosition position,
    Limit limit,
  );

  @PostgrestQuery('author=eq.:author&order=created_at.desc')
  Future<List<Post>> latest(String author, Limit limit);

  @PostgrestQuery('author=eq.:author')
  Future<Window<Post>> paged(String author, Pageable page);

  @PostgrestQuery('author=eq.:author&order=created_at.desc')
  Future<Window<Post>> sized(
    String author,
    ScrollPosition position,
    Limit limit,
  );
}

/// Switches the audit properties on (`Reading.recordedAt`).
@Configuration()
@EnableDataAuditing()
class ReadingsAuditing {}

/// Trims the sensor before a reading is converted to a row.
@Component()
class SensorTrimmer implements BeforeConvertCallback<Reading> {
  @override
  Reading onBeforeConvert(Reading aggregate) =>
      aggregate..sensor = aggregate.sensor.trim();
}

/// The ids of the readings written, in the order of their writes.
@Component()
class ReadingsWritten implements AfterSaveCallback<Reading> {
  final ids = <String>[];

  @override
  Reading onAfterSave(Reading aggregate) {
    ids.add(aggregate.id);
    return aggregate;
  }
}

/// An aggregate: its instruments are rows of `instruments` that name it
/// in `section_id`, in the order of `position`.
@Table('sections')
class Section {
  Section({required this.name, this.instruments = const [], this.id});

  @Id()
  int? id;

  String name;

  @MappedCollection(idColumn: 'section_id', keyColumn: 'position')
  List<Instrument> instruments;
}

/// A child of [Section].
@Table('instruments')
class Instrument {
  Instrument({required this.name, required this.family});

  String name;
  String family;
}

/// A projection of [Section]: its name and its instruments' names.
class SectionCard {
  SectionCard(this.name, this.instruments);

  final String name;
  final List<InstrumentName> instruments;
}

/// A projection of [Instrument].
class InstrumentName {
  InstrumentName(this.name);

  final String name;
}

/// An aggregate over the REST API: read with its children, written by a
/// database function, so the repository has no CRUD writes.
@UseStore('supabase')
abstract interface class Sections implements DataRepository<Section, int> {
  Future<Section?> findById(int id);

  Future<List<Section>> findByNameStartingWithOrderByName(String prefix);

  Future<List<SectionCard>> findAllByOrderByName();

  Future<SectionCard?> findFirstByName(String name);

  Future<Page<SectionCard>> findByNameNot(String name, Pageable pageable);

  @PostgrestQuery(
    'select=*,instruments:instruments!section_id(*)'
    '&name=in.:names&order=name.asc',
  )
  Future<List<Section>> named(List<String> names);

  @PostgrestQuery(
    'select=name,instruments:instruments!section_id(name)'
    '&instruments.family=eq.:family&instruments.order=position.asc'
    '&order=name.asc',
  )
  Future<List<SectionCard>> withFamily(String family);

  @PostgrestQuery('select=name&id=eq.:id')
  Future<String?> nameOf(int id);

  @PostgrestQuery('id=gt.:after&order=id.asc')
  Future<List<Section>> after(int after);

  @PostgrestQuery('name=eq.:name')
  Stream<Section> streamNamed(String? name);

  // The arguments through expressions, evaluated at each call.
  @PostgrestQuery(
    'select=*,instruments:instruments!section_id(*)'
    '&name=eq.:#{#name.trim()}&id=gt.:#{#after - 1}',
  )
  Future<List<Section>> trimmed(String name, int after);

  // A child written by a database function, at the end of its list.
  @Procedure('add_instrument')
  Future<void> addInstrument(int sectionId, String name, String family);
}

@StorageBucket(r'${app.buckets.avatars:avatars}')
abstract interface class Avatars {
  @Upload('#{authentication.name}/avatar.png', upsert: true)
  Future<void> put(Uint8List bytes);

  @Upload('{userId}/{name}', contentType: 'text/plain')
  Future<void> putText(String userId, String name, @RequestBody() String text);

  @Upload('{userId}/stream.bin')
  Future<void> putStream(String userId, Stream<List<int>> bytes);

  @Download('{userId}/#{#kind.name}.png')
  Stream<List<int>> get(String userId, AvatarKind kind);

  @Download('{userId}/avatar.png')
  Future<Uint8List> bytes(String userId);

  @Download('{userId}/avatar.png')
  Future<Uint8List?> bytesOrNull(String userId);

  @SignedUrl('{userId}/avatar.png', expiresIn: Duration(minutes: 5))
  Future<Uri> link(String userId);

  @SignedUrl('{userId}/avatar.png')
  Future<String> linkText(String userId);

  @PublicUrl('{userId}/avatar.png')
  Uri publicLink(String userId);

  @PublicUrl('{userId}/avatar.png', download: true)
  String publicDownload(String userId);

  @StorageObject('{userId}/settings.json')
  Future<Settings?> settings(String userId);

  @StorageObject('{userId}/settings.json')
  Future<Settings> requiredSettings(String userId);

  @StorageObject('{userId}/settings.json')
  Future<void> saveSettings(String userId, Settings settings);

  @DeleteObject('{userId}/avatar.png')
  Future<void> remove(String userId);
}

@Introspected()
class Cursor {
  Cursor({required this.x, required this.y});

  final int x;
  final int y;
}

@Introspected()
class Member {
  Member({required this.name, this.typing = false});

  final String name;
  final bool typing;
}

@RealtimeChannel('room:{id}')
abstract interface class Room {
  @Broadcast('cursor')
  Stream<Cursor> cursors(String id);

  @Broadcast('cursor')
  Future<void> moveCursor(String id, Cursor cursor);

  @Presence()
  Stream<List<Member>> members(String id);

  @Presence()
  Future<void> join(String id, Member me);

  @PostgresChanges(table: 'messages', filter: 'room_id=eq.{id}')
  Stream<RealtimeRowChange> messages(String id);
}

@EdgeFunctions()
abstract interface class Functions {
  @EdgeFunction('send-invite')
  Future<InviteResult> sendInvite(@RequestBody() Invite invite);

  @EdgeFunction('stats', method: HttpMethod.get)
  Future<Map<String, Object?>> stats(@RequestParam('from') String from);

  @EdgeFunction('reports/{year}', method: HttpMethod.get)
  Future<String> report(@PathVariable() int year);

  /// Server-sent events, as they arrive.
  @EdgeFunction('progress', method: HttpMethod.get)
  EventStream<Map<String, Object?>> progress();

  /// A file, whole.
  @EdgeFunction('export', method: HttpMethod.get)
  Future<Uint8List> export();

  /// A file (or any body), as it arrives.
  @EdgeFunction('export', method: HttpMethod.get)
  Stream<List<int>> exportStream();
}

/// Cached calls of a function, with and without a key of their own.
@Service()
class Reports {
  Reports(this.functions);

  final Functions functions;

  /// How many times a body ran.
  int calls = 0;

  @Cacheable('reports')
  Future<String> byYear(int year) {
    calls++;
    return functions.report(year);
  }

  @Cacheable('reports', key: "'explicit:' + #year")
  Future<String> byYearWithKey(int year) {
    calls++;
    return functions.report(year);
  }

  @Cacheable('catalog')
  Future<String> shared(int year) {
    calls++;
    return functions.report(year);
  }
}

@SpringBootApplication()
@ImportHttpServices(group: EdgeFunctions.group, types: [Functions])
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  context.close();
}
